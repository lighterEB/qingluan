import type { ThinkingLevel } from '@earendil-works/pi-agent-core';
import {
  createAgentSessionFromServices,
  createAgentSessionRuntime,
  createAgentSessionServices,
  SessionManager,
  SettingsManager,
} from '@earendil-works/pi-coding-agent';
import type {
  AgentSessionRuntime,
  CreateAgentSessionRuntimeFactory,
  ExtensionFactory,
} from '@earendil-works/pi-coding-agent';

import type { SessionRecord } from '../database/session-store.js';
import type {
  ApprovalPolicy,
  ThinkingLevelSetting,
} from '../database/settings-store.js';
import type { ProviderService } from '../settings/provider-service.js';
import type { SessionRunStatus } from '../transport/events.js';
import type { WsHub } from '../transport/ws-hub.js';
import type { ApprovalGate } from './approval-gate.js';
import { attachSessionEventBridge } from './session-events.js';
import type { ManagedSession, SessionContextDto } from './session-types.js';

export async function createManagedAgentRuntime(options: {
  cwd: string;
  agentDir: string;
  sessionManager: SessionManager;
  isWorkspaceSession: boolean;
  modelProvider: string | null;
  modelId: string | null;
  thinkingLevel: ThinkingLevelSetting | null;
  providerService: ProviderService;
  approvalExtension: ExtensionFactory;
}): Promise<AgentSessionRuntime> {
  const factory: CreateAgentSessionRuntimeFactory = async ({
    cwd,
    agentDir,
    sessionManager,
    sessionStartEvent,
  }) => {
    const settingsManager = SettingsManager.inMemory({
      compaction: { enabled: true },
      cacheWarming: 'off',
    });
    const services = await createAgentSessionServices({
      cwd,
      agentDir,
      modelRuntime: options.providerService.modelRuntime,
      settingsManager,
      resourceLoaderOptions: {
        noExtensions: true,
        noSkills: true,
        noPromptTemplates: true,
        noThemes: true,
        noContextFiles: !options.isWorkspaceSession,
        ...(options.isWorkspaceSession
          ? { extensionFactories: [options.approvalExtension] }
          : {}),
      },
    });
    const model =
      options.modelProvider && options.modelId
        ? options.providerService.modelRuntime.getModel(
            options.modelProvider,
            options.modelId,
          )
        : undefined;
    const result = await createAgentSessionFromServices({
      services,
      sessionManager,
      sessionStartEvent,
      ...(model ? { model } : {}),
      ...(options.thinkingLevel
        ? { thinkingLevel: options.thinkingLevel as ThinkingLevel }
        : {}),
      ...(options.isWorkspaceSession
        ? { tools: ['read', 'write', 'edit', 'bash'] }
        : { noTools: 'all' }),
    });
    return { ...result, services, diagnostics: services.diagnostics };
  };

  return createAgentSessionRuntime(factory, {
    cwd: options.cwd,
    agentDir: options.agentDir,
    sessionManager: options.sessionManager,
  });
}

export async function openManagedSessionEntry(options: {
  cwd: string;
  agentDir: string;
  sessionManager: SessionManager;
  isWorkspaceSession: boolean;
  modelProvider: string | null;
  modelId: string | null;
  thinkingLevel: ThinkingLevelSetting | null;
  providerService: ProviderService;
  approvalGate: ApprovalGate;
  getPolicy: () => ApprovalPolicy;
  wsHub: WsHub;
  onStatusChange: (
    managed: ManagedSession,
    status: SessionRunStatus,
    errorMessage?: string,
  ) => void;
  onSettled: (
    managed: ManagedSession,
    status: SessionRunStatus,
    errorMessage?: string,
  ) => void;
  register: (managed: ManagedSession) => void;
}): Promise<ManagedSession> {
  const sessionId = options.sessionManager.getSessionId();
  let ref: ManagedSession | null = null;
  const approvalExtension = options.approvalGate.createExtension({
    sessionId,
    getPolicy: options.getPolicy,
    onRequested: (payload) => {
      if (ref && ref.status !== 'stopping') {
        options.onStatusChange(ref, 'waiting_approval');
      }
      options.wsHub.broadcast({
        type: 'approval.requested',
        approval: payload,
      });
    },
    onResolved: (_sid, approvalId, decision) => {
      if (ref && ref.status === 'waiting_approval') {
        options.onStatusChange(ref, 'running');
      }
      options.wsHub.broadcast({
        type: 'approval.resolved',
        sessionId,
        approvalId,
        decision,
      });
    },
  });

  const runtime = await createManagedAgentRuntime({
    cwd: options.cwd,
    agentDir: options.agentDir,
    sessionManager: options.sessionManager,
    isWorkspaceSession: options.isWorkspaceSession,
    modelProvider: options.modelProvider,
    modelId: options.modelId,
    thinkingLevel: options.thinkingLevel,
    providerService: options.providerService,
    approvalExtension,
  });

  const managed: ManagedSession = {
    sessionId,
    runtime,
    unsubscribe: () => undefined,
    status: 'idle',
    turnBaseline: null,
  };
  ref = managed;
  managed.unsubscribe = attachSessionEventBridge(
    sessionId,
    runtime.session,
    options.wsHub,
    {
      getStatus: () => managed.status,
      setStatus: (status, err) => options.onStatusChange(managed, status, err),
      onSettled: (status, err) => options.onSettled(managed, status, err),
    },
  );
  options.register(managed);
  return managed;
}

export function buildReadonlySessionContext(
  record: SessionRecord,
): SessionContextDto {
  const reader = SessionManager.open(record.sessionFile);
  let userMessages = 0;
  let assistantMessages = 0;
  for (const entry of reader.getBranch()) {
    if (entry.type !== 'message') continue;
    const role = (entry.message as unknown as Record<string, unknown>).role;
    if (role === 'user') userMessages += 1;
    else if (role === 'assistant') assistantMessages += 1;
  }
  return {
    sessionId: record.id,
    contextUsage: null,
    stats: {
      userMessages,
      assistantMessages,
      totalMessages: userMessages + assistantMessages,
      inputTokens: 0,
      outputTokens: 0,
      cacheReadTokens: 0,
      cacheWriteTokens: 0,
      totalTokens: 0,
      cost: 0,
    },
    availableTools: [],
    contextFiles: [],
  };
}

export function buildManagedSessionContext(
  managed: ManagedSession,
): SessionContextDto {
  const session = managed.runtime.session;
  const usage = session.getContextUsage();
  const stats = session.getSessionStats();
  const activeNames = new Set(session.getActiveToolNames());
  const availableTools = session
    .getAllTools()
    .filter((t) => activeNames.has(t.name))
    .map((t) => ({ name: t.name, description: t.description }));
  const agentsFiles = session.resourceLoader.getAgentsFiles().agentsFiles;

  return {
    sessionId: managed.sessionId,
    contextUsage: usage
      ? {
          tokens: usage.tokens,
          contextWindow: usage.contextWindow,
          percent: usage.percent,
        }
      : null,
    stats: {
      userMessages: stats.userMessages,
      assistantMessages: stats.assistantMessages,
      totalMessages: stats.totalMessages,
      inputTokens: stats.tokens.input,
      outputTokens: stats.tokens.output,
      cacheReadTokens: stats.tokens.cacheRead,
      cacheWriteTokens: stats.tokens.cacheWrite,
      totalTokens: stats.tokens.total,
      cost: stats.cost,
    },
    availableTools,
    contextFiles: agentsFiles.map((f) => ({
      path: f.path,
      size: Buffer.byteLength(f.content, 'utf8'),
    })),
  };
}
