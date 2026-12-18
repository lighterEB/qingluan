import fastifyWebsocket from '@fastify/websocket';
import Fastify from 'fastify';
import type { FastifyInstance } from 'fastify';

import { registerSessionRoutes } from './agent/routes.js';
import { registerAssistantRoutes } from './agent/assistant-routes.js';
import { registerCommandCatalogRoutes } from './agent/command-catalog.js';
import { registerMultiAgentRoutes } from './agent/multi-agent-routes.js';
import { McpService } from './mcp/mcp-service.js';
import { registerMcpRoutes } from './mcp/routes.js';
import { PromptService } from './prompts/prompt-service.js';
import { registerPromptRoutes } from './prompts/routes.js';
import { ResourceCatalogService } from './resources/resource-catalog.js';
import { ResourceService } from './resources/resource-service.js';
import { registerResourceRoutes } from './resources/routes.js';
import { registerSkillEditorRoutes } from './resources/skill-editor-routes.js';
import { AssistantStore } from './database/assistant-store.js';
import { AutoApprovalRuleStore } from './database/auto-approval-store.js';
import { PipelineStore } from './database/pipeline-store.js';
import { QingluanSessionCoordinator } from './agent/session-manager.js';
import { ensureRuntimeDirs, type RuntimeConfig } from './config.js';
import { openRuntimeDatabase } from './database/db.js';
import { SessionStore } from './database/session-store.js';
import { SettingsStore } from './database/settings-store.js';
import { WorkspaceStore } from './database/workspace-store.js';
import { registerFileRoutes } from './files/routes.js';
import { registerGitRoutes } from './git/routes.js';
import {
  registerCoreMiddleware,
  registerSystemRoutes,
} from './server-hooks.js';
import {
  applyProxyEnvironment,
  loadAdvancedSettings,
  registerAdvancedSettingsRoutes,
} from './settings/advanced-routes.js';
import { registerAutoApprovalRoutes } from './settings/auto-approval-routes.js';
import { ProviderService } from './settings/provider-service.js';
import { registerSettingsRoutes } from './settings/routes.js';
import { WsHub } from './transport/ws-hub.js';
import { registerWorkspaceRoutes } from './workspace/routes.js';
import { WorkspaceTrustService } from './workspace/trust-service.js';

const MAX_HTTP_BODY_BYTES = 32 * 1024 * 1024;

interface RuntimeServerContext {
  readonly app: FastifyInstance;
  readonly coordinator: QingluanSessionCoordinator;
  readonly providerService: ProviderService;
  readonly wsHub: WsHub;
  close(): Promise<void>;
}

interface ApiRouteDeps {
  readonly config: RuntimeConfig;
  readonly settingsStore: SettingsStore;
  readonly autoApprovalStore: AutoApprovalRuleStore;
  readonly workspaceStore: WorkspaceStore;
  readonly sessionStore: SessionStore;
  readonly assistantStore: AssistantStore;
  readonly pipelineStore: PipelineStore;
  readonly providerService: ProviderService;
  readonly trustService: WorkspaceTrustService;
  readonly coordinator: QingluanSessionCoordinator;
  readonly mcpService: McpService;
  readonly promptService: PromptService;
  readonly resourceCatalog: ResourceCatalogService;
  readonly resourceService: ResourceService;
}

