import { homedir } from 'node:os';
import { basename, resolve, sep } from 'node:path';

import type { SessionManager } from '@earendil-works/pi-coding-agent';
import type { Usage } from '@earendil-works/pi-ai';

import type { SessionRecord, SessionStore } from '../database/session-store.js';
import type { WorkspaceStore } from '../database/workspace-store.js';
import { ServiceError } from '../settings/provider-service.js';
import type { WsHub } from '../transport/ws-hub.js';
import { buildContextBreakdown } from './session-context-breakdown.js';
import { openConsistentSessionManager } from './session-history.js';
import type { WorkspaceTrustService } from '../workspace/trust-service.js';
import type {
  CompactionResultDto,
  ContextFileKind,
  ContextFilePreviewDto,
  ContextFileScope,
  ManagedSession,
  SessionContextDto,
  SessionContextFileDto,
} from './session-types.js';

const MAX_CONTEXT_PREVIEW_BYTES = 256 * 1024;

interface LoadedContextEntry extends SessionContextFileDto {
  readonly content: string;
}

function isUnderDir(filePath: string, dirPath: string): boolean {
  const normalizedFile = resolve(filePath);
  const normalizedDir = resolve(dirPath);
  return (
    normalizedFile === normalizedDir ||
    normalizedFile.startsWith(`${normalizedDir}${sep}`)
  );
}

function resolveContextScope(
  filePath: string,
  agentDir: string,
): ContextFileScope {
  const home = homedir();
  if (
    isUnderDir(filePath, agentDir) ||
    isUnderDir(filePath, resolve(home, '.pi')) ||
    isUnderDir(filePath, resolve(home, '.agents'))
  ) {
    return 'user';
  }
  return 'workspace';
}

function collectLoadedContextEntries(
  managed: ManagedSession,
  agentDir: string,
): LoadedContextEntry[] {
  const loader = managed.runtime.session.resourceLoader;
  const entries: LoadedContextEntry[] = [];
  const seen = new Set<string>();

  const pushEntry = (
    filePath: string,
    kind: ContextFileKind,
    content: string,
  ): void => {
    const key = `${kind}:${resolve(filePath)}`;
    if (seen.has(key)) return;
    seen.add(key);
    entries.push({
      path: filePath,
      name: basename(filePath) || filePath,
      kind,
      scope: resolveContextScope(filePath, agentDir),
      size: Buffer.byteLength(content, 'utf8'),
      content,
    });
  };

  for (const file of loader.getAgentsFiles().agentsFiles) {
    pushEntry(file.path, 'context', file.content);
  }

  const sysSource = loader.getSystemPromptSource();
  const sysContent = loader.getSystemPrompt();
  if (sysSource && typeof sysContent === 'string') {
    pushEntry(sysSource.path, 'system_replace', sysContent);
  }

  const appendSources = loader.getAppendSystemPromptSources();
  const appendTexts = loader.getAppendSystemPrompt();
  for (let i = 0; i < appendSources.length; i++) {
    pushEntry(appendSources[i].path, 'system_append', appendTexts[i] ?? '');
  }

  return entries;
}

