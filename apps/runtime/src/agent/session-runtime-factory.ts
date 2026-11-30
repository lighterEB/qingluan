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

import type {
  ApprovalPolicy,
  ThinkingLevelSetting,
} from '../database/settings-store.js';
import type { ProviderService } from '../settings/provider-service.js';
import type { SessionRunStatus } from '../transport/events.js';
import type { WsHub } from '../transport/ws-hub.js';
import type { ApprovalGate } from './approval-gate.js';
import { selectAssistantSkills } from './assistant-config.js';
import { ATTACHMENT_METADATA_TYPE } from './message-attachments.js';
import {
  attachSessionEventBridge,
  type SessionEventBridgeCallbacks,
} from './session-events.js';
import type { ManagedSession } from './session-types.js';

export async function createManagedAgentRuntime(options: {
  cwd: string;
  agentDir: string;
  sessionManager: SessionManager;
  isWorkspaceSession: boolean;
  toolsEnabled: boolean;
  isProjectTrusted: boolean;
  modelProvider: string | null;
  modelId: string | null;
  thinkingLevel: ThinkingLevelSetting | null;
  assistantSystemPrompt: string;
  assistantSkillIds: readonly string[];
  providerService: ProviderService;
  approvalExtension: ExtensionFactory;
}): Promise<AgentSessionRuntime> {
  const factory: CreateAgentSessionRuntimeFactory = async ({
    cwd,
    agentDir,
    sessionManager,
    sessionStartEvent,
  }) => {
    const settingsManager = SettingsManager.create(cwd, agentDir);
    settingsManager.applyOverrides({
      compaction: { enabled: true },
      cacheWarming: 'off',
    });
    settingsManager.setProjectTrusted(
      options.isWorkspaceSession && options.isProjectTrusted,
    );
    const services = await createAgentSessionServices({
      cwd,
      agentDir,
      modelRuntime: options.providerService.modelRuntime,
      settingsManager,
      resourceLoaderOptions: {
        noExtensions: !options.isWorkspaceSession,
        noSkills: false,
        noPromptTemplates: true,
        noThemes: true,
        noContextFiles: !options.isWorkspaceSession,
        disabledBuiltinExtensions: ['mcp', 'codemode', 'tool-search'],
        extensionFactories: [options.approvalExtension],
        ...(options.assistantSystemPrompt
          ? { appendSystemPrompt: [options.assistantSystemPrompt] }
          : {}),
        ...(options.toolsEnabled
          ? {}
          : {
              systemPrompt:
                '当前会话处于纯文本对话模式，已禁用本地文件读写、终端命令与联网工具。请直接依据对话内容和附件回答。严禁输出或伪造 <tool_call>、DSML 等工具调用格式标签。如果任务需要读取文件或执行命令，请提示用户在输入框底部切换工具权限或绑定工作区。',
            }),
      },
    });
    if (options.assistantSkillIds.length > 0) {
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
      ...(options.toolsEnabled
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

interface OpenManagedSessionEntryOptions {
  cwd: string;
  agentDir: string;
  sessionManager: SessionManager;
  isWorkspaceSession: boolean;
  toolsEnabled: boolean;
  isProjectTrusted: boolean;
  modelProvider: string | null;
  modelId: string | null;
  thinkingLevel: ThinkingLevelSetting | null;
  assistantSystemPrompt: string;
  assistantSkillIds: readonly string[];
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
    getPendingMessageMetadata: () => managed.pendingMessageMetadata,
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
  };
}

export async function openManagedSessionEntry(
  options: OpenManagedSessionEntryOptions,
): Promise<ManagedSession> {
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
    toolsEnabled: options.toolsEnabled,
    isProjectTrusted: options.isProjectTrusted,
    modelProvider: options.modelProvider,
    modelId: options.modelId,
    thinkingLevel: options.thinkingLevel,
    assistantSystemPrompt: options.assistantSystemPrompt,
    assistantSkillIds: options.assistantSkillIds,
    providerService: options.providerService,
    approvalExtension,
  });

  const managed: ManagedSession = {
    sessionId,
    runtime,
    unsubscribe: () => undefined,
    status: 'idle',
    toolsEnabled: options.toolsEnabled,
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
