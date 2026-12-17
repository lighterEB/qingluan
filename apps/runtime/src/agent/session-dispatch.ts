import type { ThinkingLevel } from '@earendil-works/pi-agent-core';
import { getSupportedThinkingLevels } from '@earendil-works/pi-ai';
import { SessionManager } from '@earendil-works/pi-coding-agent';

import type { RuntimeConfig } from '../config.js';
import type { AssistantStore } from '../database/assistant-store.js';
import type { SessionRecord, SessionStore } from '../database/session-store.js';
import type {
  ApprovalPolicy,
  SettingsStore,
  ThinkingLevelSetting,
} from '../database/settings-store.js';
import type { WorkspaceStore } from '../database/workspace-store.js';
import { captureGitBaseline } from '../git/git-service.js';
import { ProviderService, ServiceError } from '../settings/provider-service.js';
import { parseApprovalPolicy } from '../settings/approval-policy.js';
import {
  resolveAssistantDefaults,
  type AssistantDefaults,
} from './assistant-config.js';
import type { ManagedSessionOpenOptions } from './session-runtime-registry.js';
import {
  resolveWorkspaceCwd,
  summarizeTitle,
  type ManagedSession,
} from './session-types.js';
import {
  prepareMessageAttachments,
  type IncomingAttachment,
  type PreparedMessage,
} from './message-attachments.js';

export interface SessionDispatchDeps {
  readonly config: RuntimeConfig;
  readonly workspaceStore: WorkspaceStore;
  readonly sessionStore: SessionStore;
  readonly settingsStore: SettingsStore;
  readonly assistantStore: AssistantStore;
  readonly providerService: ProviderService;
  readonly openManagedEntry: (
    options: ManagedSessionOpenOptions,
  ) => Promise<ManagedSession>;
  readonly ensureManagedSession: (
    record: SessionRecord,
  ) => Promise<ManagedSession>;
  readonly reservePrompt: (sessionId: string) => () => void;
  readonly disposeManagedSession: (sessionId: string) => Promise<void>;
  readonly getRecordOrThrow: (sessionId: string) => SessionRecord;
  readonly isBusy: (managed: ManagedSession) => boolean;
  readonly startPrompt: (
    managed: ManagedSession,
    message: PreparedMessage,
  ) => void;
}

export class SessionPromptReservations {
  private readonly sessionIds = new Set<string>();

  reserve(sessionId: string): () => void {
    if (this.sessionIds.has(sessionId)) {
      throw new ServiceError(409, 'session_busy', '当前会话正在执行任务');
    }
    this.sessionIds.add(sessionId);
    return () => this.sessionIds.delete(sessionId);
  }

  has(sessionId: string): boolean {
    return this.sessionIds.has(sessionId);
  }

  list(): string[] {
    return [...this.sessionIds];
  }
}

export interface SessionMessageInput {
  readonly text: string;
  readonly modelProvider?: string | null;
  readonly modelId?: string | null;
  readonly thinkingLevel?: ThinkingLevelSetting | null;
  readonly approvalPolicy?: ApprovalPolicy | null;
  readonly attachments?: IncomingAttachment[];
  readonly fileRefs?: string[];
}

export interface SessionSubmitInput extends SessionMessageInput {
  readonly workspaceId?: string | null;
  readonly assistantId?: string | null;
}

type TurnOverrides = Pick<
  SessionRecord,
  'modelOverrideProvider' | 'modelOverrideId' | 'thinkingOverride'
>;

function resolveTurnOverrides(
  input: SessionMessageInput,
  record?: SessionRecord,
): TurnOverrides {
  const modelOverrideProvider =
    input.modelProvider === undefined
      ? (record?.modelOverrideProvider ?? null)
      : input.modelProvider;
  const modelOverrideId =
    input.modelId === undefined
      ? (record?.modelOverrideId ?? null)
      : input.modelId;
  if ((modelOverrideProvider === null) !== (modelOverrideId === null)) {
    throw new ServiceError(
      400,
      'invalid_model_selection',
      '请选择完整的模型服务商和模型',
    );
  }
  return {
    modelOverrideProvider,
    modelOverrideId,
    thinkingOverride:
      input.thinkingLevel === undefined
        ? (record?.thinkingOverride ?? null)
        : input.thinkingLevel,
  };
}

function resolveTurnConfiguration(
  deps: SessionDispatchDeps,
  assistant: AssistantDefaults,
  overrides: TurnOverrides,
) {
  const model = deps.providerService.resolveEffectiveModel({
    providerId: overrides.modelOverrideProvider ?? assistant.modelProvider,
    modelId: overrides.modelOverrideId ?? assistant.modelId,
  });
  const desiredThinking = (overrides.thinkingOverride ??
    assistant.thinkingLevel ??
    deps.settingsStore.getSnapshot()
      .defaultThinkingLevel) as ThinkingLevelSetting;
  const levels = getSupportedThinkingLevels(model);
  return {
    model,
    thinkingLevel: levels.includes(desiredThinking)
      ? desiredThinking
      : (levels[0] ?? 'off'),
  };
}

