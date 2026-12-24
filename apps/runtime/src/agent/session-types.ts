import { resolve } from 'node:path';
import type { AgentSessionRuntime } from '@earendil-works/pi-coding-agent';

import type { SessionRecord } from '../database/session-store.js';
import type { ApprovalPolicy } from '../database/settings-store.js';
import type { WorkspaceStore } from '../database/workspace-store.js';
import { isDirectory } from '../fs-utils.js';
import type { GitBaseline } from '../git/git-service.js';
import { ServiceError } from '../settings/provider-service.js';
import type {
  PendingApprovalPayload,
  SessionRunStatus,
  SessionQueueSnapshot,
  TimelineMessage,
} from '../transport/events.js';
import type { ApprovalGate } from './approval-gate.js';
import type { AssistantDefaults } from './assistant-config.js';
import type { MessageAttachmentMetadata } from './message-attachment-history.js';

const MAX_SESSION_TITLE_LENGTH = 36;

export interface ManagedSession {
  readonly sessionId: string;
  readonly runtime: AgentSessionRuntime;
  readonly assistant: AssistantDefaults;
  unsubscribe: () => void;
  status: SessionRunStatus;
  approvalPolicy: ApprovalPolicy;
  errorMessage?: string;
  turnBaseline: GitBaseline | null;
  activePrompt?: Promise<void>;
  isPreparingPrompt?: boolean;
  queueing?: boolean;
  pendingMessageMetadata?: MessageAttachmentMetadata;
}

export interface SessionSummaryDto extends SessionRecord {
  readonly status: SessionRunStatus;
  readonly errorMessage: string | null;
  readonly workspaceMissing: boolean;
  readonly pendingApprovalsCount: number;
}

export interface SessionDetailDto {
  readonly session: SessionSummaryDto;
  readonly messages: TimelineMessage[];
  readonly pendingApprovals: PendingApprovalPayload[];
  readonly queue: SessionQueueSnapshot;
}

export type ContextFileKind = 'context' | 'system_replace' | 'system_append';
export type ContextFileScope = 'user' | 'workspace';

export interface SessionContextFileDto {
  readonly path: string;
  readonly name: string;
  readonly kind: ContextFileKind;
  readonly scope: ContextFileScope;
  readonly size: number;
}

export interface ContextFilePreviewDto {
  readonly path: string;
  readonly name: string;
  readonly kind: ContextFileKind;
  readonly scope: ContextFileScope;
  readonly content: string;
  readonly size: number;
  readonly truncated: boolean;
}

export interface CompactionResultDto {
  readonly summary: string;
  readonly firstKeptEntryId: string;
  readonly tokensBefore: number;
}

export type ContextBreakdownCategoryId =
  | 'terminal'
  | 'thinking'
  | 'messages'
  | 'files'
  | 'tools'
  | 'system'
  | 'skills'
  | 'mcp'
  | 'code'
  | 'otherTools'
  | 'notices'
  | 'unclassified';

export interface SessionContextBreakdownItemDto {
  readonly id: ContextBreakdownCategoryId;
  readonly group: 'session' | 'config';
  readonly count: number;
  readonly details: readonly {
    label: string;
    tokens: number;
    source: number;
    messageId?: string;
    toolCallId?: string;
  }[];
  readonly tokens: number;
}

export interface SessionContextTimelinePointDto {
  readonly index: number;
  readonly cache: number;
  readonly reset: boolean;
  readonly tokens: number | null;
  readonly cumulative: number;
  readonly category: ContextBreakdownCategoryId;
  readonly categories: readonly ContextBreakdownCategoryId[];
  readonly input: number;
}

export interface SessionContextBreakdownDto {
  readonly total: number;
  readonly estimated: number;
  readonly accuracy: 'estimate' | 'adjusted' | 'mismatch';
  readonly compactAt: number | null;
  readonly items: readonly SessionContextBreakdownItemDto[];
  readonly timeline: readonly SessionContextTimelinePointDto[];
}

export interface SessionContextDto {
  readonly sessionId: string;
  readonly contextUsage: {
    readonly tokens: number | null;
    readonly contextWindow: number;
    readonly percent: number | null;
  } | null;
  readonly contextBreakdown: SessionContextBreakdownDto | null;
  readonly stats: {
    readonly userMessages: number;
    readonly assistantMessages: number;
    readonly totalMessages: number;
    readonly inputTokens: number;
    readonly outputTokens: number;
    readonly cacheReadTokens: number;
    readonly cacheWriteTokens: number;
    readonly totalTokens: number;
    readonly cost: number | null;
  };
  readonly availableTools: Array<{
    readonly name: string;
    readonly description: string;
  }>;
  readonly contextFiles: SessionContextFileDto[];
}

export function summarizeTitle(promptText: string): string {
  const firstLine = promptText.trim().split('\n')[0]?.trim() ?? '';
  if (!firstLine) return '新对话';
  return firstLine.length > MAX_SESSION_TITLE_LENGTH
    ? `${firstLine.slice(0, MAX_SESSION_TITLE_LENGTH)}…`
    : firstLine;
}

export async function resolveWorkspaceCwd(
  freeChatDir: string,
  workspaceStore: WorkspaceStore,
  workspaceId?: string | null,
): Promise<{ cwd: string; workspaceId: string | null }> {
  if (!workspaceId) return { cwd: freeChatDir, workspaceId: null };
  const ws = workspaceStore.getById(workspaceId);
  if (!ws)
    throw new ServiceError(404, 'workspace_not_found', '指定工作区不存在');
  if (!(await isDirectory(ws.path))) {
    throw new ServiceError(400, 'workspace_missing', '工作区目录已不存在');
  }
  return { cwd: ws.path, workspaceId: ws.id };
}

/** Old releases could detach a project session without changing its native cwd. */
export function isDetachedWorkspace(
  record: SessionRecord,
  freeChatDir: string,
): boolean {
  return (
    record.workspaceId === null && resolve(record.cwd) !== resolve(freeChatDir)
  );
}

export async function isSessionWorkspaceMissing(
  record: SessionRecord,
  freeChatDir: string,
): Promise<boolean> {
  return (
    isDetachedWorkspace(record, freeChatDir) ||
    (record.workspaceId !== null && !(await isDirectory(record.cwd)))
  );
}

export function toSessionSummarySync(
  record: SessionRecord,
  managed: ManagedSession | undefined,
  approvalGate: ApprovalGate,
  workspaceMissing = false,
): SessionSummaryDto {
  return {
    ...record,
    status: managed?.status ?? 'idle',
    errorMessage: managed?.errorMessage ?? null,
    workspaceMissing,
    pendingApprovalsCount: approvalGate.listForSession(record.id).length,
  };
}
