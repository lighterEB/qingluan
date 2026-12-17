import type { FastifyInstance } from 'fastify';

import type {
  ApprovalPolicy,
  ThinkingLevelSetting,
} from '../database/settings-store.js';
import type { IncomingAttachment } from './message-attachments.js';
import type { QingluanSessionCoordinator } from './session-manager.js';
import {
  compactSessionBodySchema,
  continueInWorkspaceBodySchema,
  forkSessionBodySchema,
  queueMessageBodySchema,
  resolveApprovalBodySchema,
  sendMessageBodySchema,
  submitSessionBodySchema,
  updateSessionBodySchema,
} from './request-schemas.js';
import { parseApprovalPolicy } from '../settings/approval-policy.js';
import { ServiceError } from '../settings/provider-service.js';

function parseOptionalApprovalPolicy(
  value: unknown,
): ApprovalPolicy | null | undefined {
  if (value === undefined) return undefined;
  if (value === null) return null;
  return parseApprovalPolicy(value);
}

function registerSessionCrudRoutes(
  app: FastifyInstance,
  coordinator: QingluanSessionCoordinator,
): void {
  app.get('/api/sessions', async () => ({
    sessions: await coordinator.queries.listSessions(),
  }));

  app.get('/api/sessions/diagnostics', async () => ({
    diagnostics: await coordinator.getSessionStorageDiagnostics(),
  }));

  app.post<{
    Body: {
      text: string;
      workspaceId?: string | null;
      assistantId?: string | null;
      modelProvider?: string | null;
      modelId?: string | null;
      thinkingLevel?: ThinkingLevelSetting | null;
      approvalPolicy?: ApprovalPolicy | null;
      attachments?: IncomingAttachment[];
      fileRefs?: string[];
    };
  }>(
    '/api/sessions/submit',
    { schema: { body: submitSessionBodySchema } },
    async (request, reply) => {
      const detail = await coordinator.submitNewSession({
        ...request.body,
        approvalPolicy: parseOptionalApprovalPolicy(
          request.body.approvalPolicy,
        ),
      });
      return reply.code(201).send(detail);
    },
  );

  app.get<{ Params: { id: string } }>('/api/sessions/:id', async (request) =>
    coordinator.queries.getSessionDetail(request.params.id),
  );

  app.patch<{
    Params: { id: string };
    Body: {
      title?: string;
      archived?: boolean;
      assistantId?: string | null;
      approvalPolicy?: ApprovalPolicy | null;
    };
  }>(
    '/api/sessions/:id',
    { schema: { body: updateSessionBodySchema } },
    async (request) => {
      const { title, archived, assistantId } = request.body;
      const approvalPolicy =
        request.body.approvalPolicy === undefined
          ? undefined
          : parseApprovalPolicy(request.body.approvalPolicy);
      const session = coordinator.patchSession(request.params.id, {
        ...(title !== undefined ? { title } : {}),
        ...(archived !== undefined ? { archived } : {}),
        ...(approvalPolicy !== undefined ? { approvalPolicy } : {}),
        ...(assistantId !== undefined ? { assistantId } : {}),
      });
      return { session };
    },
  );

  registerSessionDeleteRoute(app, coordinator);
}

function registerSessionDeleteRoute(
  app: FastifyInstance,
  coordinator: QingluanSessionCoordinator,
): void {
  app.delete<{
    Params: { id: string };
    Querystring: { archivedOnly?: 'true' | 'false' };
  }>(
    '/api/sessions/:id',
    {
      schema: {
        querystring: {
          type: 'object',
          properties: {
            archivedOnly: { type: 'string', enum: ['true', 'false'] },
          },
          additionalProperties: false,
        },
      },
    },
    async (request, reply) => {
      await coordinator.deleteSession(
        request.params.id,
        request.query.archivedOnly === 'true',
      );
      return reply.code(204).send();
    },
  );
}

