import type { FastifyInstance } from 'fastify';

import type { QingluanSessionCoordinator } from '../agent/session-manager.js';
import type { ResourceCatalogService } from './resource-catalog.js';
import type {
  InstallResourceInput,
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
    path: { type: 'string' },
    enabled: { type: 'boolean' },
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
    async (request) => ({
      resources: await deps.catalog.list(request.query.workspaceId),
    }),
  );

  app.post<{ Body: InstallResourceInput }>(
    '/api/resources/install',
    { schema: { body: sourceSchema } },
    async (request) => {
      await deps.service.install(request.body);
      return { installed: true };
    },
  );

  app.post<{ Body: InstallResourceInput }>(
    '/api/resources/remove',
    { schema: { body: sourceSchema } },
    async (request) => {
      await deps.service.remove(request.body);
      return { removed: true };
    },
  );

  app.post<{ Body: ToggleResourceInput }>(
    '/api/resources/toggle',
    { schema: { body: toggleSchema } },
    async (request) => {
      await deps.service.toggle(request.body);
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
