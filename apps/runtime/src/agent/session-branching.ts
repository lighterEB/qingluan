import { rm } from 'node:fs/promises';

import { SessionManager } from '@earendil-works/pi-coding-agent';

import type { SessionRecord, SessionStore } from '../database/session-store.js';
import type { WorkspaceStore } from '../database/workspace-store.js';
import { ServiceError } from '../settings/provider-service.js';
import type { WsHub } from '../transport/ws-hub.js';
import { ABORTED_MESSAGE_METADATA_TYPE } from './history-mapper.js';
import {
  assertSessionHistoryConsistent,
  openConsistentSessionManager,
} from './session-history.js';
import type { SessionRuntimeRegistry } from './session-runtime-registry.js';
import { resolveWorkspaceCwd } from './session-types.js';

export interface SessionBranchingDeps {
  readonly sessionsDir: string;
  readonly freeChatDir: string;
  readonly workspaceStore: WorkspaceStore;
  readonly sessionStore: SessionStore;
  readonly runtimeRegistry: SessionRuntimeRegistry;
  readonly wsHub: WsHub;
  reserve(sessionId: string): () => void;
  getRecordOrThrow(sessionId: string): SessionRecord;
  assertNotBusy(sessionId: string): void;
}

const NON_FORKABLE_STOP_REASONS = new Set(['aborted', 'error', 'toolUse']);

function collectAbortedEntryIds(
  branch: ReturnType<SessionManager['getBranch']>,
): Set<string> {
  const aborted = new Set<string>();
  for (const entry of branch) {
    if (
      entry.type !== 'custom' ||
      entry.customType !== ABORTED_MESSAGE_METADATA_TYPE
    ) {
      continue;
    }
    const data = entry.data as Record<string, unknown> | undefined;
    if (data && typeof data.targetEntryId === 'string') {
      aborted.add(data.targetEntryId);
    }
  }
  return aborted;
}

function isCompletedAssistantEntry(
  entry: ReturnType<SessionManager['getEntry']>,
  abortedEntryIds: ReadonlySet<string>,
): boolean {
  if (!entry || entry.type !== 'message') return false;
  if (abortedEntryIds.has(entry.id)) return false;
  const msg = entry.message as unknown as Record<string, unknown>;
  if (msg.role !== 'assistant') return false;
  const stopReason = typeof msg.stopReason === 'string' ? msg.stopReason : '';
  return !NON_FORKABLE_STOP_REASONS.has(stopReason);
}

function findForkableAssistantEntryId(
  branch: ReturnType<SessionManager['getBranch']>,
  abortedEntryIds: ReadonlySet<string>,
): string | undefined {
  const match = [...branch]
    .reverse()
    .find((entry) => isCompletedAssistantEntry(entry, abortedEntryIds));
  return match?.id;
}

async function createForkedSessionRecord(options: {
  source: SessionRecord;
  sessionsDir: string;
  sessionStore: SessionStore;
  wsHub: WsHub;
  entryId?: string;
}): Promise<string> {
  const reader = await openConsistentSessionManager(
    options.source,
    options.sessionsDir,
  );
  const branch = reader.getBranch();
  const abortedEntryIds = collectAbortedEntryIds(branch);
  const targetId =
    options.entryId ?? findForkableAssistantEntryId(branch, abortedEntryIds);
  if (!targetId) {
    throw new ServiceError(
      400,
      'nothing_to_fork',
      '当前会话尚无可分叉的已完成助手回复',
    );
  }
  const targetEntry = reader.getEntry(targetId);
  if (!targetEntry) {
    throw new ServiceError(404, 'entry_not_found', '指定的历史节点不存在');
  }
  if (!isCompletedAssistantEntry(targetEntry, abortedEntryIds)) {
    throw new ServiceError(
      400,
      'invalid_fork_entry',
      '仅支持从已完成的助手回复创建分叉会话',
    );
  }
  const branchedPath = reader.createBranchedSession(targetId);
  if (!branchedPath) {
    throw new ServiceError(500, 'fork_failed', '创建分叉会话失败');
  }
  const newId = reader.getSessionId();
  const now = new Date().toISOString();
  try {
    options.sessionStore.create({
      id: newId,
      title: `${options.source.title}（分支）`,
      workspaceId: options.source.workspaceId,
      cwd: options.source.cwd,
      sessionFile: branchedPath,
      archived: false,
      modelProvider: options.source.modelProvider,
      modelId: options.source.modelId,
      thinkingLevel: options.source.thinkingLevel,
      modelOverrideProvider: options.source.modelOverrideProvider,
      modelOverrideId: options.source.modelOverrideId,
      thinkingOverride: options.source.thinkingOverride,
      approvalPolicy:
        options.source.approvalPolicy === 'full_access'
          ? 'always'
          : options.source.approvalPolicy,
      assistantId: options.source.assistantId,
      parentSessionId: options.source.id,
      createdAt: now,
      updatedAt: now,
    });
  } catch (error) {
    await rm(branchedPath, { force: true });
    throw error;
  }
  options.wsHub.broadcast({ type: 'session.updated', sessionId: newId });
  return newId;
}

