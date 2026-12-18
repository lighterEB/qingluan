import { randomUUID } from 'node:crypto';
import { rename, rm } from 'node:fs/promises';
import { basename, dirname, join } from 'node:path';

import type { AssistantStore } from '../database/assistant-store.js';
import type { PipelineStore } from '../database/pipeline-store.js';
import { resolveAssistantDefaults } from './assistant-config.js';
import type { SessionRecord, SessionStore } from '../database/session-store.js';
import type { ApprovalPolicy } from '../database/settings-store.js';
import { parseApprovalPolicy } from '../settings/approval-policy.js';
import { ServiceError } from '../settings/provider-service.js';
import type { WsHub } from '../transport/ws-hub.js';
import type { ApprovalGate } from './approval-gate.js';
import type { SessionRuntimeRegistry } from './session-runtime-registry.js';
import {
  toSessionSummarySync,
  type ManagedSession,
  type SessionSummaryDto,
} from './session-types.js';

export interface SessionAdministrationDeps {
  readonly sessionStore: SessionStore;
  readonly assistantStore: AssistantStore;
  readonly runtimeRegistry: SessionRuntimeRegistry;
  readonly wsHub: WsHub;
  readonly approvalGate: ApprovalGate;
  readonly pipelineStore: PipelineStore;
  readonly managed: ReadonlyMap<string, ManagedSession>;
  reserve(sessionId: string): () => void;
  getRecordOrThrow(sessionId: string): SessionRecord;
  assertNotBusy(sessionId: string): void;
  assertRoleNotBusy(roleId: string): void;
}

export function renameManagedSession(
  deps: SessionAdministrationDeps,
  sessionId: string,
  title: string,
): SessionSummaryDto {
  const trimmed = title.trim();
  if (!trimmed) {
    throw new ServiceError(400, 'invalid_title', '会话名称不能为空');
  }
  const record = deps.getRecordOrThrow(sessionId);
  deps.assertNotBusy(sessionId);
  deps.sessionStore.updateTitle(record.id, trimmed, new Date().toISOString());
  deps.managed.get(sessionId)?.runtime.session.setSessionName(trimmed);
  deps.wsHub.broadcast({ type: 'session.updated', sessionId });
  return toSessionSummarySync(
    deps.getRecordOrThrow(sessionId),
    deps.managed.get(sessionId),
    deps.approvalGate,
  );
}

export function archiveManagedSession(
  deps: SessionAdministrationDeps,
  sessionId: string,
  archived: boolean,
): SessionSummaryDto {
  const record = deps.getRecordOrThrow(sessionId);
  deps.assertNotBusy(sessionId);
  deps.sessionStore.updateArchived(
    record.id,
    archived,
    new Date().toISOString(),
  );
  deps.wsHub.broadcast({ type: 'session.updated', sessionId });
  return toSessionSummarySync(
    deps.getRecordOrThrow(sessionId),
    deps.managed.get(sessionId),
    deps.approvalGate,
  );
}

export async function updateManagedApprovalPolicy(
  deps: SessionAdministrationDeps,
  sessionId: string,
  approvalPolicy: ApprovalPolicy,
): Promise<SessionSummaryDto> {
  const policy = parseApprovalPolicy(approvalPolicy);
  deps.getRecordOrThrow(sessionId);
  deps.assertNotBusy(sessionId);
  const release = deps.reserve(sessionId);
  try {
    deps.sessionStore.updateApprovalPolicy(
      sessionId,
      policy,
      new Date().toISOString(),
    );
    deps.wsHub.broadcast({ type: 'session.updated', sessionId });
    deps.wsHub.broadcast({ type: 'context.updated', sessionId });
    return toSessionSummarySync(
      deps.getRecordOrThrow(sessionId),
      deps.managed.get(sessionId),
      deps.approvalGate,
    );
  } finally {
    release();
  }
}

export interface SessionPatchInput {
  readonly title?: string;
  readonly archived?: boolean;
  readonly approvalPolicy?: ApprovalPolicy;
  readonly assistantId?: string | null;
}

function assertPrimaryAssistantEligible(
  deps: SessionAdministrationDeps,
  assistantId: string,
): void {
  const assistantRecord = deps.assistantStore.getById(assistantId);
  if (assistantRecord && !assistantRecord.canBePrimary) {
    throw new ServiceError(
      400,
      'assistant_not_primary',
      '该角色仅支持作为子代理协作，不可设为主助手',
    );
  }
}

