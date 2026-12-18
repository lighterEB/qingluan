import { join, resolve } from 'node:path';
import type { ThinkingLevel } from '@earendil-works/pi-agent-core';
import {
  createAgentSessionFromServices,
  createAgentSessionRuntime,
  createAgentSessionServices,
  createCodemodeExtension,
  createMcpExtension,
  createToolSearchExtension,
  SessionManager,
  SettingsManager,
} from '@earendil-works/pi-coding-agent';
import type {
  AgentSessionRuntime,
  CreateAgentSessionRuntimeFactory,
  ExtensionFactory,
} from '@earendil-works/pi-coding-agent';

import type {
  ApprovalPolicy,
  RuntimeAdvancedSettings,
  ThinkingLevelSetting,
} from '../database/settings-store.js';
import { loadRuntimeMcpConfig } from '../mcp/mcp-config.js';
import type { ProviderService } from '../settings/provider-service.js';
import type { SessionRunStatus } from '../transport/events.js';
import type { WsHub } from '../transport/ws-hub.js';
import type { ApprovalGate } from './approval-gate.js';
import {
  selectAssistantSkills,
  type AssistantDefaults,
} from './assistant-config.js';
import {
  ABORTED_MESSAGE_METADATA_TYPE,
  APPROVAL_RESOLUTION_METADATA_TYPE,
  AUTO_APPROVED_METADATA_TYPE,
} from './history-mapper.js';
import type { AutoApprovalRuleRecord } from '../database/auto-approval-store.js';
import { ATTACHMENT_METADATA_TYPE } from './message-attachments.js';
import {
  attachSessionEventBridge,
  type SessionEventBridgeCallbacks,
} from './session-events.js';
import type { ManagedSession } from './session-types.js';

const DISABLED_BUILTIN_EXTENSIONS = ['mcp', 'codemode', 'tool-search'] as const;

function buildResourceLoaderOptions(options: {
  agentDir: string;
  isWorkspaceSession: boolean;
  assistantSystemPrompt: string;
  approvalExtension: ExtensionFactory;
  extraExtensions?: readonly ExtensionFactory[];
  codemodeMode?: 'on' | 'only';
  codemodeInlineBudget?: number;
}) {
  const agentDirResolved = resolve(options.agentDir);
  return {
    noExtensions: false,
    noSkills: false,
    noPromptTemplates: false,
    noThemes: true,
    noContextFiles: false,
    agentsFilesOverride: options.isWorkspaceSession
      ? undefined
      : (current: {
          agentsFiles: Array<{ path: string; content: string }>;
        }) => ({
          agentsFiles: current.agentsFiles.filter((file) =>
            resolve(file.path).startsWith(agentDirResolved),
          ),
        }),
    disabledBuiltinExtensions: [...DISABLED_BUILTIN_EXTENSIONS],
    extensionFactories: [
      createMcpExtension({
        startupWaitMs: 5000,
        logPath: join(options.agentDir, 'mcp.log'),
        loadConfig: (ctx) =>
          loadRuntimeMcpConfig({
            agentDir: options.agentDir,
            cwd: ctx.cwd,
            projectTrusted:
              options.isWorkspaceSession && ctx.isProjectTrusted(),
          }),
      }),
      createCodemodeExtension({
        mode: options.codemodeMode ?? 'on',
        inlineBudget: options.codemodeInlineBudget ?? 0,
      }),
      createToolSearchExtension(),
      ...(options.extraExtensions ?? []),
      options.approvalExtension,
    ],
    ...(options.assistantSystemPrompt
      ? {
          appendSystemPromptOverride: (base: string[]) => [
            ...base,
            options.assistantSystemPrompt,
          ],
        }
      : {}),
  };
}

function buildSettingsOverrides(adv?: RuntimeAdvancedSettings) {
  return {
    compaction: {
      enabled: adv?.compactionEnabled ?? true,
      ...(adv ? { reserveTokens: adv.compactionReserveTokens } : {}),
      ...(adv ? { keepRecentTokens: adv.compactionKeepRecentTokens } : {}),
    },
    cacheWarming: adv?.cacheWarming ?? 'off',
    ...(adv ? { transport: adv.transport } : {}),
    ...(adv
      ? {
          retry: { enabled: adv.retryEnabled, maxRetries: adv.retryMaxRetries },
        }
      : {}),
  };
}

function buildAssistantToolOptions(allowedTools: readonly string[] | null) {
  if (allowedTools === null) return {};
  return allowedTools.length === 0
    ? { noTools: 'all' as const }
    : { tools: [...allowedTools] };
}