export async function forkManagedSession(
  deps: SessionBranchingDeps,
  sessionId: string,
  entryId?: string,
): Promise<string> {
  const source = deps.getRecordOrThrow(sessionId);
  deps.assertNotBusy(sessionId);
  const release = deps.reserve(sessionId);
  try {
    return await createForkedSessionRecord({
      source,
      sessionsDir: deps.sessionsDir,
      sessionStore: deps.sessionStore,
      wsHub: deps.wsHub,
      entryId: entryId
        ? deps.runtimeRegistry.persistedEntryIdForMessage(sessionId, entryId)
        : undefined,
    });
  } finally {
    release();
  }
}

export async function continueManagedInWorkspace(
  deps: SessionBranchingDeps,
  sessionId: string,
  targetWorkspaceId: string,
  archiveSource: boolean,
): Promise<string> {
  deps.getRecordOrThrow(sessionId);
  deps.assertNotBusy(sessionId);
  const release = deps.reserve(sessionId);
  try {
    const { cwd, workspaceId } = await resolveWorkspaceCwd(
      deps.freeChatDir,
      deps.workspaceStore,
      targetWorkspaceId,
    );
    if (!workspaceId) {
      throw new ServiceError(400, 'invalid_workspace', '请选择目标工作区');
    }
    if (!deps.workspaceStore.getById(workspaceId)) {
      throw new ServiceError(404, 'workspace_not_found', '指定工作区不存在');
    }
    const latestSource = deps.getRecordOrThrow(sessionId);
    return await createContinuedWorkspaceSession({
      source: latestSource,
      targetWorkspaceId: workspaceId,
      targetCwd: cwd,
      sessionsDir: deps.sessionsDir,
      archiveSource,
      sessionStore: deps.sessionStore,
      wsHub: deps.wsHub,
    });
  } finally {
    release();
  }
}

async function createContinuedWorkspaceSession(options: {
  source: SessionRecord;
  targetWorkspaceId: string;
  targetCwd: string;
  sessionsDir: string;
  archiveSource: boolean;
  sessionStore: SessionStore;
  wsHub: WsHub;
}): Promise<string> {
  await assertSessionHistoryConsistent(options.source);
  const forked = SessionManager.forkFrom(
    options.source.sessionFile,
    options.targetCwd,
    options.sessionsDir,
  );
  const forkedFile = forked.getSessionFile();
  if (!forkedFile) {
    throw new ServiceError(500, 'continue_failed', '无法创建延续会话文件');
  }
  const now = new Date().toISOString();
  const newId = forked.getSessionId();
  try {
    options.sessionStore.transaction(() => {
      options.sessionStore.create({
        id: newId,
        title: options.source.title,
        workspaceId: options.targetWorkspaceId,
        cwd: options.targetCwd,
        sessionFile: forkedFile,
        archived: false,
        modelProvider: options.source.modelProvider,
        modelId: options.source.modelId,
        thinkingLevel: options.source.thinkingLevel,
        modelOverrideProvider: options.source.modelOverrideProvider,
        modelOverrideId: options.source.modelOverrideId,
        thinkingOverride: options.source.thinkingOverride,
        approvalPolicy:
          options.source.approvalPolicy === 'full_access'
            ? 'always'
            : options.source.approvalPolicy,
        assistantId: options.source.assistantId,
        parentSessionId: options.source.id,
        createdAt: now,
        updatedAt: now,
      });
      if (options.archiveSource) {
        options.sessionStore.updateArchived(options.source.id, true, now);
      }
    });
  } catch (error) {
    await rm(forkedFile, { force: true });
    throw error;
  }
  if (options.archiveSource) {
    options.wsHub.broadcast({
      type: 'session.updated',
      sessionId: options.source.id,
    });
  }
  options.wsHub.broadcast({ type: 'session.updated', sessionId: newId });
  return newId;
}
