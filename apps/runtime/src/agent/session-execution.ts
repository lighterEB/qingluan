import type { SessionRecord } from '../database/session-store.js';
import type { SettingsStore } from '../database/settings-store.js';
import { ServiceError } from '../settings/provider-service.js';
import type {
  PendingApprovalPayload,
  SessionRunStatus,
} from '../transport/events.js';
import type { WsHub } from '../transport/ws-hub.js';
import type { ApprovalGate } from './approval-gate.js';
import { TURN_ASSISTANT_METADATA_TYPE } from './history-mapper.js';
import type { PreparedMessage } from './message-attachments.js';
import type { SessionPromptReservations } from './session-dispatch.js';
import type { ManagedSession } from './session-types.js';

export interface SessionExecutionDeps {
  readonly managed: ReadonlyMap<string, ManagedSession>;
  readonly promptReservations: SessionPromptReservations;
  readonly approvalGate: ApprovalGate;
  readonly settingsStore: SettingsStore;
  readonly wsHub: WsHub;
  readonly getRecordOrThrow: (sessionId: string) => SessionRecord;
  readonly hasActiveSubagents: (sessionId: string) => boolean;
  readonly listActiveSubagentSessions: () => readonly string[];
}

export function isSessionRunBusy(status: SessionRunStatus): boolean {
  return (
    status === 'running' ||
    status === 'waiting_approval' ||
    status === 'stopping'
  );
}

export function updateManagedStatus(
  wsHub: WsHub,
  managed: ManagedSession,
  status: SessionRunStatus,
  errorMessage?: string,
): void {
  managed.status = status;
  managed.errorMessage = errorMessage;
  wsHub.broadcast({
    type: 'session.status',
    sessionId: managed.sessionId,
    status,
    ...(errorMessage ? { errorMessage } : {}),
  });
}

type BusyDeps = Pick<
  SessionExecutionDeps,
  'managed' | 'promptReservations' | 'hasActiveSubagents'
>;

export function createManagedStatusSetter(wsHub: WsHub) {
  return (
    managed: ManagedSession,
    status: SessionRunStatus,
    errorMessage?: string,
  ): void => updateManagedStatus(wsHub, managed, status, errorMessage);
}

export function isManagedSessionBusy(
  deps: BusyDeps,
  sessionId: string,
): boolean {
  if (deps.hasActiveSubagents(sessionId)) return true;
  if (deps.promptReservations.has(sessionId)) return true;
  const managed = deps.managed.get(sessionId);
  return Boolean(
    managed &&
    (managed.isPreparingPrompt ||
      managed.queueing ||
      isSessionRunBusy(managed.status)),
  );
}

export function countActiveSessions(
  deps: BusyDeps & Pick<SessionExecutionDeps, 'listActiveSubagentSessions'>,
): number {
  const sessionIds = new Set([
    ...deps.managed.keys(),
    ...deps.promptReservations.list(),
    ...deps.listActiveSubagentSessions(),
  ]);
  let count = 0;
  for (const sessionId of sessionIds) {
    if (isManagedSessionBusy(deps, sessionId)) count += 1;
  }
  return count;
}

export function listActiveStatusSummaries(
  managed: ReadonlyMap<string, ManagedSession>,
): import('../transport/events.js').SessionStatusSummary[] {
  return [...managed.values()].map((item) => ({
    sessionId: item.sessionId,
    status: item.status,
    ...(item.errorMessage ? { errorMessage: item.errorMessage } : {}),
  }));
}

export function isWorkspaceSessionBusy(
  deps: BusyDeps,
  sessionStore: Pick<
    import('../database/session-store.js').SessionStore,
    'listByWorkspace'
  >,
  workspaceId: string,
): boolean {
  return sessionStore
    .listByWorkspace(workspaceId)
    .some((record) => isManagedSessionBusy(deps, record.id));
}

