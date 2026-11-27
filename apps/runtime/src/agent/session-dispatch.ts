import type { ThinkingLevel } from '@earendil-works/pi-agent-core';
import { SessionManager } from '@earendil-works/pi-coding-agent';

import type { RuntimeConfig } from '../config.js';
import type { SessionRecord, SessionStore } from '../database/session-store.js';
import type {
  SettingsStore,
  ThinkingLevelSetting,
} from '../database/settings-store.js';
import { captureGitBaseline } from '../git/git-service.js';
import {
  computeThinkingLevels,
  ProviderService,
  ServiceError,
} from '../settings/provider-service.js';
import { summarizeTitle, type ManagedSession } from './session-types.js';

export interface SessionDispatchDeps {
  readonly config: RuntimeConfig;
  readonly sessionStore: SessionStore;
  readonly settingsStore: SettingsStore;
  readonly providerService: ProviderService;
  readonly resolveTargetCwd: (
    workspaceId?: string | null,
  ) => Promise<{ cwd: string; workspaceId: string | null }>;
  readonly openManagedEntry: (options: {
    cwd: string;
    sessionManager: SessionManager;
    isWorkspaceSession: boolean;
    modelProvider: string | null;
    modelId: string | null;
    thinkingLevel: ThinkingLevelSetting | null;
  }) => Promise<ManagedSession>;
  readonly ensureManagedSession: (
    record: SessionRecord,
  ) => Promise<ManagedSession>;
  readonly getRecordOrThrow: (sessionId: string) => SessionRecord;
  readonly isBusy: (managed: ManagedSession) => boolean;
  readonly startPrompt: (managed: ManagedSession, text: string) => void;
}

export async function dispatchNewSession(
  deps: SessionDispatchDeps,
  input: {
    text: string;
    workspaceId?: string | null;
    modelProvider?: string | null;
    modelId?: string | null;
    thinkingLevel?: ThinkingLevelSetting | null;
  },
): Promise<string> {
  const text = input.text.trim();
  if (!text) throw new ServiceError(400, 'empty_message', '消息内容不能为空');

  const { cwd, workspaceId } = await deps.resolveTargetCwd(input.workspaceId);
  const model = deps.providerService.resolveEffectiveModel({
    providerId: input.modelProvider,
    modelId: input.modelId,
  });
  const desiredThinking =
    input.thinkingLevel ??
    deps.settingsStore.getSnapshot().defaultThinkingLevel;
  const clampedThinking = computeThinkingLevels(model).includes(desiredThinking)
    ? desiredThinking
    : 'off';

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
    modelProvider: model.provider,
    modelId: model.id,
    thinkingLevel: clampedThinking,
  });

  const now = new Date().toISOString();
  deps.sessionStore.create({
    id: sessionId,
    title: summarizeTitle(text),
    workspaceId,
    cwd,
    sessionFile,
    archived: false,
    modelProvider: model.provider,
    modelId: model.id,
    thinkingLevel: clampedThinking,
    parentSessionId: null,
    createdAt: now,
    updatedAt: now,
  });

  if (workspaceId !== null) {
    managed.turnBaseline = await captureGitBaseline(cwd);
  }
  deps.startPrompt(managed, text);
  return sessionId;
}

export async function dispatchFollowUpMessage(
  deps: SessionDispatchDeps,
  sessionId: string,
  input: {
    text: string;
    modelProvider?: string | null;
    modelId?: string | null;
    thinkingLevel?: ThinkingLevelSetting | null;
  },
): Promise<void> {
  const text = input.text.trim();
  if (!text) throw new ServiceError(400, 'empty_message', '消息内容不能为空');

  const record = deps.getRecordOrThrow(sessionId);
  if (record.archived) {
    throw new ServiceError(409, 'session_archived', '已归档会话仅支持只读查看');
  }
  const managed = await deps.ensureManagedSession(record);
  if (deps.isBusy(managed)) {
    throw new ServiceError(409, 'session_busy', '当前会话正在执行任务');
  }

  const model = deps.providerService.resolveEffectiveModel({
    providerId: input.modelProvider ?? record.modelProvider,
    modelId: input.modelId ?? record.modelId,
  });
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
  deps.startPrompt(managed, text);
}
