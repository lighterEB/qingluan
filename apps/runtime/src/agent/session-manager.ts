import type { RuntimeConfig } from '../config.js';
import {
  DEFAULT_ASSISTANT_ID,
  type AssistantStore,
} from '../database/assistant-store.js';
import type { AutoApprovalRuleStore } from '../database/auto-approval-store.js';
import type { PipelineStore } from '../database/pipeline-store.js';
import type { SessionRecord, SessionStore } from '../database/session-store.js';
import type {
  ApprovalPolicy,
  SettingsStore,
} from '../database/settings-store.js';
import type { WorkspaceStore } from '../database/workspace-store.js';
import type { GitBaseline } from '../git/git-service.js';
import { ProviderService, ServiceError } from '../settings/provider-service.js';
import type { SessionStatusSummary } from '../transport/events.js';
import type { WsHub } from '../transport/ws-hub.js';
import type { WorkspaceTrustService } from '../workspace/trust-service.js';
import { ApprovalGate } from './approval-gate.js';
import { addPendingApprovalToWhitelist } from './auto-approval.js';
import {
  archiveManagedSession,
  deleteAssistantRecord,
  deleteManagedSession,
  patchManagedSession,
  renameManagedSession,
  updateManagedApprovalPolicy,
  updateManagedAssistant,
  type SessionAdministrationDeps,
  type SessionPatchInput,
} from './session-administration.js';
import {
  continueManagedInWorkspace,
  forkManagedSession,
  type SessionBranchingDeps,
} from './session-branching.js';
import {
  compactSessionRecord,
  reloadWorkspaceTrustById,
  type SessionContextDeps,
} from './session-context.js';
import {
  dispatchFollowUpMessage,
  dispatchNewSession,
  SessionPromptReservations,
  type SessionDispatchDeps,
  type SessionMessageInput,
  type SessionSubmitInput,
} from './session-dispatch.js';
import {
  assertManagedSessionNotBusy,
  countActiveSessions,
  createManagedStatusSetter,
  isProviderSessionBusy,
  isManagedSessionBusy,
  isSessionRunBusy,
  isWorkspaceSessionBusy,
  listActiveStatusSummaries,
  reserveManagedSessionPrompt,
  resolveManagedApproval,
  startManagedPrompt,
  stopManagedSession,
  type SessionExecutionDeps,
} from './session-execution.js';
import { SessionQueueService, type QueueMode } from './session-queue.js';
import { SessionQueryService } from './session-queries.js';
import { loadSessionSkillsById } from './session-resources.js';
import { SessionRuntimeRegistry } from './session-runtime-registry.js';
import {
  diagnoseSessionStorage,
  type SessionStorageDiagnostics,
} from './session-storage-diagnostics.js';
import { SubagentOrchestrator } from './subagent-orchestrator.js';
import type {
  CompactionResultDto,
  ManagedSession,
  SessionDetailDto,
  SessionSummaryDto,
} from './session-types.js';

export class QingluanSessionCoordinator {
  private readonly sessionsDir: string;
  private readonly managed = new Map<string, ManagedSession>();
  private readonly promptReservations = new SessionPromptReservations();
  private readonly pendingSubmissions = new Set<SessionSubmitInput>();
  private changingPackages = false;
  private readonly approvalGate = new ApprovalGate();
  private readonly runtimeRegistry: SessionRuntimeRegistry;
  private readonly execDeps: SessionExecutionDeps;
  private readonly dispatchDeps: SessionDispatchDeps;
  private readonly adminDeps: SessionAdministrationDeps;
  private readonly branchDeps: SessionBranchingDeps;
  private readonly contextDeps: SessionContextDeps &
    Parameters<typeof loadSessionSkillsById>[0];
  private readonly queueService: SessionQueueService;
  readonly orchestrator: SubagentOrchestrator;
  readonly queries: SessionQueryService;