function restoreDefaultActiveToolsIfUnrestricted(
  session: {
    getActiveToolNames(): string[];
    setActiveToolsByName(names: string[]): void;
  },
  settingsManager: SettingsManager,
  allowedTools: readonly string[] | null,
): void {
  if (allowedTools !== null) return;
  const defaultNames = settingsManager.getDefaultTools() ?? [
    'read',
    'bash',
    'edit',
    'write',
  ];
  session.setActiveToolsByName([
    ...new Set([...session.getActiveToolNames(), ...defaultNames]),
  ]);
}

async function createManagedAgentRuntime(options: {
  cwd: string;
  agentDir: string;
  sessionManager: SessionManager;
  isWorkspaceSession: boolean;
  isProjectTrusted: boolean;
  modelProvider: string | null;
  modelId: string | null;
  thinkingLevel: ThinkingLevelSetting | null;
  assistantSystemPrompt: string;
  assistantSkillIds: readonly string[] | null;
  assistantAllowedTools: readonly string[] | null;
  providerService: ProviderService;
  approvalExtension: ExtensionFactory;
  extraExtensions?: readonly ExtensionFactory[];
  codemodeMode?: 'on' | 'only';
  codemodeInlineBudget?: number;
  advancedSettings?: RuntimeAdvancedSettings;
}): Promise<AgentSessionRuntime> {
  const factory: CreateAgentSessionRuntimeFactory = async ({
    cwd,
    agentDir,
    sessionManager,
    sessionStartEvent,
  }) => {
    const settingsManager = SettingsManager.create(cwd, agentDir);
    settingsManager.applyOverrides(
      buildSettingsOverrides(options.advancedSettings),
    );
    settingsManager.setProjectTrusted(
      options.isWorkspaceSession && options.isProjectTrusted,
    );
    const services = await createAgentSessionServices({
      cwd,
      agentDir,
      modelRuntime: options.providerService.modelRuntime,
      settingsManager,
      resourceLoaderOptions: buildResourceLoaderOptions({
        agentDir,
        isWorkspaceSession: options.isWorkspaceSession,
        assistantSystemPrompt: options.assistantSystemPrompt,
        approvalExtension: options.approvalExtension,
        extraExtensions: options.extraExtensions,
        codemodeMode: options.codemodeMode,
        codemodeInlineBudget: options.codemodeInlineBudget,
      }),
    });
    if (options.assistantSkillIds !== null) {
      // Pi 在 skillsOverride 返回后才补齐来源；按最终标识过滤，避免同名技能被误选。
      const loader = services.resourceLoader;
      const getSkills = loader.getSkills.bind(loader);
      loader.getSkills = () => {
        const result = getSkills();
        return {
          ...result,
          skills: selectAssistantSkills(
            result.skills,
            options.assistantSkillIds,
          ),
        };
      };
    }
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
      ...buildAssistantToolOptions(options.assistantAllowedTools),
    });
    await result.session.bindExtensions({ mode: 'json' });
    restoreDefaultActiveToolsIfUnrestricted(
      result.session,
      settingsManager,
      options.assistantAllowedTools,
    );
    return { ...result, services, diagnostics: services.diagnostics };
  };

  return createAgentSessionRuntime(factory, {
    cwd: options.cwd,
    agentDir: options.agentDir,
    sessionManager: options.sessionManager,
  });
}

interface OpenManagedSessionEntryOptions {
  cwd: string;
  agentDir: string;
  sessionManager: SessionManager;
  isWorkspaceSession: boolean;
  isProjectTrusted: boolean;
  modelProvider: string | null;
  modelId: string | null;
  thinkingLevel: ThinkingLevelSetting | null;
  assistant: AssistantDefaults;
  providerService: ProviderService;
  approvalGate: ApprovalGate;
  getPolicy: () => ApprovalPolicy;
  listAutoApprovalRules?: () => readonly AutoApprovalRuleRecord[];
  extraExtensions?: readonly ExtensionFactory[];
  codemodeMode?: 'on' | 'only';
  codemodeInlineBudget?: number;
  advancedSettings?: RuntimeAdvancedSettings;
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
  onQueueUpdate: (sessionId: string) => void;
  onMessagePersisted: (message: object, streamId: string) => void;
  initialMessageSeq: number;
  register: (managed: ManagedSession) => void;
}

