import type { FastifyInstance } from 'fastify';

import type { PromptService } from './prompt-service.js';

export interface PromptRouteDeps {
  readonly promptService: PromptService;
  readonly onPromptsChanged: () => Promise<void>;
}

const updateGlobalPromptsSchema = {
  type: 'object',
  properties: {
    appendSystem: { type: 'string' },
    systemOverride: { type: 'string' },
    personalRules: { type: 'string' },
  },
} as const;

const createTemplateSchema = {
  type: 'object',
  required: ['name', 'content'],
  properties: {
    name: { type: 'string', minLength: 1, maxLength: 64 },
    description: { type: 'string', maxLength: 240 },
    argumentHint: { type: 'string', maxLength: 120 },
    content: { type: 'string' },
  },
} as const;

const updateTemplateSchema = {
  type: 'object',
  required: ['content'],
  properties: {
    description: { type: 'string', maxLength: 240 },
    argumentHint: { type: 'string', maxLength: 120 },
    content: { type: 'string' },
  },
} as const;

export function registerPromptRoutes(
  app: FastifyInstance,
  deps: PromptRouteDeps,
): void {
  app.get('/api/prompts/global', async () => ({
    global: await deps.promptService.getGlobalPrompts(),
  }));

  app.put<{
    Body: {
      appendSystem?: string;
      systemOverride?: string;
      personalRules?: string;
    };
  }>(
    '/api/prompts/global',
    { schema: { body: updateGlobalPromptsSchema } },
    async (request) => {
      const global = await deps.promptService.updateGlobalPrompts(request.body);
      await deps.onPromptsChanged();
      return { global };
    },
  );

  app.get<{
    Querystring: { workspaceId?: string; assistantId?: string };
  }>('/api/prompts/preview', async (request) => ({
    preview: await deps.promptService.buildPreview({
      workspaceId: request.query.workspaceId?.trim() || undefined,
      assistantId: request.query.assistantId?.trim() || undefined,
    }),
  }));

  app.get<{ Querystring: { workspaceId?: string } }>(
    '/api/prompts/templates',
    async (request) => ({
      templates: await deps.promptService.listTemplates(
        request.query.workspaceId?.trim() || undefined,
      ),
    }),
  );

  app.post<{
    Body: {
      name: string;
      description?: string;
      argumentHint?: string;
      content: string;
    };
  }>(
    '/api/prompts/templates',
    { schema: { body: createTemplateSchema } },
    async (request, reply) => {
      const template = await deps.promptService.saveTemplate(request.body);
      await deps.onPromptsChanged();
      return reply.code(201).send({ template });
    },
  );

  app.put<{
    Params: { name: string };
    Body: { description?: string; argumentHint?: string; content: string };
  }>(
    '/api/prompts/templates/:name',
    { schema: { body: updateTemplateSchema } },
    async (request) => {
      const template = await deps.promptService.saveTemplate({
        name: request.params.name,
        ...request.body,
        mustExist: true,
      });
      await deps.onPromptsChanged();
      return { template };
    },
  );

  app.delete<{ Params: { name: string } }>(
    '/api/prompts/templates/:name',
    async (request, reply) => {
      await deps.promptService.deleteTemplate(request.params.name);
      await deps.onPromptsChanged();
      return reply.code(204).send();
    },
  );
}
