import { rm } from 'node:fs/promises';

import type { RuntimeConfig } from '../config.js';
import type { AssistantStore } from '../database/assistant-store.js';
import type { SessionRecord, SessionStore } from '../database/session-store.js';
import type {
  ApprovalPolicy,
  SettingsStore,
  ThinkingLevelSetting,
} from '../database/settings-store.js';
import type { WorkspaceStore } from '../database/workspace-store.js';
import type { GitBaseline } from '../git/git-service.js';
import { ProviderService, ServiceError } from '../settings/provider-service.js';
import { parseApprovalPolicy } from '../settings/approval-policy.js';
import type {
  SessionRunStatus,
  SessionStatusSummary,
} from '../transport/events.js';
import type { WsHub } from '../transport/ws-hub.js';
import type { WorkspaceTrustService } from '../workspace/trust-service.js';
import { ApprovalGate } from './approval-gate.js';
import {
  createContinuedWorkspaceSession,
  createForkedSessionRecord,
} from './session-branching.js';
import {
  compactManagedSession,
  reloadWorkspaceSessionsTrust,
} from './session-context.js';
import {
  dispatchFollowUpMessage,
  dispatchNewSession,
  SessionPromptReservations,
  type SessionDispatchDeps,
} from './session-dispatch.js';
import {
  SessionQueryService,
  type SessionQueryDeps,
} from './session-queries.js';
import { loadSessionSkills } from './session-resources.js';
import type {
  IncomingAttachment,
  PreparedMessage,
} from './message-attachments.js';
import { SessionRuntimeRegistry } from './session-runtime-registry.js';
import {
  resolveWorkspaceCwd,
  toSessionSummarySync,
  type CompactionResultDto,
  type ContextFilePreviewDto,
  type ManagedSession,
  type SessionContextDto,
  type SessionDetailDto,
  type SessionSummaryDto,
} from './session-types.js';

export type {
  CompactionResultDto,
  ContextFilePreviewDto,
  SessionContextDto,
  SessionDetailDto,
  SessionSummaryDto,
};

function isSessionRunBusy(status: SessionRunStatus): boolean {
  return (
    status === 'running' ||
    status === 'waiting_approval' ||
    status === 'stopping'
  );
}

export class QingluanSessionCoordinator {
  private readonly managed = new Map<string, ManagedSession>();
  private readonly promptReservations = new SessionPromptReservations();
  private readonly approvalGate = new ApprovalGate();
  private readonly runtimeRegistry: SessionRuntimeRegistry;
  readonly queries: SessionQueryService;

  constructor(
    private readonly config: RuntimeConfig,
    private readonly workspaceStore: WorkspaceStore,
    private readonly sessionStore: SessionStore,
    private readonly settingsStore: SettingsStore,
    private readonly assistantStore: AssistantStore,
    private readonly providerService: ProviderService,
    private readonly trustService: WorkspaceTrustService,
    private readonly wsHub: WsHub,
  ) {
    this.runtimeRegistry = new SessionRuntimeRegistry({
      config,
      sessionStore,
      settingsStore,
      assistantStore: this.assistantStore,
      providerService,
      trustService,
      approvalGate: this.approvalGate,
      wsHub,
      managed: this.managed,
      onStatusChange: (managed, status, errorMessage) =>
        this.updateManagedStatus(managed, status, errorMessage),
      onSettled: (managed, status, errorMessage) => {
        this.sessionStore.touch(managed.sessionId, new Date().toISOString());
        this.updateManagedStatus(managed, status, errorMessage);
      },
    });
    this.queries = new SessionQueryService(this.queryDeps());
  }

  getActiveTaskCount(): number {
    let count = 0;
    for (const item of this.managed.values()) {
      if (this.isSessionBusy(item.sessionId)) count += 1;
    }
    return count;
  }

  isWorkspaceBusy(workspaceId: string): boolean {
    return this.sessionStore
      .listByWorkspace(workspaceId)
      .some((record) => this.isSessionBusy(record.id));
  }

