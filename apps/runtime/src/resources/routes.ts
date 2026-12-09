import type { FastifyInstance } from 'fastify';
import { ServiceError } from '../settings/provider-service.js';

import type { QingluanSessionCoordinator } from '../agent/session-manager.js';
import type { ResourceCatalogService } from './resource-catalog.js';
import type {
  InstallResourceInput,
  LocalResourceInput,
  ResourceService,
  ToggleResourceInput,
} from './resource-service.js';

const sourceSchema = {
  type: 'object',
  required: ['source', 'scope'],
  properties: {
    source: { type: 'string' },
    scope: { enum: ['user', 'workspace'] },
    workspaceId: { type: 'string' },
    local: { type: 'boolean' },
  },
} as const;

const toggleSchema = {
  type: 'object',
  required: ['kind', 'path', 'enabled', 'scope'],
  properties: {
    kind: { enum: ['skill', 'extension'] },
    source: { type: 'string' },
    path: { type: 'string' },
    enabled: { type: 'boolean' },
    scope: { enum: ['user', 'workspace'] },
    workspaceId: { type: 'string' },
  },
} as const;

const localResourceSchema = {
  type: 'object',
  required: ['kind', 'path', 'scope'],
  properties: {
    kind: { enum: ['skill', 'extension'] },
    path: { type: 'string' },
    scope: { enum: ['user', 'workspace'] },
    workspaceId: { type: 'string' },
  },
} as const;

export function registerResourceRoutes(
  app: FastifyInstance,
  deps: {
    catalog: ResourceCatalogService;
    service: ResourceService;
    coordinator: QingluanSessionCoordinator;
  },
): void {
  app.get<{ Querystring: { workspaceId?: string } }>(
    '/api/resources',
    async (request) => {
      deps.coordinator.assertResourcesAvailable();
      return { resources: await deps.catalog.list(request.query.workspaceId) };
    },
  );

  app.post<{ Body: InstallResourceInput }>(
    '/api/resources/install',
    { schema: { body: sourceSchema } },
    async (request) => {
      const { scope, workspaceId } = request.body;
      if (scope === 'workspace' && !workspaceId) {
        throw new ServiceError(400, 'workspace_required', '请先选择工作区');
      }
      await deps.coordinator.changeInstalledPackages(
        scope === 'workspace' ? workspaceId : undefined,
        () => deps.service.install(request.body),
      );
      return { installed: true };
    },
  );

  app.post<{ Body: InstallResourceInput }>(
    '/api/resources/remove',
    { schema: { body: sourceSchema } },
    async (request) => {
      const { scope, workspaceId } = request.body;
      if (scope === 'workspace' && !workspaceId) {
        throw new ServiceError(400, 'workspace_required', '请先选择工作区');
      }
      const affected = await deps.coordinator.changeInstalledPackages(
        scope === 'workspace' ? workspaceId : undefined,
        () => deps.service.remove(request.body),
      );
      for (const id of affected) deps.coordinator.notifyAssistantChanged(id);
      return { removed: true, affectedAssistantIds: affected };
    },
  );

  registerLocalResourceRoutes(app, deps);

  app.post<{ Body: ToggleResourceInput }>(
    '/api/resources/toggle',
    { schema: { body: toggleSchema } },
    async (request) => {
      await deps.coordinator.saveResourceConfiguration(() =>
        deps.service.toggle(request.body),
      );
      return { updated: true };
    },
  );

  app.post('/api/resources/reload', async () => {
    const active = deps.coordinator.getActiveTaskCount();
    if (active > 0) {
      return {
        reloaded: false,
        reason: 'busy',
        activeTasks: active,
      };
    }
    await deps.coordinator.reloadResources();
    return { reloaded: true, activeTasks: 0 };
  });
}

function registerLocalResourceRoutes(
  app: FastifyInstance,
  deps: { service: ResourceService; coordinator: QingluanSessionCoordinator },
): void {
  app.post<{ Body: LocalResourceInput }>(
    '/api/resources/import-file',
    { schema: { body: localResourceSchema } },
    async (request) => {
      const { scope, workspaceId } = request.body;
      if (scope === 'workspace' && !workspaceId)
        throw new ServiceError(400, 'workspace_required', '请先选择工作区');
      await deps.coordinator.changeInstalledPackages(
        scope === 'workspace' ? workspaceId : undefined,
        () => deps.service.importLocal(request.body),
      );
      return { imported: true };
    },
  );

  app.post<{ Body: LocalResourceInput }>(
    '/api/resources/remove-file',
    { schema: { body: localResourceSchema } },
    async (request) => {
      const { scope, workspaceId } = request.body;
      if (scope === 'workspace' && !workspaceId)
        throw new ServiceError(400, 'workspace_required', '请先选择工作区');
      const affected = await deps.coordinator.changeInstalledPackages(
        scope === 'workspace' ? workspaceId : undefined,
        () => deps.service.removeLocal(request.body),
      );
      for (const id of affected) deps.coordinator.notifyAssistantChanged(id);
      return { removed: true, affectedAssistantIds: affected };
    },
  );
}
