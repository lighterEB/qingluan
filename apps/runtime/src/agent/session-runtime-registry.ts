import type { SessionManager } from '@earendil-works/pi-coding-agent';

import type { RuntimeConfig } from '../config.js';
import type { AssistantStore } from '../database/assistant-store.js';
import {
  resolveAssistantDefaults,
  type AssistantDefaults,
} from './assistant-config.js';
import type { AutoApprovalRuleStore } from '../database/auto-approval-store.js';
import type { SessionRecord, SessionStore } from '../database/session-store.js';
import {
  DEFAULT_ADVANCED_SETTINGS,
  normalizeAdvancedSettings,
  SETTINGS_KEYS,
  type RuntimeAdvancedSettings,
  type SettingsStore,
  type ThinkingLevelSetting,
} from '../database/settings-store.js';
import { ProviderService, ServiceError } from '../settings/provider-service.js';
import { parseApprovalPolicy } from '../settings/approval-policy.js';
import type { SessionRunStatus } from '../transport/events.js';
import type { WsHub } from '../transport/ws-hub.js';
import type { WorkspaceTrustService } from '../workspace/trust-service.js';
import type { ApprovalGate } from './approval-gate.js';
import type { SubagentOrchestrator } from './subagent-orchestrator.js';
import { parseStreamMessageSequence } from './session-events.js';
import { isSessionRunBusy } from './session-execution.js';
import { openConsistentSessionManager } from './session-history.js';
import { openManagedSessionEntry } from './session-runtime-factory.js';
import {
  isSessionWorkspaceMissing,
  type ManagedSession,
} from './session-types.js';

export interface ManagedSessionOpenOptions {
  readonly cwd: string;
  readonly sessionManager: SessionManager;
  readonly isWorkspaceSession: boolean;
  readonly modelProvider: string | null;
  readonly modelId: string | null;
  readonly thinkingLevel: ThinkingLevelSetting | null;
  readonly assistant: AssistantDefaults;
}

interface SessionRuntimeRegistryOptions {
  readonly config: RuntimeConfig;
  readonly sessionStore: SessionStore;
  readonly settingsStore: SettingsStore;
  readonly autoApprovalStore?: AutoApprovalRuleStore;
  readonly assistantStore: AssistantStore;
  readonly providerService: ProviderService;
  readonly trustService: WorkspaceTrustService;
  readonly approvalGate: ApprovalGate;
  readonly orchestrator?: SubagentOrchestrator;
  readonly wsHub: WsHub;
  readonly managed: Map<string, ManagedSession>;
  readonly onStatusChange: (
    managed: ManagedSession,
    status: SessionRunStatus,
    errorMessage?: string,
  ) => void;
  readonly onQueueUpdate: (sessionId: string) => void;
  readonly onSettled: (
    managed: ManagedSession,
    status: SessionRunStatus,
    errorMessage?: string,
  ) => void;
}

export class SessionRuntimeRegistry {
  private readonly opening = new Map<string, Promise<ManagedSession>>();
  private readonly messageIdsBySession = new Map<string, Map<string, string>>();
  private readonly pendingReload = new Set<string>();

  constructor(private readonly options: SessionRuntimeRegistryOptions) {}

  isOpening(sessionId: string): boolean {
    return this.opening.has(sessionId);
  }

  markPendingReload(sessionId: string): void {
    this.pendingReload.add(sessionId);
  }

  consumePendingReload(sessionId: string): boolean {
    return this.pendingReload.delete(sessionId);
  }

  async ensure(record: SessionRecord): Promise<ManagedSession> {
    const opening = this.opening.get(record.id);
    if (opening) {
      await opening;
      // Configuration can change while a read-only context request opens a session.
      return this.ensure(record);
    }
    const pending = Promise.resolve().then(() => this.ensureCurrent(record.id));
    this.opening.set(record.id, pending);
    try {
      return await pending;
    } finally {
      if (this.opening.get(record.id) === pending) {
        this.opening.delete(record.id);
      }
    }
  }

  private async ensureCurrent(sessionId: string): Promise<ManagedSession> {
    const record = this.options.sessionStore.getById(sessionId);
    if (!record) {
      throw new ServiceError(404, 'session_not_found', '未找到指定会话');
    }
    if (
      await isSessionWorkspaceMissing(record, this.options.config.freeChatDir)
    ) {
      throw new ServiceError(
        409,
        'workspace_missing',
        '原工作区不可用，请选择新目录继续',
      );
    }
    const existing = this.options.managed.get(record.id);
    if (
      existing &&
      (existing.isPreparingPrompt ||
        existing.queueing ||
        isSessionRunBusy(existing.status))
    ) {
      return existing;
    }
    const assistant = resolveAssistantDefaults(
      record.assistantId,
      this.options.assistantStore,
    );
    const needsReload = this.pendingReload.delete(record.id);
    if (
      existing &&
      !needsReload &&
      JSON.stringify(existing.assistant) === JSON.stringify(assistant)
    ) {
      return existing;
    }

    if (existing) {
      await existing.activePrompt;
      await this.dispose(record.id);
    }

    const sessionManager = await openConsistentSessionManager(
      record,
      this.options.config.sessionsDir,
    );
    const managed = await this.open({
      cwd: record.cwd,
      sessionManager,
      isWorkspaceSession: record.workspaceId !== null,
      modelProvider: record.modelOverrideProvider ?? assistant.modelProvider,
      modelId: record.modelOverrideId ?? assistant.modelId,
      thinkingLevel: (record.thinkingOverride ??
        assistant.thinkingLevel) as ThinkingLevelSetting | null,
      assistant,
    });
    if (existing) {
      managed.status = existing.status;
      managed.errorMessage = existing.errorMessage;
      managed.turnBaseline = existing.turnBaseline;
    }
    return managed;
  }