  isBusyWithProvider(providerId: string): boolean {
    for (const item of this.managed.values()) {
      if (
        this.isSessionBusy(item.sessionId) &&
        item.runtime.session.model?.provider === providerId
      ) {
        return true;
      }
    }
    return false;
  }

  getTurnBaseline(sessionId?: string): GitBaseline | null {
    return sessionId
      ? (this.managed.get(sessionId)?.turnBaseline ?? null)
      : null;
  }

  getActiveStatusSummaries(): SessionStatusSummary[] {
    return [...this.managed.values()].map((item) => ({
      sessionId: item.sessionId,
      status: item.status,
      ...(item.errorMessage ? { errorMessage: item.errorMessage } : {}),
    }));
  }

  async submitNewSession(input: {
    text: string;
    workspaceId?: string | null;
    assistantId?: string | null;
    modelProvider?: string | null;
    modelId?: string | null;
    thinkingLevel?: ThinkingLevelSetting | null;
    approvalPolicy?: ApprovalPolicy | null;
    attachments?: IncomingAttachment[];
    fileRefs?: string[];
  }): Promise<SessionDetailDto> {
    const sessionId = await dispatchNewSession(this.dispatchDeps(), input);
    return this.queries.getSessionDetail(sessionId);
  }

  async sendMessage(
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
    return dispatchFollowUpMessage(this.dispatchDeps(), sessionId, input);
  }

  private dispatchDeps(): SessionDispatchDeps {
    return {
      config: this.config,
      sessionStore: this.sessionStore,
      settingsStore: this.settingsStore,
      assistantStore: this.assistantStore,
      providerService: this.providerService,
      resolveTargetCwd: (workspaceId) => this.resolveTargetCwd(workspaceId),
      openManagedEntry: (options) => this.runtimeRegistry.open(options),
      ensureManagedSession: (record) => this.runtimeRegistry.ensure(record),
      reservePrompt: (sessionId) => this.reservePrompt(sessionId),
      getRecordOrThrow: (id) => this.getRecordOrThrow(id),
      isBusy: (managed) => isSessionRunBusy(managed.status),
      startPrompt: (managed, text) => this.startPrompt(managed, text),
    };
  }

  async stopSession(sessionId: string): Promise<void> {
    this.getRecordOrThrow(sessionId);
    const managed = this.managed.get(sessionId);
    if (!managed || !isSessionRunBusy(managed.status)) return;
    this.updateManagedStatus(managed, 'stopping');
    await managed.runtime.session.abort();
    await managed.activePrompt?.catch(() => undefined);
  }

  resolveApproval(
    sessionId: string,
    approvalId: string,
    decision: 'allow' | 'deny',
    reason?: string,
  ): void {
    this.getRecordOrThrow(sessionId);
    if (!this.approvalGate.resolve(sessionId, approvalId, decision, reason)) {
      throw new ServiceError(404, 'approval_not_found', '未找到待处理的审批项');
    }
  }

  renameSession(sessionId: string, title: string): SessionSummaryDto {
    const trimmed = title.trim();
    if (!trimmed)
      throw new ServiceError(400, 'invalid_title', '会话名称不能为空');
    const record = this.getRecordOrThrow(sessionId);
    this.assertNotBusy(sessionId);
    this.sessionStore.updateTitle(record.id, trimmed, new Date().toISOString());
    this.managed.get(sessionId)?.runtime.session.setSessionName(trimmed);
    this.wsHub.broadcast({ type: 'session.updated', sessionId });
    return toSessionSummarySync(
      this.getRecordOrThrow(sessionId),
      this.managed.get(sessionId),
      this.approvalGate,
    );
  }

  setArchived(sessionId: string, archived: boolean): SessionSummaryDto {
    const record = this.getRecordOrThrow(sessionId);
    this.assertNotBusy(sessionId);
    this.sessionStore.updateArchived(
      record.id,
      archived,
      new Date().toISOString(),
    );
    this.wsHub.broadcast({ type: 'session.updated', sessionId });
    return toSessionSummarySync(
      this.getRecordOrThrow(sessionId),
      this.managed.get(sessionId),
      this.approvalGate,
    );
  }

