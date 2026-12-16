import type { ThinkingLevel } from '@earendil-works/pi-agent-core';
import {
  createAgentSessionFromServices,
  createAgentSessionServices,
  SessionManager,
  SettingsManager,
  type ExtensionFactory,
} from '@earendil-works/pi-coding-agent';
import type { Usage } from '@earendil-works/pi-ai';

import type { AssistantRecord } from '../database/assistant-store.js';
import type { AutoApprovalRuleRecord } from '../database/auto-approval-store.js';
import type { ApprovalPolicy } from '../database/settings-store.js';
import type { ProviderService } from '../settings/provider-service.js';
import type { TimelineMessageUsage } from '../transport/events.js';
import type { WsHub } from '../transport/ws-hub.js';
import type { ApprovalGate } from './approval-gate.js';

export interface ChildSessionRunDeps {
  readonly agentDir: string;
  readonly providerService: ProviderService;
  readonly approvalGate: ApprovalGate;
  readonly wsHub: WsHub;
}

export interface ChildSessionRunParams {
  readonly runId: string;
  readonly parentSessionId: string;
  readonly cwd: string;
  readonly isWorkspaceSession: boolean;
  readonly isProjectTrusted: boolean;
  readonly role: AssistantRecord;
  readonly task: string;
  readonly context?: string;
  readonly signal: AbortSignal;
  readonly extraExtensions: readonly ExtensionFactory[];
  readonly getPolicy: () => ApprovalPolicy;
  readonly listAutoApprovalRules: () => readonly AutoApprovalRuleRecord[];
  readonly onUsage?: (entry: {
    provider: string;
    model: string;
    usage: Usage;
    note: string;
  }) => void;
}

export function extractAssistantText(msg: unknown): string {
  if (!msg || typeof msg !== 'object') return '';
  const content = (msg as { content?: unknown }).content;
  if (typeof content === 'string') return content;
  if (!Array.isArray(content)) return '';
  return content
    .filter(
      (part): part is { type: 'text'; text: string } =>
        typeof part === 'object' &&
        part !== null &&
        (part as { type?: unknown }).type === 'text' &&
        typeof (part as { text?: unknown }).text === 'string',
    )
    .map((part) => part.text)
    .join('');
}

export function summarizeSessionUsage(messages: readonly unknown[]): {
  summary?: TimelineMessageUsage;
  costUsd: number;
  rawUsage?: Usage;
} {
  let input = 0;
  let output = 0;
  let cacheRead = 0;
  let cacheWrite = 0;
  let totalTokens = 0;
  let costUsd = 0;
  let lastRaw: Usage | undefined;
  for (const msg of messages) {
    if (!msg || typeof msg !== 'object') continue;
    const rec = msg as { role?: string; usage?: Usage };
    if (rec.role !== 'assistant' || !rec.usage) continue;
    lastRaw = rec.usage;
    input += rec.usage.input || 0;
    output += rec.usage.output || 0;
    cacheRead += rec.usage.cacheRead || 0;
    cacheWrite += rec.usage.cacheWrite || 0;
    totalTokens += rec.usage.totalTokens || 0;
    costUsd += rec.usage.cost?.total || 0;
  }
  if (totalTokens === 0 && input === 0 && output === 0) {
    return { costUsd: 0 };
  }
  return {
    summary: { input, output, cacheRead, cacheWrite, totalTokens },
    costUsd,
    rawUsage: lastRaw,
  };
}