export async function dispatchNewSession(
  deps: SessionDispatchDeps,
  input: SessionSubmitInput,
): Promise<string> {
  const approvalPolicy = parseApprovalPolicy(
    input.approvalPolicy ?? deps.settingsStore.getSnapshot().approvalPolicy,
  );
  const assistant = resolveAssistantDefaults(
    input.assistantId,
    deps.assistantStore,
  );
  const assistantRecord = deps.assistantStore.getById(assistant.assistantId);
  if (assistantRecord && !assistantRecord.canBePrimary) {
    throw new ServiceError(
      400,
      'assistant_not_primary',
      '该角色仅支持作为子代理协作，不可设为主助手',
    );
  }
  const { cwd, workspaceId } = await resolveWorkspaceCwd(
    deps.config.freeChatDir,
    deps.workspaceStore,
    input.workspaceId,
  );
  const message = await prepareMessageAttachments({
    text: input.text,
    attachments: input.attachments,
    fileRefs: input.fileRefs,
    ...(workspaceId ? { workspacePath: cwd } : {}),
  });
  const overrides = resolveTurnOverrides(input);
  const { model, thinkingLevel: clampedThinking } = resolveTurnConfiguration(
    deps,
    assistant,
    overrides,
  );
  if (message.images.length > 0 && !model.input.includes('image')) {
    throw new ServiceError(
      400,
      'model_no_image_support',
      '当前模型不支持图片输入',
    );
  }

  const sessionManager = SessionManager.create(cwd, deps.config.sessionsDir);
  const sessionId = sessionManager.getSessionId();
  const sessionFile = sessionManager.getSessionFile();
  if (!sessionFile) {
    throw new ServiceError(500, 'session_file_error', '无法分配会话历史文件');
  }

  const turnBaseline =
    workspaceId !== null ? await captureGitBaseline(cwd) : null;
  const managed = await deps.openManagedEntry({
    cwd,
    sessionManager,
    isWorkspaceSession: workspaceId !== null,
    modelProvider: model.provider,
    modelId: model.id,
    thinkingLevel: clampedThinking,
    assistant,
  });

  if (!deps.assistantStore.getById(assistant.assistantId)) {
    await deps.disposeManagedSession(sessionId);
    throw new ServiceError(400, 'assistant_not_found', '指定的助手不可用');
  }
  const now = new Date().toISOString();
  try {
    deps.sessionStore.create({
      id: sessionId,
      title: summarizeTitle(message.titleText),
      workspaceId,
      cwd,
      sessionFile,
      archived: false,
      modelProvider: model.provider,
      modelId: model.id,
      thinkingLevel: clampedThinking,
      ...overrides,
      approvalPolicy,
      assistantId: assistant.assistantId,
      parentSessionId: null,
      createdAt: now,
      updatedAt: now,
    });
  } catch (error) {
    await deps.disposeManagedSession(sessionId);
    throw error;
  }

  managed.turnBaseline = turnBaseline;
  deps.startPrompt(managed, message);
  return sessionId;
}

function parseFollowUpApprovalOverride(
  policyValue: ApprovalPolicy | null | undefined,
): ApprovalPolicy | null | undefined {
  if (policyValue === undefined) return undefined;
  return policyValue === null ? null : parseApprovalPolicy(policyValue);
}

export async function dispatchFollowUpMessage(
  deps: SessionDispatchDeps,
  sessionId: string,
  input: SessionMessageInput,
): Promise<void> {
  const record = deps.getRecordOrThrow(sessionId);
  if (record.archived) {
    throw new ServiceError(409, 'session_archived', '已归档会话仅支持只读查看');
  }
  const nextApprovalPolicy = parseFollowUpApprovalOverride(
    input.approvalPolicy,
  );
  const releasePreparation = deps.reservePrompt(sessionId);
  let managed: ManagedSession | undefined;
  try {
    managed = await deps.ensureManagedSession(record);
    if (deps.isBusy(managed) || managed.isPreparingPrompt) {
      throw new ServiceError(409, 'session_busy', '当前会话正在执行任务');
    }
    managed.isPreparingPrompt = true;
    const message = await prepareMessageAttachments({
      text: input.text,
      attachments: input.attachments,
      fileRefs: input.fileRefs,
      ...(record.workspaceId ? { workspacePath: record.cwd } : {}),
    });
    if (deps.isBusy(managed)) {
      throw new ServiceError(409, 'session_busy', '当前会话正在执行任务');
    }
    const overrides = resolveTurnOverrides(input, record);
    const { model, thinkingLevel } = resolveTurnConfiguration(
      deps,
      managed.assistant,
      overrides,
    );
    if (message.images.length > 0 && !model.input.includes('image')) {
      throw new ServiceError(
        400,
        'model_no_image_support',
        '当前模型不支持图片输入',
      );
    }
    const current = managed.runtime.session.model;
    if (
      !current ||
      current.provider !== model.provider ||
      current.id !== model.id ||
      JSON.stringify(current) !== JSON.stringify(model)
    ) {
      await managed.runtime.session.setModel(model);
    }
    managed.runtime.session.setThinkingLevel(thinkingLevel as ThinkingLevel);
    if (record.workspaceId !== null) {
      managed.turnBaseline = await captureGitBaseline(record.cwd);
    }
    if (deps.isBusy(managed)) {
      throw new ServiceError(409, 'session_busy', '当前会话正在执行任务');
    }
    const now = new Date().toISOString();
    deps.sessionStore.transaction(() => {
      if (
        nextApprovalPolicy !== undefined &&
        nextApprovalPolicy !== record.approvalPolicy
      ) {
        deps.sessionStore.updateApprovalPolicy(
          sessionId,
          nextApprovalPolicy,
          now,
        );
      }
      deps.sessionStore.updateModelSelection(
        sessionId,
        model.provider,
        model.id,
        managed!.runtime.session.thinkingLevel,
        overrides,
        now,
      );
    });
    deps.startPrompt(managed, message);
  } finally {
    if (managed) managed.isPreparingPrompt = false;
    releasePreparation();
  }
}
