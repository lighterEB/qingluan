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
import {
  ATTACHMENT_METADATA_TYPE,
  type MessageAttachmentMetadata,
} from './message-attachments.js';
import { attachSessionEventBridge } from './session-events.js';
import type { ManagedSession } from './session-types.js';

export async function createManagedAgentRuntime(options: {
  cwd: string;
  agentDir: string;
  sessionManager: SessionManager;
  isWorkspaceSession: boolean;
  isProjectTrusted: boolean;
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
      resourceLoaderOptions: options.isWorkspaceSession
        ? {
            noExtensions: false,
            noSkills: false,
            noPromptTemplates: true,
            noThemes: true,
            noContextFiles: false,
            disabledBuiltinExtensions: ['mcp', 'codemode', 'tool-search'],
            extensionFactories: [options.approvalExtension],
          }
        : {
            noExtensions: true,
            noSkills: false,
            noPromptTemplates: true,
            noThemes: true,
            noContextFiles: true,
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
  isProjectTrusted: boolean;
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
    isProjectTrusted: options.isProjectTrusted,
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
      getPendingMessageMetadata: () => managed.pendingMessageMetadata,
      onUserMessagePersisted: (metadata: MessageAttachmentMetadata) => {
        queueMicrotask(() => {
          const entry = runtime.session.sessionManager.getLeafEntry();
          if (entry?.type !== 'message' || entry.message.role !== 'user')
            return;
          runtime.session.sessionManager.appendCustomEntry(
            ATTACHMENT_METADATA_TYPE,
            { targetEntryId: entry.id, ...metadata },
          );
        });
      },
    },
  );
  options.register(managed);
  return managed;
}