  constructor(
    config: RuntimeConfig,
    workspaceStore: WorkspaceStore,
    private readonly sessionStore: SessionStore,
    settingsStore: SettingsStore,
    assistantStore: AssistantStore,
    providerService: ProviderService,
    trustService: WorkspaceTrustService,
    private readonly wsHub: WsHub,
    pipelineStore: PipelineStore,
    private readonly autoApprovalStore?: AutoApprovalRuleStore,
  ) {
    this.sessionsDir = config.sessionsDir;
    const setStatus = createManagedStatusSetter(wsHub);
    const shared = {
      config,
      workspaceStore,
      sessionStore,
      settingsStore,
      autoApprovalStore,
      pipelineStore,
      assistantStore,
      providerService,
      trustService,
      approvalGate: this.approvalGate,
      promptReservations: this.promptReservations,
      wsHub,
      managed: this.managed,
      getRecordOrThrow: (id: string) => this.getRecordOrThrow(id),
      hasActiveSubagents: (id: string) => this.orchestrator.hasActiveRuns(id),
      listActiveSubagentSessions: () => this.orchestrator.getActiveSessionIds(),
    };
    this.orchestrator = new SubagentOrchestrator(
      config,
      assistantStore,
      providerService,
      this.approvalGate,
      wsHub,
    );
    this.queueService = new SessionQueueService(shared);
    this.runtimeRegistry = new SessionRuntimeRegistry({
      ...shared,
      orchestrator: this.orchestrator,
      onStatusChange: setStatus,
      onQueueUpdate: (id) => this.queueService.publish(id),
      onSettled: (m, s, err) => this.handleSessionSettled(setStatus, m, s, err),
    });
    this.execDeps = shared;
    const ensureManagedSession = (record: SessionRecord) => {
      this.assertResourcesAvailable();
      return this.runtimeRegistry.ensure(record);
    };
    const assertNotBusy = (id: string) => this.assertSessionNotBusy(id);
    const reservePrompt = (id: string) => this.reserveSessionPrompt(id);
    this.dispatchDeps = {
      ...shared,
      openManagedEntry: (opts) => this.runtimeRegistry.open(opts),
      disposeManagedSession: (id) => this.runtimeRegistry.dispose(id),
      ensureManagedSession,
      reservePrompt,
      isBusy: (managed) =>
        isSessionRunBusy(managed.status) ||
        this.orchestrator.hasActiveRuns(managed.sessionId),
      startPrompt: (managed, msg) =>
        startManagedPrompt(this.execDeps, managed, msg),
    };
    this.adminDeps = {
      ...shared,
      runtimeRegistry: this.runtimeRegistry,
      reserve: (id) => this.promptReservations.reserve(id),
      assertNotBusy,
      assertRoleNotBusy: (roleId) => this.assertRoleNotBusy(roleId),
    };
    this.branchDeps = {
      ...shared,
      sessionsDir: config.sessionsDir,
      freeChatDir: config.freeChatDir,
      runtimeRegistry: this.runtimeRegistry,
      reserve: (id) => this.promptReservations.reserve(id),
      assertNotBusy,
    };
    this.contextDeps = {
      ...shared,
      assertNotBusy,
      reservePrompt,
      ensureManagedSession,
    };
    this.queries = new SessionQueryService({
      ...shared,
      agentDir: config.agentDir,
      queueSnapshot: (id) => this.queueService.snapshot(id),
      freeChatDir: config.freeChatDir,
      ensureManagedSession,
      messageIdForEntry: (sid, eid) =>
        this.runtimeRegistry.messageIdForEntry(sid, eid),
    });
  }

  private assertRoleNotBusy(roleId: string): void {
    if (!this.orchestrator.isRoleBusy(roleId)) return;
    throw new ServiceError(
      409,
      'session_busy',
      '角色正在执行子代理任务，暂不可删除',
    );
  }

  private handleSessionSettled(
    setStatus: ReturnType<typeof createManagedStatusSetter>,
    managed: ManagedSession,
    status: Parameters<ReturnType<typeof createManagedStatusSetter>>[1],
    errorMessage?: string,
  ): void {
    this.queueService.recover(managed);
    this.sessionStore.touch(managed.sessionId, new Date().toISOString());
    setStatus(managed, status, errorMessage);
    if (
      this.runtimeRegistry.consumePendingReload(managed.sessionId) &&
      !this.orchestrator.hasActiveRuns(managed.sessionId)
    ) {
      void this.runtimeRegistry.dispose(managed.sessionId);
    }
  }

