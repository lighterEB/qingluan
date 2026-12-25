import type { SessionRecord, SessionStore } from '../database/session-store.js';
import { ServiceError } from '../settings/provider-service.js';
import type { SessionQueueSnapshot } from '../transport/events.js';
import type { ApprovalGate } from './approval-gate.js';
import { mapBranchEntriesToTimeline } from './history-mapper.js';
import { openConsistentSessionManager } from './session-history.js';
import {
  buildManagedSessionContext,
  buildReadonlySessionContext,
  readLoadedContextFile,
} from './session-context.js';
import {
  isSessionWorkspaceMissing,
  toSessionSummarySync,
  type ContextFilePreviewDto,
  type ManagedSession,
  type SessionContextDto,
  type SessionDetailDto,
  type SessionSummaryDto,
} from './session-types.js';

export interface SessionQueryDeps {
  readonly agentDir: string;
  readonly freeChatDir: string;
  readonly sessionStore: SessionStore;
  readonly managed: ReadonlyMap<string, ManagedSession>;
  readonly approvalGate: ApprovalGate;
  readonly getRecordOrThrow: (sessionId: string) => SessionRecord;
  readonly ensureManagedSession: (
    record: SessionRecord,
  ) => Promise<ManagedSession>;
  readonly queueSnapshot: (sessionId: string) => SessionQueueSnapshot;
  readonly messageIdForEntry: (
    sessionId: string,
    entryId: string,
  ) => string | undefined;
}

export class SessionQueryService {
  constructor(private readonly deps: SessionQueryDeps) {}

  listSessions(): Promise<SessionSummaryDto[]> {
    return querySessionList(this.deps);
  }

  getSessionDetail(sessionId: string): Promise<SessionDetailDto> {
    return querySessionDetail(this.deps, sessionId);
  }

  getSessionContext(sessionId: string): Promise<SessionContextDto> {
    return querySessionContext(this.deps, sessionId);
  }

  getContextFile(
    sessionId: string,
    filePath: string,
  ): Promise<ContextFilePreviewDto> {
    return queryContextFile(this.deps, sessionId, filePath);
  }
}

async function buildSessionSummary(
  deps: SessionQueryDeps,
  record: SessionRecord,
): Promise<SessionSummaryDto> {
  const missing = await isSessionWorkspaceMissing(record, deps.freeChatDir);
  return toSessionSummarySync(
    record,
    deps.managed.get(record.id),
    deps.approvalGate,
    missing,
  );
}

async function querySessionList(
  deps: SessionQueryDeps,
): Promise<SessionSummaryDto[]> {
  const records = deps.sessionStore.list({ includeArchived: true });
  return Promise.all(
    records.map((record) => buildSessionSummary(deps, record)),
  );
}

async function querySessionDetail(
  deps: SessionQueryDeps,
  sessionId: string,
): Promise<SessionDetailDto> {
  const record = deps.getRecordOrThrow(sessionId);
  const summary = await buildSessionSummary(deps, record);
  const managed = deps.managed.get(sessionId);
  const pendingApprovals = deps.approvalGate.listForSession(sessionId);
  const pendingToolCallIds = new Set(
    pendingApprovals.map((item) => item.toolCallId),
  );
  if (managed) {
    return {
      session: summary,
      messages: mapBranchEntriesToTimeline(
        managed.runtime.session.sessionManager.getBranch(),
        (entryId) => deps.messageIdForEntry(sessionId, entryId),
        pendingToolCallIds,
      ),
      pendingApprovals,
      queue: deps.queueSnapshot(sessionId),
    };
  }
  const reader = await openConsistentSessionManager(record);
  return {
    session: summary,
    messages: mapBranchEntriesToTimeline(
      reader.getBranch(),
      (entryId) => deps.messageIdForEntry(sessionId, entryId),
      pendingToolCallIds,
    ),
    pendingApprovals,
    queue: deps.queueSnapshot(sessionId),
  };
}

async function querySessionContext(
  deps: SessionQueryDeps,
  sessionId: string,
): Promise<SessionContextDto> {
  const record = deps.getRecordOrThrow(sessionId);
  if (await isSessionWorkspaceMissing(record, deps.freeChatDir)) {
    return buildReadonlySessionContext(record);
  }
  try {
    const managed = await deps.ensureManagedSession(record);
    return buildManagedSessionContext(
      managed,
      deps.agentDir,
      (id) => deps.messageIdForEntry(sessionId, id) ?? id,
    );
  } catch {
    return buildReadonlySessionContext(record);
  }
}

async function queryContextFile(
  deps: SessionQueryDeps,
  sessionId: string,
  filePath: string,
): Promise<ContextFilePreviewDto> {
  const record = deps.getRecordOrThrow(sessionId);
  if (await isSessionWorkspaceMissing(record, deps.freeChatDir)) {
    throw new ServiceError(
      409,
      'workspace_missing',
      '原工作区目录已不存在，无法读取上下文文件',
    );
  }
  const managed = await deps.ensureManagedSession(record);
  return readLoadedContextFile(managed, deps.agentDir, filePath);
}