function registerSessionActionRoutes(
  app: FastifyInstance,
  coordinator: QingluanSessionCoordinator,
): void {
  app.post<{
    Params: { id: string };
    Body: {
      text: string;
      modelProvider?: string | null;
      modelId?: string | null;
      thinkingLevel?: ThinkingLevelSetting | null;
      approvalPolicy?: ApprovalPolicy | null;
      attachments?: IncomingAttachment[];
      fileRefs?: string[];
    };
  }>(
    '/api/sessions/:id/messages',
    { schema: { body: sendMessageBodySchema } },
    async (request, reply) => {
      await coordinator.sendMessage(request.params.id, {
        ...request.body,
        approvalPolicy: parseOptionalApprovalPolicy(
          request.body.approvalPolicy,
        ),
      });
      return reply.code(202).send({ accepted: true });
    },
  );

  app.post<{ Params: { id: string } }>(
    '/api/sessions/:id/stop',
    async (request) => {
      await coordinator.stopSession(request.params.id);
      return { stopped: true };
    },
  );

  app.post<{
    Params: { id: string; approvalId: string };
    Body: {
      decision: 'allow' | 'deny';
      reason?: string;
      addToWhitelist?: boolean;
    };
  }>(
    '/api/sessions/:id/approvals/:approvalId',
    { schema: { body: resolveApprovalBodySchema } },
    async (request) => {
      coordinator.resolveApproval(
        request.params.id,
        request.params.approvalId,
        request.body.decision,
        request.body.reason,
        request.body.addToWhitelist,
      );
      return { resolved: true };
    },
  );

  app.post<{ Params: { id: string }; Body?: { entryId?: string } }>(
    '/api/sessions/:id/fork',
    { schema: { body: forkSessionBodySchema } },
    async (request, reply) => {
      const detail = await coordinator.forkSession(
        request.params.id,
        request.body?.entryId,
      );
      return reply.code(201).send(detail);
    },
  );

  app.post<{
    Params: { id: string };
    Body: { workspaceId: string; archiveSource?: boolean };
  }>(
    '/api/sessions/:id/continue-in-workspace',
    { schema: { body: continueInWorkspaceBodySchema } },
    async (request, reply) => {
      const detail = await coordinator.continueInWorkspace(
        request.params.id,
        request.body.workspaceId,
        Boolean(request.body.archiveSource),
      );
      return reply.code(201).send(detail);
    },
  );
}

function registerSessionContextRoutes(
  app: FastifyInstance,
  coordinator: QingluanSessionCoordinator,
): void {
  app.get<{ Params: { id: string } }>(
    '/api/sessions/:id/context',
    async (request) => ({
      context: await coordinator.queries.getSessionContext(request.params.id),
    }),
  );

  app.get<{ Params: { id: string }; Querystring: { path?: string } }>(
    '/api/sessions/:id/context-file',
    async (request) => ({
      file: await coordinator.queries.getContextFile(
        request.params.id,
        request.query.path ?? '',
      ),
    }),
  );

  app.post<{ Params: { id: string }; Body?: { instructions?: string } }>(
    '/api/sessions/:id/compact',
    { schema: { body: compactSessionBodySchema } },
    async (request) => ({
      compaction: await coordinator.compactSession(
        request.params.id,
        request.body?.instructions,
      ),
    }),
  );
}

const ALLOWED_QUEUE_BODY_KEYS = new Set(['mode', 'text']);

function registerSessionQueueRoutes(
  app: FastifyInstance,
  coordinator: QingluanSessionCoordinator,
): void {
  app.post<{
    Params: { id: string };
    Body: { mode: 'steer' | 'followUp'; text: string };
  }>(
    '/api/sessions/:id/queue',
    {
      preValidation: async (request) => {
        if (
          request.body &&
          typeof request.body === 'object' &&
          !Array.isArray(request.body)
        ) {
          const unknownKeys = Object.keys(
            request.body as Record<string, unknown>,
          ).filter((key) => !ALLOWED_QUEUE_BODY_KEYS.has(key));
          if (unknownKeys.length > 0) {
            throw new ServiceError(
              400,
              'unsupported_queue_fields',
              `排队消息仅支持纯文本与模式，不支持附带字段：${unknownKeys.join(', ')}`,
            );
          }
        }
      },
      schema: { body: queueMessageBodySchema },
    },
    async (request, reply) => {
      const disposition = await coordinator.queueMessage(
        request.params.id,
        request.body.mode,
        request.body.text,
      );
      return reply.code(202).send({ disposition });
    },
  );
  app.post<{ Params: { id: string } }>(
    '/api/sessions/:id/queue/retrieve',
    async (request) => ({
      messages: coordinator.retrieveQueue(request.params.id),
    }),
  );
}

export function registerSessionRoutes(
  app: FastifyInstance,
  coordinator: QingluanSessionCoordinator,
): void {
  registerSessionCrudRoutes(app, coordinator);
  registerSessionActionRoutes(app, coordinator);
  registerSessionQueueRoutes(app, coordinator);
  registerSessionContextRoutes(app, coordinator);
}
