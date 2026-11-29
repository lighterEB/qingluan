import type { ThinkingLevel } from '@earendil-works/pi-agent-core';
import { SessionManager } from '@earendil-works/pi-coding-agent';

import type { RuntimeConfig } from '../config.js';
import type { SessionRecord, SessionStore } from '../database/session-store.js';
import type {
  ApprovalPolicy,
  SettingsStore,
  ThinkingLevelSetting,
} from '../database/settings-store.js';
import { captureGitBaseline } from '../git/git-service.js';
import {
  computeThinkingLevels,
  ProviderService,
  ServiceError,
} from '../settings/provider-service.js';
import { parseApprovalPolicy } from '../settings/approval-policy.js';
import type { AssistantStore } from '../database/assistant-store.js';
import { resolveAssistantDefaults } from './assistant-config.js';
import { summarizeTitle, type ManagedSession } from './session-types.js';
import {
  prepareMessageAttachments,
  type IncomingAttachment,
  type PreparedMessage,
} from './message-attachments.js';

export interface SessionDispatchDeps {
  readonly config: RuntimeConfig;
  readonly sessionStore: SessionStore;
  readonly settingsStore: SettingsStore;
  readonly assistantStore: AssistantStore;
  readonly providerService: ProviderService;
  readonly resolveTargetCwd: (
    workspaceId?: string | null,
  ) => Promise<{ cwd: string; workspaceId: string | null }>;
  readonly openManagedEntry: (options: {
    cwd: string;
    sessionManager: SessionManager;
    isWorkspaceSession: boolean;
    toolsEnabled: boolean;
    modelProvider: string | null;
    modelId: string | null;
    thinkingLevel: ThinkingLevelSetting | null;
    assistantSystemPrompt: string;
    assistantSkillIds: readonly string[];
  }) => Promise<ManagedSession>;
  readonly ensureManagedSession: (
    record: SessionRecord,
  ) => Promise<ManagedSession>;
  readonly reservePrompt: (sessionId: string) => () => void;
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
}

export async function dispatchNewSession(
  deps: SessionDispatchDeps,
  input: {
    text: string;
    workspaceId?: string | null;
    assistantId?: string | null;
    modelProvider?: string | null;
    modelId?: string | null;
    thinkingLevel?: ThinkingLevelSetting | null;
    approvalPolicy?: ApprovalPolicy | null;
    attachments?: IncomingAttachment[];
    fileRefs?: string[];
  },
): Promise<string> {
  const approvalPolicy = parseApprovalPolicy(
    input.approvalPolicy ?? deps.settingsStore.getSnapshot().approvalPolicy,
  );
  const assistant = resolveAssistantDefaults(
    input.assistantId,
    deps.assistantStore,
  );
  const { cwd, workspaceId } = await deps.resolveTargetCwd(input.workspaceId);
  const message = await prepareMessageAttachments({
    text: input.text,
    attachments: input.attachments,
    fileRefs: input.fileRefs,
    ...(workspaceId ? { workspacePath: cwd } : {}),
  });
  const model = deps.providerService.resolveEffectiveModel({
    providerId: input.modelProvider ?? assistant.modelProvider,
    modelId: input.modelId ?? assistant.modelId,
  });
  const desiredThinking =
    input.thinkingLevel ??
    assistant.thinkingLevel ??
    deps.settingsStore.getSnapshot().defaultThinkingLevel;
  const clampedThinking = computeThinkingLevels(model).includes(desiredThinking)
    ? desiredThinking
    : 'off';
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

  const managed = await deps.openManagedEntry({
    cwd,
    sessionManager,
    isWorkspaceSession: workspaceId !== null,
    toolsEnabled: approvalPolicy !== 'disabled',
    modelProvider: model.provider,
    modelId: model.id,
    thinkingLevel: clampedThinking,
    assistantSystemPrompt: assistant.systemPrompt,
    assistantSkillIds: assistant.skillIds,
  });

  const now = new Date().toISOString();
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
    approvalPolicy,
    assistantId: assistant.assistantId,
    parentSessionId: null,
    createdAt: now,
    updatedAt: now,
  });

  if (workspaceId !== null) {
    managed.turnBaseline = await captureGitBaseline(cwd);
  }
  deps.startPrompt(managed, message);
  return sessionId;
}

function applyApprovalPolicyOverride(
  deps: SessionDispatchDeps,
  sessionId: string,
  record: SessionRecord,
  policyValue: ApprovalPolicy | null | undefined,
): SessionRecord {
  if (policyValue === undefined) return record;
  const approvalPolicy =
    policyValue === null ? null : parseApprovalPolicy(policyValue);
  if (approvalPolicy === record.approvalPolicy) return record;
  deps.sessionStore.updateApprovalPolicy(
    sessionId,
    approvalPolicy,
    new Date().toISOString(),
  );
  return deps.getRecordOrThrow(sessionId);
}

export async function dispatchFollowUpMessage(
  deps: SessionDispatchDeps,
  sessionId: string,
  input: {
    text: string;
    modelProvider?: string | null;
    modelId?: string | null;
    thinkingLevel?: ThinkingLevelSetting | null;
    approvalPolicy?: ApprovalPolicy | null;
    attachments?: IncomingAttachment[];
    fileRefs?: string[];
  },
): Promise<void> {
  let record = deps.getRecordOrThrow(sessionId);
  if (record.archived) {
    throw new ServiceError(409, 'session_archived', '已归档会话仅支持只读查看');
  }
  const releasePreparation = deps.reservePrompt(sessionId);
  let managed: ManagedSession | undefined;
  try {
    record = applyApprovalPolicyOverride(
      deps,
      sessionId,
      record,
      input.approvalPolicy,
    );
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
    const model = deps.providerService.resolveEffectiveModel({
      providerId: input.modelProvider ?? record.modelProvider,
      modelId: input.modelId ?? record.modelId,
    });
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
      current.id !== model.id
    ) {
      await managed.runtime.session.setModel(model);
    }
    const desiredThinking =
      input.thinkingLevel ??
      (record.thinkingLevel as ThinkingLevelSetting | null) ??
      deps.settingsStore.getSnapshot().defaultThinkingLevel;
    managed.runtime.session.setThinkingLevel(desiredThinking as ThinkingLevel);
    deps.sessionStore.updateModelSelection(
      sessionId,
      model.provider,
      model.id,
      managed.runtime.session.thinkingLevel,
      new Date().toISOString(),
    );
    if (record.workspaceId !== null) {
      managed.turnBaseline = await captureGitBaseline(record.cwd);
    }
    if (deps.isBusy(managed)) {
      throw new ServiceError(409, 'session_busy', '当前会话正在执行任务');
    }
    managed.isPreparingPrompt = false;
    managed = await deps.ensureManagedSession(deps.getRecordOrThrow(sessionId));
    const currentPolicy = parseApprovalPolicy(
      deps.getRecordOrThrow(sessionId).approvalPolicy ??
        deps.settingsStore.getSnapshot().approvalPolicy,
    );
    if (managed.toolsEnabled !== (currentPolicy !== 'disabled')) {
      throw new ServiceError(409, 'session_busy', '会话权限正在更新，请重试');
    }
    managed.isPreparingPrompt = true;
    deps.startPrompt(managed, message);
  } finally {
    if (managed) managed.isPreparingPrompt = false;
    releasePreparation();
  }
}