function createSessionEventBridgeCallbacks(
  options: OpenManagedSessionEntryOptions,
  managed: ManagedSession,
  runtime: AgentSessionRuntime,
): SessionEventBridgeCallbacks {
  return {
    getStatus: () => managed.status,
    setStatus: (status, err) => options.onStatusChange(managed, status, err),
    onSettled: (status, err) => options.onSettled(managed, status, err),
    onQueueUpdate: () => options.onQueueUpdate(managed.sessionId),
    takePendingMessageMetadata: () => {
      const metadata = managed.pendingMessageMetadata;
      managed.pendingMessageMetadata = undefined;
      return metadata;
    },
    getTurnAssistant: () => ({
      assistantId: managed.assistant.assistantId,
      assistantName: managed.assistant.name,
    }),
    onMessagePersisted: options.onMessagePersisted,
    onUserMessagePersisted: (metadata) => {
      queueMicrotask(() => {
        const entry = runtime.session.sessionManager.getLeafEntry();
        if (entry?.type !== 'message' || entry.message.role !== 'user') return;
        runtime.session.sessionManager.appendCustomEntry(
          ATTACHMENT_METADATA_TYPE,
          { targetEntryId: entry.id, ...metadata },
        );
      });
    },
    onAssistantAborted: (message) => {
      const branch = runtime.session.sessionManager.getBranch();
      for (let i = branch.length - 1; i >= 0; i -= 1) {
        const entry = branch[i];
        if (entry.type === 'message' && entry.message === message) {
          runtime.session.sessionManager.appendCustomEntry(
            ABORTED_MESSAGE_METADATA_TYPE,
            { targetEntryId: entry.id },
          );
          return;
        }
      }
    },
    hasPendingApproval: (toolCallId) =>
      options.approvalGate
        .listForSession(managed.sessionId)
        .some((item) => item.toolCallId === toolCallId),
  };
}

function createManagedApprovalExtension(
  options: OpenManagedSessionEntryOptions,
  sessionId: string,
  getRef: () => ManagedSession | null,
): ExtensionFactory {
  return options.approvalGate.createExtension({
    sessionId,
    getPolicy: () => getRef()?.approvalPolicy ?? options.getPolicy(),
    listAutoApprovalRules: options.listAutoApprovalRules,
    onAutoApproved: (info) => {
      const ref = getRef();
      if (ref) {
        ref.runtime.session.sessionManager.appendCustomEntry(
          AUTO_APPROVED_METADATA_TYPE,
          {
            toolCallId: info.toolCallId,
            toolName: info.toolName,
            reason: info.reason,
            ...(info.rulePattern ? { rulePattern: info.rulePattern } : {}),
          },
        );
      }
      options.wsHub.broadcast({
        type: 'tool.auto_approved',
        sessionId: info.sessionId,
        toolCallId: info.toolCallId,
        toolName: info.toolName,
        reason: info.reason,
        ...(info.rulePattern ? { rulePattern: info.rulePattern } : {}),
      });
    },
    onRequested: (payload) => {
      const ref = getRef();
      if (ref && ref.status !== 'stopping') {
        options.onStatusChange(ref, 'waiting_approval');
      }
      options.wsHub.broadcast({
        type: 'approval.requested',
        approval: payload,
      });
    },
    onResolved: (_sid, approvalId, decision, toolCallId) => {
      const ref = getRef();
      if (
        ref &&
        ref.status === 'waiting_approval' &&
        options.approvalGate.listForSession(sessionId).length === 0
      ) {
        options.onStatusChange(ref, 'running');
      }
      if (ref && (decision === 'deny' || decision === 'cancelled')) {
        ref.runtime.session.sessionManager.appendCustomEntry(
          APPROVAL_RESOLUTION_METADATA_TYPE,
          { toolCallId, decision },
        );
      }
      options.wsHub.broadcast({
        type: 'approval.resolved',
        sessionId,
        approvalId,
        toolCallId,
        decision,
      });
    },
  });
}

export async function openManagedSessionEntry(
  options: OpenManagedSessionEntryOptions,
): Promise<ManagedSession> {
  const sessionId = options.sessionManager.getSessionId();
  let ref: ManagedSession | null = null;
  const approvalExtension = createManagedApprovalExtension(
    options,
    sessionId,
    () => ref,
  );

  const runtime = await createManagedAgentRuntime({
    cwd: options.cwd,
    agentDir: options.agentDir,
    sessionManager: options.sessionManager,
    isWorkspaceSession: options.isWorkspaceSession,
    isProjectTrusted: options.isProjectTrusted,
    modelProvider: options.modelProvider,
    modelId: options.modelId,
    thinkingLevel: options.thinkingLevel,
    assistantSystemPrompt: options.assistant.systemPrompt,
    assistantSkillIds: options.assistant.skillIds,
    assistantAllowedTools: options.assistant.allowedTools,
    providerService: options.providerService,
    approvalExtension,
    extraExtensions: options.extraExtensions,
    codemodeMode: options.codemodeMode,
    codemodeInlineBudget: options.codemodeInlineBudget,
    advancedSettings: options.advancedSettings,
  });

  const managed: ManagedSession = {
    sessionId,
    runtime,
    assistant: options.assistant,
    unsubscribe: () => undefined,
    status: 'idle',
    approvalPolicy: options.getPolicy(),
    turnBaseline: null,
  };
  ref = managed;
  managed.unsubscribe = attachSessionEventBridge(
    sessionId,
    runtime.session,
    options.wsHub,
    createSessionEventBridgeCallbacks(options, managed, runtime),
    options.initialMessageSeq,
  );
  options.register(managed);
  return managed;
}