// Keep the same cumulative history scope as Pi 1.8.0 getSessionStats().
function historyStats(reader: SessionManager): SessionContextDto['stats'] {
  let userMessages = 0;
  let assistantMessages = 0;
  let totalMessages = 0;
  let inputTokens = 0;
  let outputTokens = 0;
  let cacheReadTokens = 0;
  let cacheWriteTokens = 0;
  let cost = 0;
  let costKnown = true;
  const addUsage = (usage: Usage): void => {
    inputTokens += usage.input;
    outputTokens += usage.output;
    cacheReadTokens += usage.cacheRead;
    cacheWriteTokens += usage.cacheWrite;
    cost += usage.cost.total;
    if (
      usage.cost.total === 0 &&
      usage.cost.totalFromProvider !== true &&
      usage.input + usage.output + usage.cacheRead + usage.cacheWrite > 0
    ) {
      costKnown = false;
    }
  };
  for (const entry of reader.getEntries()) {
    if (
      entry.type === 'usage' ||
      entry.type === 'compaction' ||
      entry.type === 'branch_summary'
    ) {
      if (entry.usage) addUsage(entry.usage);
      continue;
    }
    if (entry.type !== 'message') continue;
    totalMessages++;
    const message = entry.message;
    if (message.role === 'user') userMessages++;
    else if (message.role === 'assistant') {
      assistantMessages++;
      addUsage(message.usage);
    } else if (message.role === 'toolResult' && message.usage) {
      addUsage(message.usage);
    }
  }
  return {
    userMessages,
    assistantMessages,
    totalMessages,
    inputTokens,
    outputTokens,
    cacheReadTokens,
    cacheWriteTokens,
    totalTokens:
      inputTokens + outputTokens + cacheReadTokens + cacheWriteTokens,
    cost: costKnown ? cost : null,
  };
}

export async function buildReadonlySessionContext(
  record: SessionRecord,
): Promise<SessionContextDto> {
  const reader = await openConsistentSessionManager(record);
  return {
    sessionId: record.id,
    contextUsage: null,
    contextBreakdown: null,
    stats: historyStats(reader),
    availableTools: [],
    contextFiles: [],
  };
}

export function buildManagedSessionContext(
  managed: ManagedSession,
  agentDir: string,
  messageIdForEntry: (id: string) => string,
): SessionContextDto {
  const session = managed.runtime.session;
  const usage = session.getContextUsage();
  const compaction = session.settingsManager.getCompactionSettings(
    session.model,
  );
  const stats = historyStats(session.sessionManager);
  const projection = usage?.tokens
    ? session.sessionManager.buildSessionProjection()
    : null;
  const activeNames = new Set(session.getActiveToolNames());
  const availableTools = session
    .getAllTools()
    .filter((t) => activeNames.has(t.name))
    .map((t) => ({ name: t.name, description: t.description }));
  const contextFiles: SessionContextFileDto[] = collectLoadedContextEntries(
    managed,
    agentDir,
  ).map(({ content: _content, ...meta }) => meta);

  return {
    sessionId: managed.sessionId,
    contextUsage: usage
      ? {
          tokens: usage.tokens,
          contextWindow: usage.contextWindow,
          percent: usage.percent,
        }
      : null,
    contextBreakdown:
      projection && usage
        ? buildContextBreakdown(
            projection.messages,
            session.sessionManager.getBranch(),
            usage.tokens,
            compaction.enabled && usage.contextWindow > compaction.reserveTokens
              ? usage.contextWindow - compaction.reserveTokens
              : null,
            projection.entries.flatMap(({ sourceEntry, messages }) =>
              messages.map(() =>
                sourceEntry.type === 'message'
                  ? {
                      entryId: sourceEntry.id,
                      messageId: messageIdForEntry(sourceEntry.id),
                    }
                  : undefined,
              ),
            ),
          )
        : null,
    stats,
    availableTools,
    contextFiles,
  };
}

export function readLoadedContextFile(
  managed: ManagedSession,
  agentDir: string,
  requestedPath: string,
): ContextFilePreviewDto {
  const trimmed = requestedPath.trim();
  if (!trimmed) {
    throw new ServiceError(400, 'invalid_path', '文件路径不能为空');
  }
  const normalizedTarget = resolve(trimmed);
  const entry = collectLoadedContextEntries(managed, agentDir).find(
    (item) => item.path === trimmed || resolve(item.path) === normalizedTarget,
  );
  if (!entry) {
    throw new ServiceError(
      404,
      'context_file_not_found',
      '未找到已加载的上下文文件',
    );
  }

  const buf = Buffer.from(entry.content, 'utf8');
  const truncated = buf.length > MAX_CONTEXT_PREVIEW_BYTES;
  const content = truncated
    ? buf.subarray(0, MAX_CONTEXT_PREVIEW_BYTES).toString('utf8')
    : entry.content;

  return {
    path: entry.path,
    name: entry.name,
    kind: entry.kind,
    scope: entry.scope,
    content,
    size: entry.size,
    truncated,
  };
}

