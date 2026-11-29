import type { FastifyInstance } from 'fastify';

import type { AssistantStore } from '../database/assistant-store.js';
import type { ThinkingLevelSetting } from '../database/settings-store.js';
import type { ResourceCatalogService } from '../resources/resource-catalog.js';

interface AssistantBody {
  name: string;
  description?: string;
  icon?: string;
  systemPrompt?: string;
  modelProvider?: string | null;
  modelId?: string | null;
  thinkingLevel?: ThinkingLevelSetting | null;
  skillIds?: string[];
}

const assistantBodySchema = {
  type: 'object',
  required: ['name'],
  properties: {
    name: { type: 'string' },
    description: { type: 'string' },
    icon: { type: 'string' },
    systemPrompt: { type: 'string' },
    modelProvider: { anyOf: [{ type: 'string' }, { type: 'null' }] },
    modelId: { anyOf: [{ type: 'string' }, { type: 'null' }] },
    thinkingLevel: { anyOf: [{ type: 'string' }, { type: 'null' }] },
    skillIds: { type: 'array', items: { type: 'string' } },
  },
} as const;

const assistantPatchSchema = {
  type: 'object',
  properties: {
    name: { type: 'string' },
    description: { type: 'string' },
    icon: { type: 'string' },
    systemPrompt: { type: 'string' },
    modelProvider: { anyOf: [{ type: 'string' }, { type: 'null' }] },
    modelId: { anyOf: [{ type: 'string' }, { type: 'null' }] },
    thinkingLevel: { anyOf: [{ type: 'string' }, { type: 'null' }] },
    skillIds: { type: 'array', items: { type: 'string' } },
  },
} as const;

export function registerAssistantRoutes(
  app: FastifyInstance,
  deps: {
    assistantStore: AssistantStore;
    resourceCatalog: ResourceCatalogService;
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
      deps.assistantStore.delete(request.params.id);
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
