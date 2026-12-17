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
import {
  createCostGuard,
  hasUsage,
  summarizeSessionUsage,
} from './subagent-usage.js';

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
  readonly getIsProjectTrusted?: () => boolean;
  readonly parentModel?: {
    readonly providerId: string;
    readonly modelId: string;
  };
  readonly role: AssistantRecord;
  readonly task: string;
  readonly context?: string;
  readonly signal: AbortSignal;
  readonly extraExtensions: readonly ExtensionFactory[];
  readonly getPolicy: () => ApprovalPolicy;
  readonly listAutoApprovalRules: () => readonly AutoApprovalRuleRecord[];
  readonly onModelResolved?: (model: { provider: string; id: string }) => void;
  readonly onUsage?: (entry: {
    provider: string;
    model: string;
    usage: Usage;
    note: string;
  }) => void;
}

const CANCELLED_MESSAGE = '子代理任务已取消';

function throwIfCancelled(signal: AbortSignal): void {
  if (signal.aborted) throw new Error(CANCELLED_MESSAGE);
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

function finalAssistantMessage(
  messages: readonly unknown[],
): Record<string, unknown> | undefined {
  for (let index = messages.length - 1; index >= 0; index -= 1) {
    const msg = messages[index];
    if (
      msg &&
      typeof msg === 'object' &&
      (msg as { role?: unknown }).role === 'assistant'
    ) {
      return msg as Record<string, unknown>;
    }
  }
  return undefined;
}

function assertCompletedAssistant(
  messages: readonly unknown[],
  signal: AbortSignal,
): void {
  if (signal.aborted) throw new Error(CANCELLED_MESSAGE);
  const finalMessage = finalAssistantMessage(messages);
  const finalStopReason =
    typeof finalMessage?.stopReason === 'string'
      ? finalMessage.stopReason
      : undefined;
  if (finalStopReason === 'aborted') throw new Error(CANCELLED_MESSAGE);
  if (finalStopReason === 'error') {
    const errorMessage =
      typeof finalMessage?.errorMessage === 'string' &&
      finalMessage.errorMessage.length > 0
        ? finalMessage.errorMessage
        : '子代理模型执行失败';
    throw new Error(errorMessage);
  }
}

async function openChildSession(
  deps: ChildSessionRunDeps,
  params: ChildSessionRunParams,
) {
  throwIfCancelled(params.signal);
  const settingsManager = SettingsManager.create(params.cwd, deps.agentDir);
  settingsManager.applyOverrides({
    compaction: { enabled: true },
    cacheWarming: 'off',
  });
  const trusted =
    params.isWorkspaceSession &&
    (params.getIsProjectTrusted
      ? params.getIsProjectTrusted()
      : params.isProjectTrusted);
  settingsManager.setProjectTrusted(trusted);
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
  throwIfCancelled(params.signal);
  const resolvedModel = resolveSubagentModel(deps, params);
  throwIfCancelled(params.signal);
  const sessionManager = SessionManager.inMemory(params.cwd);
  const { session } = await createAgentSessionFromServices({
    services,
    sessionManager,
    ...(resolvedModel ? { model: resolvedModel } : {}),
    ...(params.role.thinkingLevel
      ? { thinkingLevel: params.role.thinkingLevel as ThinkingLevel }
      : {}),
    ...(params.role.allowedTools
      ? { tools: [...params.role.allowedTools] }
      : {}),
  });
  try {
    throwIfCancelled(params.signal);
    await session.bindExtensions({ mode: 'json' });
    throwIfCancelled(params.signal);
    return { session, model: resolvedModel };
  } catch (error) {
    await session.dispose();
    throw error;
  }
}

function resolveSubagentModel(
  deps: ChildSessionRunDeps,
  params: ChildSessionRunParams,
) {
  if (params.role.modelProvider && params.role.modelId) {
    return deps.providerService.resolveEffectiveModel({
      providerId: params.role.modelProvider,
      modelId: params.role.modelId,
    });
  }
  if (params.parentModel) {
    const parentAvailable = deps.providerService
      .listModels()
      .some(
        (m) =>
          m.available &&
          m.providerId === params.parentModel!.providerId &&
          m.modelId === params.parentModel!.modelId,
      );
    if (parentAvailable) {
      return deps.providerService.resolveEffectiveModel(params.parentModel);
    }
  }
  return deps.providerService.resolveEffectiveModel();
}

export async function executeChildSubagentSession(
  deps: ChildSessionRunDeps,
  params: ChildSessionRunParams,
): Promise<{
  output: string;
  usage?: TimelineMessageUsage;
  costUsd?: number;
}> {
  throwIfCancelled(params.signal);
  let session:
    Awaited<ReturnType<typeof openChildSession>>['session'] | undefined;
  let model: Awaited<ReturnType<typeof openChildSession>>['model'] | undefined;
  let unsub: (() => void) | undefined;
  let onAbort: (() => void) | undefined;
  let latestText = '';
  const costGuard = createCostGuard(params.role.maxCostUsd);
  const assistantMessages: unknown[] = [];
  try {
    const opened = await openChildSession(deps, params);
    session = opened.session;
    model = opened.model;
    throwIfCancelled(params.signal);
    if (model) {
      params.onModelResolved?.({ provider: model.provider, id: model.id });
    }
    unsub = session.subscribe((event) => {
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
        assistantMessages.push(event.message);
        const usage = (event.message as { usage?: Usage }).usage;
        if (hasUsage(usage) && model && params.onUsage) {
          params.onUsage({
            provider: model.provider,
            model: model.id,
            usage,
            note: `subagent:${params.role.name}`,
          });
        }
        if (costGuard.record(usage)) void session?.abort();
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
    onAbort = () => {
      void session?.abort();
    };
    params.signal.addEventListener('abort', onAbort, { once: true });
    throwIfCancelled(params.signal);
    const promptText = params.context?.trim()
      ? `${params.task}\n\n---\n移交上下文：\n${params.context.trim()}`
      : params.task;
    try {
      await session.prompt(promptText);
    } catch (error) {
      if (costGuard.exceededError) throw costGuard.exceededError;
      if (params.signal.aborted)
        throw new Error(CANCELLED_MESSAGE, { cause: error });
      throw error;
    }
    if (costGuard.exceededError) throw costGuard.exceededError;
    assertCompletedAssistant(session.messages as unknown[], params.signal);
    const { summary, costUsd } = summarizeSessionUsage(
      assistantMessages.length > 0 ? assistantMessages : session.messages,
    );
    return { output: latestText.trim(), usage: summary, costUsd };
  } finally {
    if (onAbort) params.signal.removeEventListener('abort', onAbort);
    unsub?.();
    if (session) await session.dispose();
  }
}