async function openChildSession(
  deps: ChildSessionRunDeps,
  params: ChildSessionRunParams,
) {
  const settingsManager = SettingsManager.create(params.cwd, deps.agentDir);
  settingsManager.applyOverrides({
    compaction: { enabled: true },
    cacheWarming: 'off',
  });
  settingsManager.setProjectTrusted(
    params.isWorkspaceSession && params.isProjectTrusted,
  );
  const approvalExtension = deps.approvalGate.createExtension({
    sessionId: params.parentSessionId,
    getPolicy: params.getPolicy,
    listAutoApprovalRules: params.listAutoApprovalRules,
    onAutoApproved: (info) => {
      deps.wsHub.broadcast({
        type: 'tool.auto_approved',
        sessionId: info.sessionId,
        toolCallId: info.toolCallId,
        toolName: info.toolName,
        reason: info.reason,
        ...(info.rulePattern ? { rulePattern: info.rulePattern } : {}),
      });
    },
    onRequested: (payload) => {
      deps.wsHub.broadcast({ type: 'approval.requested', approval: payload });
    },
    onResolved: (sessionId, approvalId, decision, toolCallId) => {
      deps.wsHub.broadcast({
        type: 'approval.resolved',
        sessionId,
        approvalId,
        toolCallId,
        decision,
      });
    },
  });
  const services = await createAgentSessionServices({
    cwd: params.cwd,
    agentDir: deps.agentDir,
    modelRuntime: deps.providerService.modelRuntime,
    settingsManager,
    resourceLoaderOptions: {
      noExtensions: false,
      noSkills: false,
      noPromptTemplates: true,
      noThemes: true,
      noContextFiles: !params.isWorkspaceSession,
      disabledBuiltinExtensions: ['mcp', 'codemode', 'tool-search'],
      extensionFactories: [...params.extraExtensions, approvalExtension],
      ...(params.role.systemPrompt
        ? {
            appendSystemPromptOverride: (base: string[]) => [
              ...base,
              params.role.systemPrompt,
            ],
          }
        : {}),
    },
  });
  const explicitModel =
    params.role.modelProvider && params.role.modelId
      ? deps.providerService.modelRuntime.getModel(
          params.role.modelProvider,
          params.role.modelId,
        )
      : undefined;
  const fallbackModel =
    explicitModel ??
    (await deps.providerService.modelRuntime.getAvailable())[0];
  const sessionManager = SessionManager.inMemory(params.cwd);
  const { session } = await createAgentSessionFromServices({
    services,
    sessionManager,
    ...(fallbackModel ? { model: fallbackModel } : {}),
    ...(params.role.thinkingLevel
      ? { thinkingLevel: params.role.thinkingLevel as ThinkingLevel }
      : {}),
    ...(params.role.allowedTools
      ? { tools: [...params.role.allowedTools] }
      : {}),
  });
  await session.bindExtensions({ mode: 'json' });
  return { session, model: fallbackModel };
}

export async function executeChildSubagentSession(
  deps: ChildSessionRunDeps,
  params: ChildSessionRunParams,
): Promise<{
  output: string;
  usage?: TimelineMessageUsage;
  costUsd: number;
}> {
  const { session, model } = await openChildSession(deps, params);
  let latestText = '';
  const unsub = session.subscribe((event) => {
    if (event.type === 'tool_execution_start') {
      deps.wsHub.broadcast({
        type: 'subagent.progress',
        sessionId: params.parentSessionId,
        runId: params.runId,
        status: 'running',
        activeTool: event.toolName,
      });
    } else if (
      event.type === 'message_end' &&
      event.message.role === 'assistant'
    ) {
      const text = extractAssistantText(event.message);
      if (text) {
        latestText = text;
        deps.wsHub.broadcast({
          type: 'subagent.progress',
          sessionId: params.parentSessionId,
          runId: params.runId,
          status: 'running',
          previewText: text.slice(0, 200),
        });
      }
    }
  });
  const onAbort = () => {
    void session.abort();
  };
  params.signal.addEventListener('abort', onAbort, { once: true });
  try {
    const promptText = params.context?.trim()
      ? `${params.task}\n\n---\n移交上下文：\n${params.context.trim()}`
      : params.task;
    await session.prompt(promptText);
    const { summary, costUsd, rawUsage } = summarizeSessionUsage(
      session.messages as unknown[],
    );
    if (rawUsage && model && params.onUsage) {
      params.onUsage({
        provider: model.provider,
        model: model.id,
        usage: rawUsage,
        note: `subagent:${params.role.name}`,
      });
    }
    return { output: latestText.trim(), usage: summary, costUsd };
  } finally {
    params.signal.removeEventListener('abort', onAbort);
    unsub();
    await session.dispose();
  }
}
