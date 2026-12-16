import type { FastifyInstance } from 'fastify';

import type { McpService } from './mcp-service.js';

export interface McpRouteDeps {
  readonly mcpService: McpService;
  readonly onMcpChanged: () => Promise<void>;
}

const upsertServerBodySchema = {
  type: 'object',
  required: ['config'],
  properties: {
    scope: { enum: ['user', 'workspace'] },
    workspaceId: { type: 'string' },
    config: { type: 'object' },
  },
} as const;

const importJsonBodySchema = {
  type: 'object',
  required: ['rawJson'],
  properties: {
    rawJson: { type: 'string', minLength: 2 },
    scope: { enum: ['user', 'workspace'] },
    workspaceId: { type: 'string' },
  },
} as const;

const updateMcpSettingsSchema = {
  type: 'object',
  properties: {
    autoEnableCodemode: { type: 'boolean' },
    codemodeMode: { enum: ['on', 'only'] },
    codemodeInlineBudget: { type: 'integer', minimum: 0, maximum: 65536 },
  },
} as const;

export function registerMcpRoutes(
  app: FastifyInstance,
  deps: McpRouteDeps,
): void {
  app.get<{ Querystring: { workspaceId?: string } }>(
    '/api/mcp/servers',
    async (request) =>
      deps.mcpService.list(request.query.workspaceId?.trim() || undefined),
  );

  app.put<{
    Params: { name: string };
    Body: {
      scope?: 'user' | 'workspace';
      workspaceId?: string;
      config: Record<string, unknown>;
    };
  }>(
    '/api/mcp/servers/:name',
    { schema: { body: upsertServerBodySchema } },
    async (request) => {
      const server = await deps.mcpService.upsertServer({
        name: request.params.name,
        scope: request.body.scope ?? 'user',
        workspaceId: request.body.workspaceId,
        config: request.body.config,
      });
      await deps.onMcpChanged();
      return { server };
    },
  );

  app.delete<{
    Params: { name: string };
    Querystring: { scope?: 'user' | 'workspace'; workspaceId?: string };
  }>('/api/mcp/servers/:name', async (request, reply) => {
    await deps.mcpService.deleteServer({
      name: request.params.name,
      scope: request.query.scope ?? 'user',
      workspaceId: request.query.workspaceId,
    });
    await deps.onMcpChanged();
    return reply.code(204).send();
  });

  app.post<{
    Body: {
      rawJson: string;
      scope?: 'user' | 'workspace';
      workspaceId?: string;
    };
  }>(
    '/api/mcp/import',
    { schema: { body: importJsonBodySchema } },
    async (request) => {
      const result = await deps.mcpService.importJson({
        rawJson: request.body.rawJson,
        scope: request.body.scope ?? 'user',
        workspaceId: request.body.workspaceId,
      });
      await deps.onMcpChanged();
      return result;
    },
  );

  app.post<{
    Params: { name: string };
    Body?: { workspaceId?: string };
  }>('/api/mcp/servers/:name/probe', async (request) => ({
    result: await deps.mcpService.probeServer(
      request.params.name,
      request.body?.workspaceId,
    ),
  }));

  app.patch<{
    Body: {
      autoEnableCodemode?: boolean;
      codemodeMode?: 'on' | 'only';
      codemodeInlineBudget?: number;
    };
  }>(
    '/api/mcp/settings',
    { schema: { body: updateMcpSettingsSchema } },
    async (request) => {
      const settings = await deps.mcpService.updateSettings(request.body);
      await deps.onMcpChanged();
      return { settings };
    },
  );
}