  open(options: ManagedSessionOpenOptions): Promise<ManagedSession> {
    const sessionId = options.sessionManager.getSessionId();
    const codemode = this.options.settingsStore.getJson<{
      mode?: 'on' | 'only';
      inlineBudget?: number;
    }>(SETTINGS_KEYS.codemodeSettings, {});
    const advancedSettings = normalizeAdvancedSettings(
      this.options.settingsStore.getJson<Partial<RuntimeAdvancedSettings>>(
        SETTINGS_KEYS.advancedSettings,
        DEFAULT_ADVANCED_SETTINGS,
      ),
    );
    const getIsProjectTrusted = () =>
      options.isWorkspaceSession &&
      this.options.trustService.isPathTrusted(options.cwd);
    const isProjectTrusted = getIsProjectTrusted();
    const getParentModel = () => {
      const active = this.options.managed.get(sessionId)?.runtime.session.model;
      if (active) {
        return { providerId: active.provider, modelId: active.id };
      }
      const record = this.options.sessionStore.getById(sessionId);
      const providerId = record?.modelOverrideProvider ?? record?.modelProvider;
      const modelId = record?.modelOverrideId ?? record?.modelId;
      return providerId && modelId ? { providerId, modelId } : undefined;
    };
    const getPolicy = () => {
      const record = this.options.sessionStore.getById(sessionId);
      return parseApprovalPolicy(
        record?.approvalPolicy ??
          this.options.settingsStore.getSnapshot().approvalPolicy,
      );
    };
    const listAutoApprovalRules = () =>
      this.options.autoApprovalStore?.listEnabled() ?? [];
    const extraExtensions = this.options.orchestrator
      ? [
          this.options.orchestrator.createDelegateExtension({
            parentSessionId: sessionId,
            cwd: options.cwd,
            isWorkspaceSession: options.isWorkspaceSession,
            isProjectTrusted,
            getIsProjectTrusted,
            getParentModel,
            depth: 1,
            getPolicy,
            listAutoApprovalRules,
          }),
        ]
      : [];
    return openManagedSessionEntry({
      ...options,
      isProjectTrusted,
      agentDir: this.options.config.agentDir,
      providerService: this.options.providerService,
      approvalGate: this.options.approvalGate,
      extraExtensions,
      codemodeMode: codemode.mode === 'only' ? 'only' : 'on',
      codemodeInlineBudget: codemode.inlineBudget ?? 0,
      advancedSettings,
      getPolicy,
      listAutoApprovalRules,
      wsHub: this.options.wsHub,
      onStatusChange: this.options.onStatusChange,
      onSettled: this.options.onSettled,
      onQueueUpdate: this.options.onQueueUpdate,
      initialMessageSeq: this.getLatestMessageSequence(sessionId),
      onMessagePersisted: (message, streamId) => {
        queueMicrotask(() => {
          const entry = options.sessionManager.getLeafEntry();
          if (entry?.type === 'message') {
            if (entry.message === message) {
              this.messageIdsFor(sessionId).set(entry.id, streamId);
            }
          }
        });
      },
      register: (managed) =>
        this.options.managed.set(managed.sessionId, managed),
    });
  }

  async dispose(sessionId: string): Promise<void> {
    this.pendingReload.delete(sessionId);
    const managed = this.options.managed.get(sessionId);
    if (!managed) return;
    this.options.approvalGate.cancelForSession(sessionId);
    managed.unsubscribe();
    this.options.managed.delete(sessionId);
    await managed.runtime.dispose();
  }

  forgetSession(sessionId: string): void {
    this.messageIdsBySession.delete(sessionId);
  }

  messageIdForEntry(sessionId: string, entryId: string): string | undefined {
    return this.messageIdsBySession.get(sessionId)?.get(entryId);
  }

  persistedEntryIdForMessage(sessionId: string, messageId: string): string {
    const mapping = this.messageIdsBySession.get(sessionId);
    if (!mapping) return messageId;
    for (const [entryId, projectedId] of mapping) {
      if (projectedId === messageId) return entryId;
    }
    return messageId;
  }

  private messageIdsFor(sessionId: string): Map<string, string> {
    let mapping = this.messageIdsBySession.get(sessionId);
    if (!mapping) {
      mapping = new Map();
      this.messageIdsBySession.set(sessionId, mapping);
    }
    return mapping;
  }

  private getLatestMessageSequence(sessionId: string): number {
    let latest = 0;
    for (const messageId of this.messageIdsFor(sessionId).values()) {
      const sequence = parseStreamMessageSequence(sessionId, messageId);
      if (sequence !== null) latest = Math.max(latest, sequence);
    }
    return latest;
  }
}