  private assertSessionNotBusy(id: string): void {
    assertManagedSessionNotBusy(this.execDeps, id);
    if (this.runtimeRegistry.isOpening(id)) {
      throw new ServiceError(409, 'session_busy', '会话正在加载，请稍后重试');
    }
  }

  private reserveSessionPrompt(id: string) {
    this.assertResourcesAvailable();
    return reserveManagedSessionPrompt(this.execDeps, id);
  }

  getActiveTaskCount(): number {
    return countActiveSessions(this.execDeps) + this.pendingSubmissions.size;
  }

  getSessionStorageDiagnostics(): Promise<SessionStorageDiagnostics> {
    return diagnoseSessionStorage(this.sessionStore, this.sessionsDir);
  }

  isWorkspaceBusy(workspaceId: string): boolean {
    return (
      [...this.pendingSubmissions].some(
        (input) => input.workspaceId === workspaceId,
      ) || isWorkspaceSessionBusy(this.execDeps, this.sessionStore, workspaceId)
    );
  }

  isBusyWithProvider(providerId: string): boolean {
    return (
      isProviderSessionBusy(this.execDeps, providerId) ||
      this.orchestrator.isProviderBusy(providerId)
    );
  }

  getTurnBaseline(sessionId?: string): GitBaseline | null {
    return sessionId
      ? (this.managed.get(sessionId)?.turnBaseline ?? null)
      : null;
  }

  getActiveStatusSummaries(): SessionStatusSummary[] {
    return listActiveStatusSummaries(this.managed);
  }

  async submitNewSession(input: SessionSubmitInput): Promise<SessionDetailDto> {
    this.assertResourcesAvailable();
    this.pendingSubmissions.add(input);
    try {
      const sessionId = await dispatchNewSession(this.dispatchDeps, input);
      return this.queries.getSessionDetail(sessionId);
    } finally {
      this.pendingSubmissions.delete(input);
    }
  }

  async sendMessage(
    sessionId: string,
    input: SessionMessageInput,
  ): Promise<void> {
    return dispatchFollowUpMessage(this.dispatchDeps, sessionId, input);
  }

  async queueMessage(sessionId: string, mode: QueueMode, text: string) {
    this.assertResourcesAvailable();
    return this.queueService.enqueue(sessionId, mode, text);
  }

  retrieveQueue(sessionId: string): string[] {
    return this.queueService.retrieve(sessionId);
  }

  async stopSession(sessionId: string): Promise<void> {
    this.orchestrator.cancelAllForSession(sessionId);
    return stopManagedSession(this.execDeps, sessionId, (m) =>
      this.queueService.recover(m),
    );
  }

  resolveApproval(
    sessionId: string,
    approvalId: string,
    decision: 'allow' | 'deny',
    reason?: string,
    addToWhitelist?: boolean,
  ): void {
    resolveManagedApproval(
      this.execDeps,
      sessionId,
      approvalId,
      decision,
      reason,
      addToWhitelist
        ? (pending) =>
            addPendingApprovalToWhitelist(this.autoApprovalStore, pending)
        : undefined,
    );
  }

  patchSession(sessionId: string, patch: SessionPatchInput): SessionSummaryDto {
    return patchManagedSession(this.adminDeps, sessionId, patch);
  }

  renameSession(sessionId: string, title: string): SessionSummaryDto {
    return renameManagedSession(this.adminDeps, sessionId, title);
  }

  setArchived(sessionId: string, archived: boolean): SessionSummaryDto {
    return archiveManagedSession(this.adminDeps, sessionId, archived);
  }

  async updateSessionApprovalPolicy(
    sessionId: string,
    approvalPolicy: ApprovalPolicy,
  ): Promise<SessionSummaryDto> {
    return updateManagedApprovalPolicy(
      this.adminDeps,
      sessionId,
      approvalPolicy,
    );
  }

  updateSessionAssistant(
    sessionId: string,
    assistantId: string | null,
  ): SessionSummaryDto {
    return updateManagedAssistant(this.adminDeps, sessionId, assistantId);
  }

  notifyAssistantChanged(assistantId: string): void {
    for (const record of this.sessionStore.list()) {
      if ((record.assistantId ?? DEFAULT_ASSISTANT_ID) === assistantId) {
        this.wsHub.broadcast({ type: 'context.updated', sessionId: record.id });
      }
    }
  }