export interface SessionContextDeps {
  readonly managed: ReadonlyMap<string, ManagedSession>;
  readonly sessionStore: SessionStore;
  readonly workspaceStore: WorkspaceStore;
  readonly trustService: WorkspaceTrustService;
  readonly wsHub: WsHub;
  getRecordOrThrow(sessionId: string): SessionRecord;
  assertNotBusy(sessionId: string): void;
  reservePrompt(sessionId: string): () => void;
  ensureManagedSession(record: SessionRecord): Promise<ManagedSession>;
}

export async function compactSessionRecord(
  deps: SessionContextDeps,
  sessionId: string,
  instructions?: string,
): Promise<CompactionResultDto> {
  const record = deps.getRecordOrThrow(sessionId);
  if (record.archived) {
    throw new ServiceError(409, 'session_archived', '已归档会话仅支持只读查看');
  }
  deps.assertNotBusy(sessionId);
  const release = deps.reservePrompt(sessionId);
  let managed: ManagedSession | undefined;
  try {
    managed = await deps.ensureManagedSession(record);
    managed.isPreparingPrompt = true;
    return await compactManagedSession(
      managed,
      deps.sessionStore,
      deps.wsHub,
      instructions,
    );
  } finally {
    if (managed) managed.isPreparingPrompt = false;
    release();
  }
}

export async function compactManagedSession(
  managed: ManagedSession,
  sessionStore: SessionStore,
  wsHub: WsHub,
  instructions?: string,
): Promise<CompactionResultDto> {
  try {
    const customInstructions = instructions?.trim() || undefined;
    const result = await managed.runtime.session.compact(customInstructions);
    sessionStore.touch(managed.sessionId, new Date().toISOString());
    wsHub.broadcast({ type: 'context.updated', sessionId: managed.sessionId });
    wsHub.broadcast({ type: 'session.updated', sessionId: managed.sessionId });
    return {
      summary: result.summary,
      firstKeptEntryId: result.firstKeptEntryId,
      tokensBefore: result.tokensBefore,
    };
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    throw new ServiceError(400, 'compaction_failed', message);
  }
}

export async function reloadWorkspaceTrustById(
  deps: {
    readonly managed: ReadonlyMap<string, ManagedSession>;
    readonly sessionStore: SessionStore;
    readonly workspaceStore: WorkspaceStore;
    readonly trustService: WorkspaceTrustService;
    readonly wsHub: WsHub;
  },
  workspaceId: string,
): Promise<void> {
  const ws = deps.workspaceStore.getById(workspaceId);
  if (!ws) return;
  await reloadWorkspaceSessionsTrust(
    deps.managed,
    deps.sessionStore,
    workspaceId,
    deps.trustService.isPathTrusted(ws.path),
    deps.wsHub,
  );
}

export async function reloadWorkspaceSessionsTrust(
  managedMap: ReadonlyMap<string, ManagedSession>,
  sessionStore: SessionStore,
  workspaceId: string,
  trusted: boolean,
  wsHub: WsHub,
): Promise<void> {
  const records = sessionStore.listByWorkspace(workspaceId);
  for (const record of records) {
    const managed = managedMap.get(record.id);
    if (!managed) continue;
    if (
      managed.status === 'running' ||
      managed.status === 'waiting_approval' ||
      managed.status === 'stopping'
    ) {
      continue;
    }
    managed.runtime.services.settingsManager.setProjectTrusted(trusted);
    await managed.runtime.session.reload();
    wsHub.broadcast({ type: 'context.updated', sessionId: record.id });
  }
}
