import type { FastifyInstance } from 'fastify';

import {
  FORBIDDEN_COMMAND_PATTERNS,
  isPatternForbidden,
} from '../agent/auto-approval.js';
import type {
  AutoApprovalRuleKind,
  AutoApprovalRuleStore,
} from '../database/auto-approval-store.js';
import { ServiceError } from './provider-service.js';

const createRuleBodySchema = {
  type: 'object',
  required: ['pattern'],
  properties: {
    pattern: { type: 'string', minLength: 1, maxLength: 200 },
    kind: { enum: ['command_prefix', 'tool_name'] },
  },
} as const;

const updateRuleBodySchema = {
  type: 'object',
  properties: {
    pattern: { type: 'string', minLength: 1, maxLength: 200 },
    enabled: { type: 'boolean' },
  },
} as const;

export function registerAutoApprovalRoutes(
  app: FastifyInstance,
  store: AutoApprovalRuleStore,
): void {
  app.get('/api/auto-approval/rules', async () => ({
    rules: store.listAll(),
    redlines: FORBIDDEN_COMMAND_PATTERNS.map((item) => ({
      id: item.id,
      label: item.label,
    })),
  }));

  app.post<{ Body: { pattern: string; kind?: AutoApprovalRuleKind } }>(
    '/api/auto-approval/rules',
    { schema: { body: createRuleBodySchema } },
    async (request, reply) => {
      const kind: AutoApprovalRuleKind = request.body.kind ?? 'command_prefix';
      const error = isPatternForbidden(request.body.pattern, kind);
      if (error) {
        throw new ServiceError(400, 'invalid_auto_approval_rule', error);
      }
      const rule = store.upsertEnabled(request.body.pattern, kind);
      return reply.code(201).send({ rule });
    },
  );

  app.patch<{
    Params: { id: string };
    Body: { pattern?: string; enabled?: boolean };
  }>(
    '/api/auto-approval/rules/:id',
    { schema: { body: updateRuleBodySchema } },
    async (request) => {
      const current = store.getById(request.params.id);
      if (!current) {
        throw new ServiceError(
          404,
          'rule_not_found',
          '未找到指定的自动审批规则',
        );
      }
      if (request.body.pattern !== undefined) {
        const error = isPatternForbidden(request.body.pattern, current.kind);
        if (error) {
          throw new ServiceError(400, 'invalid_auto_approval_rule', error);
        }
      }
      const rule = store.update(request.params.id, request.body);
      return { rule };
    },
  );

  app.delete<{ Params: { id: string } }>(
    '/api/auto-approval/rules/:id',
    async (request, reply) => {
      if (!store.delete(request.params.id)) {
        throw new ServiceError(
          404,
          'rule_not_found',
          '未找到指定的自动审批规则',
        );
      }
      return reply.code(204).send();
    },
  );
}