export function patchManagedSession(
  deps: SessionAdministrationDeps,
  sessionId: string,
  patch: SessionPatchInput,
): SessionSummaryDto {
  const record = deps.getRecordOrThrow(sessionId);
  const hasAny =
    patch.title !== undefined ||
    patch.archived !== undefined ||
    patch.approvalPolicy !== undefined ||
    patch.assistantId !== undefined;
  if (!hasAny) {
    return toSessionSummarySync(
      record,
      deps.managed.get(sessionId),
      deps.approvalGate,
    );
  }
  const trimmedTitle =
    patch.title !== undefined ? patch.title.trim() : undefined;
  if (trimmedTitle !== undefined && !trimmedTitle) {
    throw new ServiceError(400, 'invalid_title', '会话名称不能为空');
  }
  const nextPolicy =
    patch.approvalPolicy !== undefined
      ? parseApprovalPolicy(patch.approvalPolicy)
      : undefined;
  const effectiveArchived = patch.archived ?? record.archived;
  let resolvedAssistantId: string | undefined;
  if (patch.assistantId !== undefined) {
    if (effectiveArchived) {
      throw new ServiceError(
        409,
        'session_archived',
        '已归档会话仅支持只读查看',
      );
    }
    const assistant = resolveAssistantDefaults(
      patch.assistantId,
      deps.assistantStore,
    );
    assertPrimaryAssistantEligible(deps, assistant.assistantId);
    resolvedAssistantId = assistant.assistantId;
  }

  deps.assertNotBusy(sessionId);
  const release = deps.reserve(sessionId);
  try {
    const now = new Date().toISOString();
    let contextChanged = false;
    deps.sessionStore.transaction(() => {
      if (trimmedTitle !== undefined) {
        deps.sessionStore.updateTitle(record.id, trimmedTitle, now);
      }
      if (patch.archived !== undefined) {
        deps.sessionStore.updateArchived(record.id, patch.archived, now);
      }
      if (nextPolicy !== undefined) {
        deps.sessionStore.updateApprovalPolicy(record.id, nextPolicy, now);
        contextChanged = true;
      }
      if (
        resolvedAssistantId !== undefined &&
        record.assistantId !== resolvedAssistantId
      ) {
        deps.sessionStore.updateAssistant(record.id, resolvedAssistantId, now);
        contextChanged = true;
      }
    });
    if (trimmedTitle !== undefined) {
      deps.managed.get(sessionId)?.runtime.session.setSessionName(trimmedTitle);
    }
    deps.wsHub.broadcast({ type: 'session.updated', sessionId });
    if (contextChanged) {
      deps.wsHub.broadcast({ type: 'context.updated', sessionId });
    }
    return toSessionSummarySync(
      deps.getRecordOrThrow(sessionId),
      deps.managed.get(sessionId),
      deps.approvalGate,
    );
  } finally {
    release();
  }
}

export function updateManagedAssistant(
  deps: SessionAdministrationDeps,
  sessionId: string,
  assistantId: string | null,
): SessionSummaryDto {
  const record = deps.getRecordOrThrow(sessionId);
  deps.assertNotBusy(sessionId);
  if (record.archived) {
    throw new ServiceError(409, 'session_archived', '已归档会话仅支持只读查看');
  }
  const assistant = resolveAssistantDefaults(assistantId, deps.assistantStore);
  assertPrimaryAssistantEligible(deps, assistant.assistantId);
  if (record.assistantId !== assistant.assistantId) {
    deps.sessionStore.updateAssistant(
      sessionId,
      assistant.assistantId,
      new Date().toISOString(),
    );
    deps.wsHub.broadcast({ type: 'session.updated', sessionId });
    deps.wsHub.broadcast({ type: 'context.updated', sessionId });
  }
  return toSessionSummarySync(
    deps.getRecordOrThrow(sessionId),
    deps.managed.get(sessionId),
    deps.approvalGate,
  );
}

export function deleteAssistantRecord(
  deps: SessionAdministrationDeps,
  assistantId: string,
): void {
  const affected = deps.sessionStore
    .list()
    .filter((record) => record.assistantId === assistantId);
  for (const record of affected) deps.assertNotBusy(record.id);
  deps.assertRoleNotBusy(assistantId);
  const assistant = deps.assistantStore.getById(assistantId);
  if (
    assistant &&
    !assistant.isBuiltin &&
    deps.pipelineStore.isRoleReferenced(assistantId)
  ) {
    throw new ServiceError(
      409,
      'assistant_referenced_by_pipeline',
      '角色仍被协作流水线引用，无法删除',
    );
  }
  deps.assistantStore.delete(assistantId);
  for (const record of affected) {
    deps.wsHub.broadcast({ type: 'session.updated', sessionId: record.id });
    deps.wsHub.broadcast({ type: 'context.updated', sessionId: record.id });
  }
}

function isMissingFileError(error: unknown): boolean {
  return (
    error instanceof Error &&
    'code' in error &&
    (error as NodeJS.ErrnoException).code === 'ENOENT'
  );
}

async function moveSessionFileForDeletion(
  sessionFile: string,
): Promise<string | null> {
  const tempPath = join(
    dirname(sessionFile),
    `.${basename(sessionFile)}.deleting-${randomUUID()}`,
  );
  try {
    await rename(sessionFile, tempPath);
    return tempPath;
  } catch (error) {
    if (isMissingFileError(error)) return null;
    throw error;
  }
}

export async function deleteManagedSession(
  deps: SessionAdministrationDeps,
  sessionId: string,
  archivedOnly = false,
): Promise<void> {
  const record = deps.getRecordOrThrow(sessionId);
  if (archivedOnly && !record.archived) {
    throw new ServiceError(409, 'session_not_archived', '会话已恢复，不能清理');
  }
  deps.assertNotBusy(sessionId);
  const release = deps.reserve(sessionId);
  try {
    await deps.runtimeRegistry.dispose(sessionId);
    const tempPath = await moveSessionFileForDeletion(record.sessionFile);
    try {
      deps.sessionStore.delete(sessionId);
    } catch (error) {
      if (tempPath) {
        await rename(tempPath, record.sessionFile);
      }
      throw error;
    }
    if (tempPath) {
      await rm(tempPath, { force: true });
    }
    deps.runtimeRegistry.forgetSession(sessionId);
    deps.wsHub.broadcast({ type: 'session.updated', sessionId });
  } finally {
    release();
  }
}