  async updateSessionApprovalPolicy(
    sessionId: string,
    approvalPolicy: ApprovalPolicy,
  ): Promise<SessionSummaryDto> {
    const policy = parseApprovalPolicy(approvalPolicy);
    this.getRecordOrThrow(sessionId);
    this.assertNotBusy(sessionId);
    const release = this.promptReservations.reserve(sessionId);
    try {
      this.sessionStore.updateApprovalPolicy(
        sessionId,
        policy,
        new Date().toISOString(),
      );
      const managed = this.managed.get(sessionId);
      if (managed && managed.toolsEnabled !== (policy !== 'disabled')) {
        await this.runtimeRegistry.dispose(sessionId);
      }
      this.wsHub.broadcast({ type: 'session.updated', sessionId });
      this.wsHub.broadcast({ type: 'context.updated', sessionId });
      return toSessionSummarySync(
        this.getRecordOrThrow(sessionId),
        this.managed.get(sessionId),
        this.approvalGate,
      );
    } finally {
      release();
    }
  }

  async deleteSession(sessionId: string): Promise<void> {
    const record = this.getRecordOrThrow(sessionId);
    this.assertNotBusy(sessionId);
    await this.runtimeRegistry.dispose(sessionId);
    await rm(record.sessionFile, { force: true });
    this.sessionStore.delete(sessionId);
    this.runtimeRegistry.forgetSession(sessionId);
    this.wsHub.broadcast({ type: 'session.updated', sessionId });
  }

  async forkSession(
    sessionId: string,
    entryId?: string,
  ): Promise<SessionDetailDto> {
    const source = this.getRecordOrThrow(sessionId);
    this.assertNotBusy(sessionId);
    const newId = createForkedSessionRecord({
      source,
      sessionsDir: this.config.sessionsDir,
      sessionStore: this.sessionStore,
      wsHub: this.wsHub,
      entryId: entryId
        ? this.runtimeRegistry.persistedEntryIdForMessage(sessionId, entryId)
        : undefined,
    });
    return this.queries.getSessionDetail(newId);
  }

  async continueInWorkspace(
    sessionId: string,
    targetWorkspaceId: string,
    archiveSource: boolean,
  ): Promise<SessionDetailDto> {
    const source = this.getRecordOrThrow(sessionId);
    this.assertNotBusy(sessionId);
    const { cwd, workspaceId } = await this.resolveTargetCwd(targetWorkspaceId);
    if (!workspaceId) {
      throw new ServiceError(400, 'invalid_workspace', '请选择目标工作区');
    }
    const newId = createContinuedWorkspaceSession({
      source,
      targetWorkspaceId: workspaceId,
      targetCwd: cwd,
      sessionsDir: this.config.sessionsDir,
      archiveSource,
      sessionStore: this.sessionStore,
      wsHub: this.wsHub,
    });
    return this.queries.getSessionDetail(newId);
  }

  async compactSession(
    sessionId: string,
    instructions?: string,
  ): Promise<CompactionResultDto> {
    const record = this.getRecordOrThrow(sessionId);
    if (record.archived) {
      throw new ServiceError(
        409,
        'session_archived',
        '已归档会话仅支持只读查看',
      );
    }
    this.assertNotBusy(sessionId);
    const release = this.reservePrompt(sessionId);
    try {
      const managed = await this.runtimeRegistry.ensure(record);
      const result = await compactManagedSession(managed, instructions);
      this.sessionStore.touch(sessionId, new Date().toISOString());
      this.wsHub.broadcast({ type: 'context.updated', sessionId });
      this.wsHub.broadcast({ type: 'session.updated', sessionId });
      return result;
    } finally {
      release();
    }
  }

