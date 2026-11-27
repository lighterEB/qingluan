import { SessionManager } from '@earendil-works/pi-coding-agent';

import type { SessionRecord, SessionStore } from '../database/session-store.js';
import type { ApprovalGate } from './approval-gate.js';
import { mapBranchEntriesToTimeline } from './history-mapper.js';
import {
  buildManagedSessionContext,
  buildReadonlySessionContext,
} from './session-runtime-factory.js';
import {
  isDirectory,
  toSessionSummarySync,
  type ManagedSession,
  type SessionContextDto,
  type SessionDetailDto,
  type SessionSummaryDto,
} from './session-types.js';

export interface SessionQueryDeps {
  readonly sessionStore: SessionStore;
  readonly managed: ReadonlyMap<string, ManagedSession>;
  readonly approvalGate: ApprovalGate;
  readonly getRecordOrThrow: (sessionId: string) => SessionRecord;
  readonly ensureManagedSession: (
    record: SessionRecord,
  ) => Promise<ManagedSession>;
}

export async function buildSessionSummary(
  deps: SessionQueryDeps,
  record: SessionRecord,
): Promise<SessionSummaryDto> {
  const missing =
    record.workspaceId !== null ? !(await isDirectory(record.cwd)) : false;
  return toSessionSummarySync(
    record,
    deps.managed.get(record.id),
    deps.approvalGate,
    missing,
  );
}

export async function querySessionList(
  deps: SessionQueryDeps,
): Promise<SessionSummaryDto[]> {
  const records = deps.sessionStore.list({ includeArchived: true });
  return Promise.all(
    records.map((record) => buildSessionSummary(deps, record)),
  );
}

export async function querySessionDetail(
  deps: SessionQueryDeps,
  sessionId: string,
): Promise<SessionDetailDto> {
  const record = deps.getRecordOrThrow(sessionId);
  const summary = await buildSessionSummary(deps, record);
  const managed = deps.managed.get(sessionId);
  if (managed) {
    return {
      session: summary,
      messages: mapBranchEntriesToTimeline(
        managed.runtime.session.sessionManager.getBranch(),
      ),
      pendingApprovals: deps.approvalGate.listForSession(sessionId),
    };
  }
  const reader = SessionManager.open(record.sessionFile);
  return {
    session: summary,
    messages: mapBranchEntriesToTimeline(reader.getBranch()),
    pendingApprovals: [],
  };
}

export async function querySessionContext(
  deps: SessionQueryDeps,
  sessionId: string,
): Promise<SessionContextDto> {
  const record = deps.getRecordOrThrow(sessionId);
  const existing = deps.managed.get(record.id);
  if (existing) return buildManagedSessionContext(existing);
  if (record.workspaceId !== null && !(await isDirectory(record.cwd))) {
    return buildReadonlySessionContext(record);
  }
  try {
    const managed = await deps.ensureManagedSession(record);
    return buildManagedSessionContext(managed);
  } catch {
    return buildReadonlySessionContext(record);
  }
}
