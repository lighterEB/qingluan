import type { FastifyInstance } from 'fastify';

import type { AutoApprovalRuleStore } from '../database/auto-approval-store.js';
import type {
  PipelineInput,
  PipelineStore,
} from '../database/pipeline-store.js';
import type { SessionStore } from '../database/session-store.js';
import {
  SETTINGS_KEYS,
  type SettingsStore,
} from '../database/settings-store.js';
import { parseApprovalPolicy } from '../settings/approval-policy.js';
import { ServiceError } from '../settings/provider-service.js';
import type { WorkspaceTrustService } from '../workspace/trust-service.js';
import type { SubagentOrchestrator } from './subagent-orchestrator.js';

export interface MultiAgentRouteDeps {
  readonly pipelineStore: PipelineStore;
  readonly sessionStore: SessionStore;
  readonly settingsStore: SettingsStore;
  readonly autoApprovalStore: AutoApprovalRuleStore;
  readonly trustService: WorkspaceTrustService;
  readonly orchestrator: SubagentOrchestrator;
}

const pipelineStepSchema = {
  type: 'object',
  required: ['roleId', 'promptTemplate'],
  properties: {
    roleId: { type: 'string' },
    label: { type: 'string' },
    promptTemplate: { type: 'string' },
    parallelGroup: { type: 'string' },
  },
} as const;

const createPipelineSchema = {
  type: 'object',
  required: ['name', 'steps'],
  properties: {
    name: { type: 'string' },
    description: { type: 'string' },
    steps: { type: 'array', items: pipelineStepSchema, minItems: 1 },
  },
} as const;

const patchPipelineSchema = {
  type: 'object',
  properties: {
    name: { type: 'string' },
    description: { type: 'string' },
    steps: { type: 'array', items: pipelineStepSchema, minItems: 1 },
  },
} as const;

const runPipelineSchema = {
  type: 'object',
  required: ['input'],
  properties: { input: { type: 'string' } },
} as const;

const spawnSubagentSchema = {
  type: 'object',
  required: ['roleId', 'task'],
  properties: {
    roleId: { type: 'string' },
    task: { type: 'string' },
    context: { type: 'string' },
  },
} as const;

function registerPipelineCrudRoutes(
  app: FastifyInstance,
  deps: MultiAgentRouteDeps,
): void {
  app.get('/api/pipelines', async () => ({
    pipelines: deps.pipelineStore.list(),
  }));
  app.post<{ Body: PipelineInput }>(
    '/api/pipelines',
    { schema: { body: createPipelineSchema } },
    async (request, reply) => {
      deps.orchestrator.assertPipelineRoles(request.body.steps);
      return reply
        .code(201)
        .send({ pipeline: deps.pipelineStore.create(request.body) });
    },
  );
  app.patch<{ Params: { id: string }; Body: Partial<PipelineInput> }>(
    '/api/pipelines/:id',
    { schema: { body: patchPipelineSchema } },
    async (request) => {
      const current = deps.pipelineStore.getOrThrow(request.params.id);
      deps.orchestrator.assertPipelineRoles(
        request.body.steps ?? current.steps,
      );
      return {
        pipeline: deps.pipelineStore.update(request.params.id, request.body),
      };
    },
  );
  app.delete<{ Params: { id: string } }>(
    '/api/pipelines/:id',
    async (request, reply) => {
      deps.pipelineStore.delete(request.params.id);
      return reply.code(204).send();
    },
  );
}

function registerSessionSubagentRoutes(
  app: FastifyInstance,
  deps: MultiAgentRouteDeps,
): void {
  const resolveSession = (id: string) => {
    const session = deps.sessionStore.getById(id);
    if (!session) {
      throw new ServiceError(404, 'session_not_found', '未找到指定会话');
    }
    const isWorkspaceSession = session.workspaceId !== null;
    return {
      session,
      isWorkspaceSession,
      isProjectTrusted:
        isWorkspaceSession && deps.trustService.isPathTrusted(session.cwd),
      getPolicy: () =>
        session.approvalPolicy ??
        parseApprovalPolicy(
          deps.settingsStore.getJson(SETTINGS_KEYS.approvalPolicy, 'always'),
        ),
    };
  };

  app.get<{ Params: { id: string } }>(
    '/api/sessions/:id/subagents',
    async (request) => {
      const { session } = resolveSession(request.params.id);
      return { runs: deps.orchestrator.listForSession(session.id) };
    },
  );

  app.post<{
    Params: { id: string };
    Body: { roleId: string; task: string; context?: string };
  }>(
    '/api/sessions/:id/subagents',
    { schema: { body: spawnSubagentSchema } },
    async (request) => {
      const ctx = resolveSession(request.params.id);
      const run = await deps.orchestrator.runSubagent({
        parentSessionId: ctx.session.id,
        cwd: ctx.session.cwd,
        isWorkspaceSession: ctx.isWorkspaceSession,
        isProjectTrusted: ctx.isProjectTrusted,
        roleId: request.body.roleId,
        task: request.body.task,
        context: request.body.context,
        depth: 1,
        getPolicy: ctx.getPolicy,
        listAutoApprovalRules: () => deps.autoApprovalStore.listEnabled(),
      });
      return { run };
    },
  );

  app.post<{ Params: { id: string; runId: string } }>(
    '/api/sessions/:id/subagents/:runId/cancel',
    async (request) => ({
      cancelled: deps.orchestrator.cancelRun(
        request.params.id,
        request.params.runId,
      ),
    }),
  );

  app.post<{
    Params: { id: string; pipelineId: string };
    Body: { input: string };
  }>(
    '/api/sessions/:id/pipelines/:pipelineId/run',
    { schema: { body: runPipelineSchema } },
    async (request) => {
      const ctx = resolveSession(request.params.id);
      const pipeline = deps.pipelineStore.getOrThrow(request.params.pipelineId);
      return deps.orchestrator.runPipeline({
        pipeline,
        input: request.body.input,
        parentSessionId: ctx.session.id,
        cwd: ctx.session.cwd,
        isWorkspaceSession: ctx.isWorkspaceSession,
        isProjectTrusted: ctx.isProjectTrusted,
        getPolicy: ctx.getPolicy,
        listAutoApprovalRules: () => deps.autoApprovalStore.listEnabled(),
      });
    },
  );
}

export function registerMultiAgentRoutes(
  app: FastifyInstance,
  deps: MultiAgentRouteDeps,
): void {
  registerPipelineCrudRoutes(app, deps);
  registerSessionSubagentRoutes(app, deps);
}