  deleteAssistant(assistantId: string): void {
    deleteAssistantRecord(this.adminDeps, assistantId);
  }

  async deleteSession(sessionId: string, archivedOnly = false): Promise<void> {
    await deleteManagedSession(this.adminDeps, sessionId, archivedOnly);
    this.queueService.forget(sessionId);
    this.orchestrator.cleanupForSession(sessionId);
  }

  async forkSession(
    sessionId: string,
    entryId?: string,
  ): Promise<SessionDetailDto> {
    const newId = await forkManagedSession(this.branchDeps, sessionId, entryId);
    return this.queries.getSessionDetail(newId);
  }

  async continueInWorkspace(
    sessionId: string,
    targetWorkspaceId: string,
    archiveSource: boolean,
  ): Promise<SessionDetailDto> {
    const newId = await continueManagedInWorkspace(
      this.branchDeps,
      sessionId,
      targetWorkspaceId,
      archiveSource,
    );
    return this.queries.getSessionDetail(newId);
  }

  async compactSession(
    sessionId: string,
    instructions?: string,
  ): Promise<CompactionResultDto> {
    return compactSessionRecord(this.contextDeps, sessionId, instructions);
  }

  async reloadWorkspaceTrust(workspaceId: string): Promise<void> {
    await reloadWorkspaceTrustById(this.contextDeps, workspaceId);
  }

  assertResourcesAvailable(): void {
    if (this.changingPackages) {
      throw new ServiceError(409, 'resources_busy', '正在更新资源，请稍后重试');
    }
  }

  async changeInstalledPackages<T>(
    workspaceId: string | undefined,
    operation: () => Promise<T>,
  ): Promise<T> {
    this.assertResourcesAvailable();
    const records = this.sessionStore
      .list()
      .filter(
        (record) =>
          workspaceId === undefined || record.workspaceId === workspaceId,
      );
    if (
      this.pendingSubmissions.size > 0 ||
      records.some(
        (record) =>
          this.runtimeRegistry.isOpening(record.id) ||
          isManagedSessionBusy(this.execDeps, record.id),
      )
    ) {
      throw new ServiceError(
        409,
        'session_busy',
        '请在相关任务结束后安装或卸载扩展包',
      );
    }
    const result = await this.saveResourceConfiguration(async () => {
      for (const record of records)
        await this.runtimeRegistry.dispose(record.id);
      return operation();
    });
    this.wsHub.broadcast({ type: 'resources.reloaded' });
    return result;
  }

  async saveResourceConfiguration<T>(operation: () => Promise<T>): Promise<T> {
    this.assertResourcesAvailable();
    this.changingPackages = true;
    try {
      return await operation();
    } finally {
      this.changingPackages = false;
    }
  }

  async reloadResources(): Promise<void> {
    await this.changeInstalledPackages(undefined, async () => undefined);
  }

  async notifyPromptsChanged(): Promise<void> {
    for (const [id, managed] of [...this.managed.entries()]) {
      if (
        !isSessionRunBusy(managed.status) &&
        !this.runtimeRegistry.isOpening(id) &&
        !this.orchestrator.hasActiveRuns(id)
      ) {
        await this.runtimeRegistry.dispose(id);
      } else {
        this.runtimeRegistry.markPendingReload(id);
      }
    }
    this.wsHub.broadcast({ type: 'resources.reloaded' });
  }

  async getSessionSkills(sessionId: string) {
    this.assertResourcesAvailable();
    return loadSessionSkillsById(this.contextDeps, sessionId);
  }

  async disposeAll(): Promise<void> {
    this.approvalGate.cancelAll();
    await this.orchestrator.shutdown();
    await this.disposeManagedRuntimes();
  }

  private async disposeManagedRuntimes(): Promise<void> {
    await Promise.allSettled(
      [...this.managed.keys()].map((id) => this.runtimeRegistry.dispose(id)),
    );
  }

  private getRecordOrThrow(sessionId: string): SessionRecord {
    const record = this.sessionStore.getById(sessionId);
    if (!record) {
      throw new ServiceError(404, 'session_not_found', '未找到指定会话');
    }
    return record;
  }
}