  async reloadWorkspaceTrust(workspaceId: string): Promise<void> {
    const ws = this.workspaceStore.getById(workspaceId);
    if (!ws) return;
    await reloadWorkspaceSessionsTrust(
      this.managed,
      this.sessionStore,
      workspaceId,
      this.trustService.isPathTrusted(ws.path),
      this.wsHub,
    );
  }

  async reloadResources(): Promise<void> {
    await Promise.allSettled(
      [...this.managed.keys()].map((id) => this.runtimeRegistry.dispose(id)),
    );
    this.wsHub.broadcast({ type: 'resources.reloaded' });
  }

  async getSessionSkills(sessionId: string) {
    return loadSessionSkills({
      record: this.getRecordOrThrow(sessionId),
      managed: this.managed.get(sessionId),
      config: this.config,
      trustService: this.trustService,
    });
  }

  private queryDeps(): SessionQueryDeps {
    return {
      agentDir: this.config.agentDir,
      sessionStore: this.sessionStore,
      managed: this.managed,
      approvalGate: this.approvalGate,
      getRecordOrThrow: (id) => this.getRecordOrThrow(id),
      ensureManagedSession: (record) => this.runtimeRegistry.ensure(record),
      toolsEnabledFor: (record) => this.runtimeRegistry.toolsEnabledFor(record),
      messageIdForEntry: (sessionId, entryId) =>
        this.runtimeRegistry.messageIdForEntry(sessionId, entryId),
    };
  }

  async disposeAll(): Promise<void> {
    this.approvalGate.cancelAll();
    await Promise.allSettled(
      [...this.managed.keys()].map((id) => this.runtimeRegistry.dispose(id)),
    );
  }

  private resolveTargetCwd(
    workspaceId?: string | null,
  ): Promise<{ cwd: string; workspaceId: string | null }> {
    return resolveWorkspaceCwd(
      this.config.freeChatDir,
      this.workspaceStore,
      workspaceId,
    );
  }

  private startPrompt(managed: ManagedSession, message: PreparedMessage): void {
    managed.pendingMessageMetadata = message.metadata ?? undefined;
    this.updateManagedStatus(managed, 'running');
    managed.activePrompt = managed.runtime.session
      .prompt(message.promptText, {
        ...(message.images.length > 0 ? { images: message.images } : {}),
      })
      .catch((error) => {
        const msg = error instanceof Error ? error.message : String(error);
        this.updateManagedStatus(managed, 'failed', msg);
      })
      .finally(() => {
        managed.pendingMessageMetadata = undefined;
      });
  }

  private updateManagedStatus(
    managed: ManagedSession,
    status: SessionRunStatus,
    errorMessage?: string,
  ): void {
    managed.status = status;
    managed.errorMessage = errorMessage;
    this.wsHub.broadcast({
      type: 'session.status',
      sessionId: managed.sessionId,
      status,
      ...(errorMessage ? { errorMessage } : {}),
    });
  }

  private getRecordOrThrow(sessionId: string): SessionRecord {
    const record = this.sessionStore.getById(sessionId);
    if (!record)
      throw new ServiceError(404, 'session_not_found', '未找到指定会话');
    return record;
  }

  private assertNotBusy(sessionId: string): void {
    if (this.isSessionBusy(sessionId)) {
      throw new ServiceError(409, 'session_busy', '任务执行中，无法执行该操作');
    }
  }

  private reservePrompt(sessionId: string): () => void {
    const managed = this.managed.get(sessionId);
    if (managed && isSessionRunBusy(managed.status)) {
      throw new ServiceError(409, 'session_busy', '当前会话正在执行任务');
    }
    return this.promptReservations.reserve(sessionId);
  }

  private isSessionBusy(sessionId: string): boolean {
    if (this.promptReservations.has(sessionId)) return true;
    const managed = this.managed.get(sessionId);
    return Boolean(
      managed &&
      (managed.isPreparingPrompt || isSessionRunBusy(managed.status)),
    );
  }
}
