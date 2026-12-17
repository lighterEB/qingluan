import type { RuntimeConfig } from '../config.js';
import {
  DEFAULT_ASSISTANT_ID,
  type AssistantStore,
} from '../database/assistant-store.js';
import type { AutoApprovalRuleStore } from '../database/auto-approval-store.js';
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
import { isPatternForbidden, suggestWhitelistRule } from './auto-approval.js';
import {
  archiveManagedSession,
  deleteManagedSession,
  renameManagedSession,
  updateManagedApprovalPolicy,
  updateManagedAssistant,
  type SessionAdministrationDeps,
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
  isProviderSessionBusy,
  isManagedSessionBusy,
  isSessionRunBusy,
  isWorkspaceSessionBusy,
  listActiveStatusSummaries,
  reserveManagedSessionPrompt,
  resolveManagedApproval,
  startManagedPrompt,
  stopManagedSession,
  updateManagedStatus,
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
    private readonly autoApprovalStore?: AutoApprovalRuleStore,
  ) {
    this.sessionsDir = config.sessionsDir;
    const getRecordOrThrow = (id: string) => this.getRecordOrThrow(id);
    const setStatus = (
      m: ManagedSession,
      s: SessionStatusSummary['status'],
      err?: string,
    ) => updateManagedStatus(wsHub, m, s, err);
    const shared = {
      config,
      workspaceStore,
      sessionStore,
      settingsStore,
      autoApprovalStore,
      assistantStore,
      providerService,
      trustService,
      approvalGate: this.approvalGate,
      promptReservations: this.promptReservations,
      wsHub,
      managed: this.managed,
      getRecordOrThrow,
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
      onSettled: (m, s, err) => {
        this.queueService.recover(m);
        sessionStore.touch(m.sessionId, new Date().toISOString());
        setStatus(m, s, err);
      },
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
      isBusy: (managed) => isSessionRunBusy(managed.status),
      startPrompt: (managed, msg) =>
        startManagedPrompt(this.execDeps, managed, msg),
    };
    this.adminDeps = {
      ...shared,
      runtimeRegistry: this.runtimeRegistry,
      reserve: (id) => this.promptReservations.reserve(id),
      assertNotBusy,
    };
    this.branchDeps = {
      ...shared,
      sessionsDir: config.sessionsDir,
      freeChatDir: config.freeChatDir,
      runtimeRegistry: this.runtimeRegistry,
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
    return countActiveSessions(this.execDeps);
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
    return isProviderSessionBusy(this.execDeps, providerId);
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
        ? (pending) => {
            if (pending.isRedline) {
              throw new ServiceError(
                400,
                'redline_not_whitelistable',
                '高危红线操作禁止加入白名单',
              );
            }
            const suggested = suggestWhitelistRule(
              pending.toolName,
              pending.input,
            );
            if (!suggested) {
              throw new ServiceError(
                400,
                'not_whitelistable',
                '该操作无法提取为安全的白名单规则',
              );
            }
            const forbidden = isPatternForbidden(
              suggested.pattern,
              suggested.kind,
            );
            if (forbidden) {
              throw new ServiceError(
                400,
                'redline_not_whitelistable',
                forbidden,
              );
            }
            this.autoApprovalStore?.upsertEnabled(
              suggested.pattern,
              suggested.kind,
            );
          }
        : undefined,
    );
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
    const affected = this.sessionStore
      .list()
      .filter((record) => record.assistantId === assistantId);
    for (const record of affected) {
      assertManagedSessionNotBusy(this.execDeps, record.id);
    }
    this.adminDeps.assistantStore.delete(assistantId);
    for (const record of affected) {
      this.wsHub.broadcast({ type: 'session.updated', sessionId: record.id });
      this.wsHub.broadcast({ type: 'context.updated', sessionId: record.id });
    }
  }

  async deleteSession(sessionId: string, archivedOnly = false): Promise<void> {
    await deleteManagedSession(this.adminDeps, sessionId, archivedOnly);
    this.queueService.forget(sessionId);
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
        !this.runtimeRegistry.isOpening(id)
      ) {
        await this.runtimeRegistry.dispose(id);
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
