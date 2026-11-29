import { SessionManager } from '@earendil-works/pi-coding-agent';

import type { RuntimeConfig } from '../config.js';
import type { AssistantStore } from '../database/assistant-store.js';
import { resolveAssistantDefaults } from './assistant-config.js';
import type { SessionRecord, SessionStore } from '../database/session-store.js';
import type {
  ApprovalPolicy,
  SettingsStore,
  ThinkingLevelSetting,
} from '../database/settings-store.js';
import { ProviderService, ServiceError } from '../settings/provider-service.js';
import { parseApprovalPolicy } from '../settings/approval-policy.js';
import type { SessionRunStatus } from '../transport/events.js';
import type { WsHub } from '../transport/ws-hub.js';
import type { WorkspaceTrustService } from '../workspace/trust-service.js';
import type { ApprovalGate } from './approval-gate.js';
import { openManagedSessionEntry } from './session-runtime-factory.js';
import { isDirectory, type ManagedSession } from './session-types.js';

export interface ManagedSessionOpenOptions {
  readonly cwd: string;
  readonly sessionManager: SessionManager;
  readonly isWorkspaceSession: boolean;
  readonly toolsEnabled: boolean;
  readonly modelProvider: string | null;
  readonly modelId: string | null;
  readonly thinkingLevel: ThinkingLevelSetting | null;
  readonly assistantSystemPrompt: string;
  readonly assistantSkillIds: readonly string[];
}

interface SessionRuntimeRegistryOptions {
  readonly config: RuntimeConfig;
  readonly sessionStore: SessionStore;
  readonly settingsStore: SettingsStore;
  readonly assistantStore: AssistantStore;
  readonly providerService: ProviderService;
  readonly trustService: WorkspaceTrustService;
  readonly approvalGate: ApprovalGate;
  readonly wsHub: WsHub;
  readonly managed: Map<string, ManagedSession>;
  readonly onStatusChange: (
    managed: ManagedSession,
    status: SessionRunStatus,
    errorMessage?: string,
  ) => void;
  readonly onSettled: (
    managed: ManagedSession,
    status: SessionRunStatus,
    errorMessage?: string,
  ) => void;
}

function isBusy(managed: ManagedSession): boolean {
  return Boolean(
    managed.isPreparingPrompt ||
    managed.status === 'running' ||
    managed.status === 'waiting_approval' ||
    managed.status === 'stopping',
  );
}

export class SessionRuntimeRegistry {
  private readonly opening = new Map<string, Promise<ManagedSession>>();
  private readonly messageIdsBySession = new Map<string, Map<string, string>>();

  constructor(private readonly options: SessionRuntimeRegistryOptions) {}

  async ensure(record: SessionRecord): Promise<ManagedSession> {
    const opening = this.opening.get(record.id);
    if (opening) return opening;
    const pending = Promise.resolve().then(() => this.ensureCurrent(record));
    this.opening.set(record.id, pending);
    try {
      return await pending;
    } finally {
      if (this.opening.get(record.id) === pending) {
        this.opening.delete(record.id);
      }
    }
  }

  private async ensureCurrent(record: SessionRecord): Promise<ManagedSession> {
    const toolsEnabled = this.getEffectivePolicy(record) !== 'disabled';
    const existing = this.options.managed.get(record.id);
    if (existing?.toolsEnabled === toolsEnabled) return existing;
    if (existing && isBusy(existing)) return existing;
    if (existing) await this.dispose(record.id);
    if (record.workspaceId !== null && !(await isDirectory(record.cwd))) {
      throw new ServiceError(
        409,
        'workspace_missing',
        '原工作区目录已不存在，请选择新目录继续',
      );
    }

    const sessionManager = SessionManager.open(
      record.sessionFile,
      this.options.config.sessionsDir,
    );
    const assistant = resolveAssistantDefaults(
      record.assistantId,
      this.options.assistantStore,
    );
    const managed = await this.open({
      cwd: record.cwd,
      sessionManager,
      isWorkspaceSession: record.workspaceId !== null,
      toolsEnabled,
      modelProvider: record.modelProvider ?? assistant.modelProvider,
      modelId: record.modelId ?? assistant.modelId,
      thinkingLevel: (record.thinkingLevel ??
        assistant.thinkingLevel) as ThinkingLevelSetting | null,
      assistantSystemPrompt: assistant.systemPrompt,
      assistantSkillIds: assistant.skillIds,
    });
    const latestRecord = this.getRecord(record.id, record);
    if (
      managed.toolsEnabled !==
        (this.getEffectivePolicy(latestRecord) !== 'disabled') &&
      !isBusy(managed)
    ) {
      await this.dispose(record.id);
      return this.ensureCurrent(latestRecord);
    }
    return managed;
  }

  open(options: ManagedSessionOpenOptions): Promise<ManagedSession> {
    const sessionId = options.sessionManager.getSessionId();
    return openManagedSessionEntry({
      ...options,
      isProjectTrusted:
        options.isWorkspaceSession &&
        this.options.trustService.isPathTrusted(options.cwd),
      agentDir: this.options.config.agentDir,
      providerService: this.options.providerService,
      approvalGate: this.options.approvalGate,
      getPolicy: () => {
        const record = this.options.sessionStore.getById(sessionId);
        return parseApprovalPolicy(
          record?.approvalPolicy ??
            this.options.settingsStore.getSnapshot().approvalPolicy,
        );
      },
      wsHub: this.options.wsHub,
      onStatusChange: this.options.onStatusChange,
      onSettled: this.options.onSettled,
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

  toolsEnabledFor(record: SessionRecord): boolean {
    return this.getEffectivePolicy(record) !== 'disabled';
  }

  private getEffectivePolicy(record: SessionRecord): ApprovalPolicy {
    return parseApprovalPolicy(
      record.approvalPolicy ??
        this.options.settingsStore.getSnapshot().approvalPolicy,
    );
  }

  private getRecord(id: string, fallback: SessionRecord): SessionRecord {
    return this.options.sessionStore.getById(id) ?? fallback;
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
    const prefix = `stream-${sessionId}-`;
    let latest = 0;
    for (const messageId of this.messageIdsFor(sessionId).values()) {
      if (!messageId.startsWith(prefix)) continue;
      const sequence = Number(messageId.slice(prefix.length));
      if (Number.isInteger(sequence)) latest = Math.max(latest, sequence);
    }
    return latest;
  }
}