export function isProviderSessionBusy(
  deps: BusyDeps,
  providerId: string,
): boolean {
  for (const item of deps.managed.values()) {
    if (
      isManagedSessionBusy(deps, item.sessionId) &&
      item.runtime.session.model?.provider === providerId
    ) {
      return true;
    }
  }
  return false;
}

export function assertManagedSessionNotBusy(
  deps: BusyDeps,
  sessionId: string,
): void {
  if (isManagedSessionBusy(deps, sessionId)) {
    throw new ServiceError(409, 'session_busy', '任务执行中，无法执行该操作');
  }
}

export function reserveManagedSessionPrompt(
  deps: BusyDeps,
  sessionId: string,
): () => void {
  const managed = deps.managed.get(sessionId);
  if (
    deps.hasActiveSubagents(sessionId) ||
    (managed && (managed.queueing || isSessionRunBusy(managed.status)))
  ) {
    throw new ServiceError(409, 'session_busy', '当前会话正在执行任务');
  }
  if (managed?.runtime.session.pendingMessageCount) {
    throw new ServiceError(409, 'queue_pending', '请先取回未发送的队列消息');
  }
  return deps.promptReservations.reserve(sessionId);
}

export function startManagedPrompt(
  deps: Pick<
    SessionExecutionDeps,
    'settingsStore' | 'wsHub' | 'getRecordOrThrow'
  >,
  managed: ManagedSession,
  message: PreparedMessage,
): void {
  // 每轮接受消息时固定权限；全局设置只影响后续轮次。
  managed.approvalPolicy =
    deps.getRecordOrThrow(managed.sessionId).approvalPolicy ??
    deps.settingsStore.getSnapshot().approvalPolicy;
  managed.runtime.session.sessionManager.appendCustomEntry(
    TURN_ASSISTANT_METADATA_TYPE,
    {
      assistantId: managed.assistant.assistantId,
      assistantName: managed.assistant.name,
    },
  );
  managed.pendingMessageMetadata = message.metadata ?? undefined;
  updateManagedStatus(deps.wsHub, managed, 'running');
  managed.activePrompt = managed.runtime.session
    .prompt(message.promptText, {
      ...(message.images.length > 0 ? { images: message.images } : {}),
    })
    .catch((error) => {
      if (managed.status === 'stopping' || managed.status === 'stopped') {
        return;
      }
      const msg = error instanceof Error ? error.message : String(error);
      updateManagedStatus(deps.wsHub, managed, 'failed', msg);
    })
    .finally(() => {
      managed.pendingMessageMetadata = undefined;
    });
}

export async function stopManagedSession(
  deps: Pick<SessionExecutionDeps, 'managed' | 'wsHub' | 'getRecordOrThrow'>,
  sessionId: string,
  recoverQueuedMessages: (managed: ManagedSession) => void,
): Promise<void> {
  deps.getRecordOrThrow(sessionId);
  const managed = deps.managed.get(sessionId);
  if (!managed || !isSessionRunBusy(managed.status)) return;
  updateManagedStatus(deps.wsHub, managed, 'stopping');
  recoverQueuedMessages(managed);
  await managed.runtime.session.abort();
  await managed.activePrompt?.catch(() => undefined);
}

export function resolveManagedApproval(
  deps: Pick<SessionExecutionDeps, 'approvalGate' | 'getRecordOrThrow'>,
  sessionId: string,
  approvalId: string,
  decision: 'allow' | 'deny',
  reason?: string,
  onAllowWhitelist?: (payload: PendingApprovalPayload) => void,
): void {
  deps.getRecordOrThrow(sessionId);
  const pending = deps.approvalGate.getPending(sessionId, approvalId);
  if (!pending) {
    throw new ServiceError(404, 'approval_not_found', '未找到待处理的审批项');
  }
  if (decision === 'allow' && onAllowWhitelist) {
    onAllowWhitelist(pending);
  }
  if (!deps.approvalGate.resolve(sessionId, approvalId, decision, reason)) {
    throw new ServiceError(404, 'approval_not_found', '未找到待处理的审批项');
  }
}
