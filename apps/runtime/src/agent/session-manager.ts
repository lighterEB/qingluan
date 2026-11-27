import { rm } from 'node:fs/promises';

import { SessionManager } from '@earendil-works/pi-coding-agent';

import type { RuntimeConfig } from '../config.js';
import type { SessionRecord, SessionStore } from '../database/session-store.js';
import type {
  SettingsStore,
  ThinkingLevelSetting,
} from '../database/settings-store.js';
import type { WorkspaceStore } from '../database/workspace-store.js';
import type { GitBaseline } from '../git/git-service.js';
import { ProviderService, ServiceError } from '../settings/provider-service.js';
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
  type SessionDispatchDeps,
} from './session-dispatch.js';
import {
  queryContextFile,
  querySessionContext,
  querySessionDetail,
  querySessionList,
  type SessionQueryDeps,
} from './session-queries.js';
import { openManagedSessionEntry } from './session-runtime-factory.js';
import {
  isDirectory,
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

export class QingluanSessionCoordinator {
  private readonly managed = new Map<string, ManagedSession>();
  private readonly approvalGate = new ApprovalGate();

  constructor(
    private readonly config: RuntimeConfig,
    private readonly workspaceStore: WorkspaceStore,
    private readonly sessionStore: SessionStore,
    private readonly settingsStore: SettingsStore,
    private readonly providerService: ProviderService,
    private readonly trustService: WorkspaceTrustService,
    private readonly wsHub: WsHub,
  ) {}

  isBusyStatus(status: SessionRunStatus): boolean {
    return (
      status === 'running' ||
      status === 'waiting_approval' ||
      status === 'stopping'
    );
  }

  getActiveTaskCount(): number {
    let count = 0;
    for (const item of this.managed.values()) {
      if (this.isBusyStatus(item.status)) count += 1;
    }
    return count;
  }

  isWorkspaceBusy(workspaceId: string): boolean {
    return this.sessionStore.listByWorkspace(workspaceId).some((record) => {
      const m = this.managed.get(record.id);
      return m ? this.isBusyStatus(m.status) : false;
    });
  }

  isBusyWithProvider(providerId: string): boolean {
    for (const item of this.managed.values()) {
      if (
        this.isBusyStatus(item.status) &&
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

  async listSessions(): Promise<SessionSummaryDto[]> {
    return querySessionList(this.queryDeps());
  }

  async getSessionDetail(sessionId: string): Promise<SessionDetailDto> {
    return querySessionDetail(this.queryDeps(), sessionId);
  }

  async submitNewSession(input: {
    text: string;
    workspaceId?: string | null;
    modelProvider?: string | null;
    modelId?: string | null;
    thinkingLevel?: ThinkingLevelSetting | null;
  }): Promise<SessionDetailDto> {
    const sessionId = await dispatchNewSession(this.dispatchDeps(), input);
    return this.getSessionDetail(sessionId);
  }

  async sendMessage(
    sessionId: string,
    input: {
      text: string;
      modelProvider?: string | null;
      modelId?: string | null;
      thinkingLevel?: ThinkingLevelSetting | null;
    },
  ): Promise<void> {
    return dispatchFollowUpMessage(this.dispatchDeps(), sessionId, input);
  }

  private dispatchDeps(): SessionDispatchDeps {
    return {
      config: this.config,
      sessionStore: this.sessionStore,
      settingsStore: this.settingsStore,
      providerService: this.providerService,
      resolveTargetCwd: (workspaceId) => this.resolveTargetCwd(workspaceId),
      openManagedEntry: (options) => this.openManagedEntry(options),
      ensureManagedSession: (record) => this.ensureManagedSession(record),
      getRecordOrThrow: (id) => this.getRecordOrThrow(id),
      isBusy: (managed) => this.isBusyStatus(managed.status),
      startPrompt: (managed, text) => this.startPrompt(managed, text),
    };
  }

  async stopSession(sessionId: string): Promise<void> {
    this.getRecordOrThrow(sessionId);
    const managed = this.managed.get(sessionId);
    if (!managed || !this.isBusyStatus(managed.status)) return;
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
    return this.buildSummarySync(this.getRecordOrThrow(sessionId));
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
    return this.buildSummarySync(this.getRecordOrThrow(sessionId));
  }

  async deleteSession(sessionId: string): Promise<void> {
    const record = this.getRecordOrThrow(sessionId);
    this.assertNotBusy(sessionId);
    await this.disposeManaged(sessionId);
    await rm(record.sessionFile, { force: true });
    this.sessionStore.delete(sessionId);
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
      entryId,
    });
    return this.getSessionDetail(newId);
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
    return this.getSessionDetail(newId);
  }

  async getSessionContext(sessionId: string): Promise<SessionContextDto> {
    return querySessionContext(this.queryDeps(), sessionId);
  }

  async getContextFile(
    sessionId: string,
    filePath: string,
  ): Promise<ContextFilePreviewDto> {
    return queryContextFile(this.queryDeps(), sessionId, filePath);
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
    const managed = await this.ensureManagedSession(record);
    const result = await compactManagedSession(managed, instructions);
    this.sessionStore.touch(sessionId, new Date().toISOString());
    this.wsHub.broadcast({ type: 'context.updated', sessionId });
    this.wsHub.broadcast({ type: 'session.updated', sessionId });
    return result;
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

  private queryDeps(): SessionQueryDeps {
    return {
      agentDir: this.config.agentDir,
      sessionStore: this.sessionStore,
      managed: this.managed,
      approvalGate: this.approvalGate,
      getRecordOrThrow: (id) => this.getRecordOrThrow(id),
      ensureManagedSession: (record) => this.ensureManagedSession(record),
    };
  }

  async disposeAll(): Promise<void> {
    this.approvalGate.cancelAll();
    await Promise.allSettled(
      [...this.managed.keys()].map((id) => this.disposeManaged(id)),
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

  private async ensureManagedSession(
    record: SessionRecord,
  ): Promise<ManagedSession> {
    const existing = this.managed.get(record.id);
    if (existing) return existing;
    if (record.workspaceId !== null && !(await isDirectory(record.cwd))) {
      throw new ServiceError(
        409,
        'workspace_missing',
        '原工作区目录已不存在，请选择新目录继续',
      );
    }
    const sessionManager = SessionManager.open(
      record.sessionFile,
      this.config.sessionsDir,
    );
    return this.openManagedEntry({
      cwd: record.cwd,
      sessionManager,
      isWorkspaceSession: record.workspaceId !== null,
      modelProvider: record.modelProvider,
      modelId: record.modelId,
      thinkingLevel: record.thinkingLevel as ThinkingLevelSetting | null,
    });
  }

  private openManagedEntry(options: {
    cwd: string;
    sessionManager: SessionManager;
    isWorkspaceSession: boolean;
    modelProvider: string | null;
    modelId: string | null;
    thinkingLevel: ThinkingLevelSetting | null;
  }): Promise<ManagedSession> {
    return openManagedSessionEntry({
      ...options,
      isProjectTrusted:
        options.isWorkspaceSession &&
        this.trustService.isPathTrusted(options.cwd),
      agentDir: this.config.agentDir,
      providerService: this.providerService,
      approvalGate: this.approvalGate,
      getPolicy: () => this.settingsStore.getSnapshot().approvalPolicy,
      wsHub: this.wsHub,
      onStatusChange: (managed, status, err) =>
        this.updateManagedStatus(managed, status, err),
      onSettled: (managed, status, err) => {
        this.sessionStore.touch(managed.sessionId, new Date().toISOString());
        this.updateManagedStatus(managed, status, err);
      },
      register: (managed) => this.managed.set(managed.sessionId, managed),
    });
  }

  private startPrompt(managed: ManagedSession, text: string): void {
    this.updateManagedStatus(managed, 'running');
    managed.activePrompt = managed.runtime.session
      .prompt(text)
      .catch((error) => {
        const msg = error instanceof Error ? error.message : String(error);
        this.updateManagedStatus(managed, 'failed', msg);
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

  private async disposeManaged(sessionId: string): Promise<void> {
    const managed = this.managed.get(sessionId);
    if (!managed) return;
    this.approvalGate.cancelForSession(sessionId);
    managed.unsubscribe();
    this.managed.delete(sessionId);
    await managed.runtime.dispose();
  }

  private getRecordOrThrow(sessionId: string): SessionRecord {
    const record = this.sessionStore.getById(sessionId);
    if (!record)
      throw new ServiceError(404, 'session_not_found', '未找到指定会话');
    return record;
  }

  private assertNotBusy(sessionId: string): void {
    const managed = this.managed.get(sessionId);
    if (managed && this.isBusyStatus(managed.status)) {
      throw new ServiceError(409, 'session_busy', '任务执行中，无法执行该操作');
    }
  }

  private buildSummarySync(
    record: SessionRecord,
    workspaceMissing = false,
  ): SessionSummaryDto {
    return toSessionSummarySync(
      record,
      this.managed.get(record.id),
      this.approvalGate,
      workspaceMissing,
    );
  }
}
