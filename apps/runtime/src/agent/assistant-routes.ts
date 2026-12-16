import type { FastifyInstance } from 'fastify';
import type { QingluanSessionCoordinator } from './session-manager.js';

import type { AssistantStore } from '../database/assistant-store.js';
import type { ThinkingLevelSetting } from '../database/settings-store.js';
import type { ResourceCatalogService } from '../resources/resource-catalog.js';
import {
  nullableStringSchema,
  nullableThinkingLevelSchema,
} from '../request-schemas.js';

interface AssistantBody {
  name: string;
  description?: string;
  icon?: string;
  systemPrompt?: string;
  modelProvider?: string | null;
  modelId?: string | null;
  thinkingLevel?: ThinkingLevelSetting | null;
  skillIds?: string[] | null;
  allowedTools?: string[] | null;
  mcpServers?: string[] | null;
  canBePrimary?: boolean;
  canBeDelegated?: boolean;
  maxConcurrency?: number;
  maxCostUsd?: number | null;
  roleCategory?: string;
}

const nullableStringArraySchema = {
  anyOf: [{ type: 'array', items: { type: 'string' } }, { type: 'null' }],
} as const;

const assistantPatchProperties = {
  name: { type: 'string' },
  description: { type: 'string' },
  icon: { type: 'string' },
  systemPrompt: { type: 'string' },
  modelProvider: nullableStringSchema,
  modelId: nullableStringSchema,
  thinkingLevel: nullableThinkingLevelSchema,
  skillIds: nullableStringArraySchema,
  allowedTools: nullableStringArraySchema,
  mcpServers: nullableStringArraySchema,
  canBePrimary: { type: 'boolean' },
  canBeDelegated: { type: 'boolean' },
  maxConcurrency: { type: 'integer', minimum: 1, maximum: 8 },
  maxCostUsd: { anyOf: [{ type: 'number', minimum: 0 }, { type: 'null' }] },
  roleCategory: { type: 'string' },
} as const;

const assistantBodySchema = {
  type: 'object',
  required: ['name'],
  properties: assistantPatchProperties,
} as const;

const assistantPatchSchema = {
  type: 'object',
  properties: assistantPatchProperties,
} as const;

export function registerAssistantRoutes(
  app: FastifyInstance,
  deps: {
    assistantStore: AssistantStore;
    resourceCatalog: ResourceCatalogService;
    coordinator: QingluanSessionCoordinator;
  },
): void {
  app.get('/api/assistants', async () => ({
    assistants: deps.assistantStore.list(),
  }));

  app.post<{ Body: AssistantBody }>(
    '/api/assistants',
    { schema: { body: assistantBodySchema } },
    async (request, reply) => {
      const assistant = deps.assistantStore.create(request.body);
      return reply.code(201).send({ assistant });
    },
  );

  app.patch<{ Params: { id: string }; Body: Partial<AssistantBody> }>(
    '/api/assistants/:id',
    { schema: { body: assistantPatchSchema } },
    async (request) => {
      const assistant = deps.assistantStore.update(
        request.params.id,
        request.body,
      );
      deps.coordinator.notifyAssistantChanged(request.params.id);
      return { assistant };
    },
  );

  app.post<{ Params: { id: string } }>(
    '/api/assistants/:id/duplicate',
    async (request, reply) => {
      const assistant = deps.assistantStore.duplicate(request.params.id);
      return reply.code(201).send({ assistant });
    },
  );

  app.delete<{ Params: { id: string } }>(
    '/api/assistants/:id',
    async (request, reply) => {
      deps.coordinator.deleteAssistant(request.params.id);
      return reply.code(204).send();
    },
  );

  app.get<{ Querystring: { workspaceId?: string } }>(
    '/api/assistants/resources',
    async (request) => ({
      resources: await deps.resourceCatalog.listSkillCandidates(
        request.query.workspaceId,
      ),
    }),
  );
}