function registerApiRoutes(app: FastifyInstance, deps: ApiRouteDeps): void {
  registerSettingsRoutes(app, {
    config: deps.config,
    settingsStore: deps.settingsStore,
    providerService: deps.providerService,
    isBusyWithProvider: (id) => deps.coordinator.isBusyWithProvider(id),
    getActiveTaskCount: () => deps.coordinator.getActiveTaskCount(),
  });
  registerAutoApprovalRoutes(app, deps.autoApprovalStore);
  registerAdvancedSettingsRoutes(app, {
    settingsStore: deps.settingsStore,
    onAdvancedChanged: () => deps.coordinator.notifyPromptsChanged(),
  });
  registerWorkspaceRoutes(app, {
    workspaceStore: deps.workspaceStore,
    isWorkspaceBusy: (id) => deps.coordinator.isWorkspaceBusy(id),
    trustService: deps.trustService,
    getResourcePolicy: () =>
      deps.settingsStore.getSnapshot().projectResourcePolicy,
    onWorkspaceTrustChanged: (id) => deps.coordinator.reloadWorkspaceTrust(id),
  });
  registerFileRoutes(app, deps.workspaceStore);
  registerGitRoutes(app, {
    workspaceStore: deps.workspaceStore,
    getTurnBaseline: (sessionId) => deps.coordinator.getTurnBaseline(sessionId),
  });
  registerSessionRoutes(app, deps.coordinator);
  registerAssistantRoutes(app, {
    assistantStore: deps.assistantStore,
    resourceCatalog: deps.resourceCatalog,
    coordinator: deps.coordinator,
  });
  registerMultiAgentRoutes(app, {
    pipelineStore: deps.pipelineStore,
    sessionStore: deps.sessionStore,
    settingsStore: deps.settingsStore,
    autoApprovalStore: deps.autoApprovalStore,
    trustService: deps.trustService,
    orchestrator: deps.coordinator.orchestrator,
  });
  registerResourceRoutes(app, {
    catalog: deps.resourceCatalog,
    service: deps.resourceService,
    coordinator: deps.coordinator,
  });
  registerSkillEditorRoutes(app, {
    config: deps.config,
    catalog: deps.resourceCatalog,
    onSkillsChanged: () => deps.coordinator.notifyPromptsChanged(),
  });
  registerMcpRoutes(app, {
    mcpService: deps.mcpService,
    onMcpChanged: () => deps.coordinator.notifyPromptsChanged(),
  });
  registerPromptRoutes(app, {
    promptService: deps.promptService,
    onPromptsChanged: () => deps.coordinator.notifyPromptsChanged(),
  });
  registerCommandCatalogRoutes(app, {
    config: deps.config,
    assistantStore: deps.assistantStore,
    workspaceStore: deps.workspaceStore,
    trustService: deps.trustService,
    getSessionSkills: (sessionId) =>
      deps.coordinator.getSessionSkills(sessionId),
    listPromptTemplates: (workspaceId) =>
      deps.promptService.listTemplates(workspaceId),
  });
}

export async function buildRuntimeServer(
  config: RuntimeConfig,
  options?: { onShutdownRequest?: () => void },
): Promise<RuntimeServerContext> {
  await ensureRuntimeDirs(config);
  const db = openRuntimeDatabase(config.dbPath);
  const workspaceStore = new WorkspaceStore(db);
  const sessionStore = new SessionStore(db);
  const settingsStore = new SettingsStore(db);
  applyProxyEnvironment(loadAdvancedSettings(settingsStore).httpProxy);
  const autoApprovalStore = new AutoApprovalRuleStore(db);
  const assistantStore = new AssistantStore(db);
  const pipelineStore = new PipelineStore(db);
  const providerService = await ProviderService.create(config, settingsStore);
  const trustService = new WorkspaceTrustService(config.agentDir);
  const wsHub = new WsHub();
  const coordinator = new QingluanSessionCoordinator(
    config,
    workspaceStore,
    sessionStore,
    settingsStore,
    assistantStore,
    providerService,
    trustService,
    wsHub,
    pipelineStore,
    autoApprovalStore,
  );
  const mcpService = new McpService(
    config,
    workspaceStore,
    trustService,
    settingsStore,
  );
  const promptService = new PromptService(
    config,
    workspaceStore,
    assistantStore,
    trustService,
  );
  const resourceCatalog = new ResourceCatalogService(
    config,
    workspaceStore,
    trustService,
    assistantStore,
  );
  const resourceService = new ResourceService(
    config,
    workspaceStore,
    trustService,
    assistantStore,
  );
  const app = Fastify({
    bodyLimit: MAX_HTTP_BODY_BYTES,
    ajv: { customOptions: { coerceTypes: false } },
    logger: {
      level: process.env.QINGLUAN_LOG_LEVEL ?? 'info',
      stream: process.stderr,
    },
  });

  await app.register(fastifyWebsocket);
  registerCoreMiddleware(app, config.token);
  registerSystemRoutes(
    app,
    config,
    wsHub,
    coordinator,
    options?.onShutdownRequest,
  );
  registerApiRoutes(app, {
    config,
    settingsStore,
    autoApprovalStore,
    workspaceStore,
    sessionStore,
    assistantStore,
    pipelineStore,
    providerService,
    trustService,
    coordinator,
    mcpService,
    promptService,
    resourceCatalog,
    resourceService,
  });

  let closed = false;
  async function close(): Promise<void> {
    if (closed) return;
    closed = true;
    wsHub.closeAll();
    await coordinator.disposeAll();
    await app.close();
    db.close();
  }

  return { app, coordinator, providerService, wsHub, close };
}
