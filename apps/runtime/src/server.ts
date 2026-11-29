import fastifyWebsocket from '@fastify/websocket';
import Fastify from 'fastify';
import type { FastifyInstance } from 'fastify';

import { registerSessionRoutes } from './agent/routes.js';
import { registerAssistantRoutes } from './agent/assistant-routes.js';
import { registerCommandCatalogRoutes } from './agent/command-catalog.js';
import { ResourceCatalogService } from './resources/resource-catalog.js';
import { ResourceService } from './resources/resource-service.js';
import { registerResourceRoutes } from './resources/routes.js';
import { AssistantStore } from './database/assistant-store.js';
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
import { ProviderService } from './settings/provider-service.js';
import { registerSettingsRoutes } from './settings/routes.js';
import { WsHub } from './transport/ws-hub.js';
import { registerWorkspaceRoutes } from './workspace/routes.js';
import { WorkspaceTrustService } from './workspace/trust-service.js';

export interface RuntimeServerContext {
  readonly app: FastifyInstance;
  readonly coordinator: QingluanSessionCoordinator;
  readonly providerService: ProviderService;
  readonly wsHub: WsHub;
  close(): Promise<void>;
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
  const assistantStore = new AssistantStore(db);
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
  );
  const resourceCatalog = new ResourceCatalogService(
    config,
    workspaceStore,
    trustService,
  );
  const resourceService = new ResourceService(config, workspaceStore);

  const app = Fastify({
    bodyLimit: 32 * 1024 * 1024,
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

  registerSettingsRoutes(app, {
    config,
    settingsStore,
    providerService,
    isBusyWithProvider: (id) => coordinator.isBusyWithProvider(id),
    getActiveTaskCount: () => coordinator.getActiveTaskCount(),
  });
  registerWorkspaceRoutes(app, {
    workspaceStore,
    isWorkspaceBusy: (id) => coordinator.isWorkspaceBusy(id),
    trustService,
    getResourcePolicy: () => settingsStore.getSnapshot().projectResourcePolicy,
    onWorkspaceTrustChanged: (id) => coordinator.reloadWorkspaceTrust(id),
  });
  registerFileRoutes(app, workspaceStore);
  registerGitRoutes(app, {
    workspaceStore,
    getTurnBaseline: (sessionId) => coordinator.getTurnBaseline(sessionId),
  });
  registerSessionRoutes(app, coordinator);
  registerAssistantRoutes(app, { assistantStore, resourceCatalog });
  registerResourceRoutes(app, {
    catalog: resourceCatalog,
    service: resourceService,
    coordinator,
  });
  registerCommandCatalogRoutes(app, {
    config,
    workspaceStore,
    trustService,
    getSessionSkills: (sessionId) => coordinator.getSessionSkills(sessionId),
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
