import type { FastifyInstance } from 'fastify';

import type { ThinkingLevelSetting } from '../database/settings-store.js';
import type { IncomingAttachment } from './message-attachments.js';
import type { QingluanSessionCoordinator } from './session-manager.js';

function registerSessionCrudRoutes(
  app: FastifyInstance,
  coordinator: QingluanSessionCoordinator,
): void {
  app.get('/api/sessions', async () => ({
    sessions: await coordinator.queries.listSessions(),
  }));

  app.post<{
    Body: {
      text: string;
      workspaceId?: string | null;
      modelProvider?: string | null;
      modelId?: string | null;
      thinkingLevel?: ThinkingLevelSetting | null;
      attachments?: IncomingAttachment[];
      fileRefs?: string[];
    };
  }>('/api/sessions/submit', async (request, reply) => {
    const detail = await coordinator.submitNewSession(request.body);
    return reply.code(201).send(detail);
  });

  app.get<{ Params: { id: string } }>('/api/sessions/:id', async (request) =>
    coordinator.queries.getSessionDetail(request.params.id),
  );

  app.patch<{
    Params: { id: string };
    Body: { title?: string; archived?: boolean };
  }>('/api/sessions/:id', async (request) => {
    const { title, archived } = request.body;
    let session = undefined;
    if (title !== undefined) {
      session = coordinator.renameSession(request.params.id, title);
    }
    if (archived !== undefined) {
      session = coordinator.setArchived(request.params.id, archived);
    }
    if (!session) {
      session = (await coordinator.queries.getSessionDetail(request.params.id))
        .session;
    }
    return { session };
  });

  app.delete<{ Params: { id: string } }>(
    '/api/sessions/:id',
    async (request, reply) => {
      await coordinator.deleteSession(request.params.id);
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
      attachments?: IncomingAttachment[];
      fileRefs?: string[];
    };
  }>('/api/sessions/:id/messages', async (request, reply) => {
    await coordinator.sendMessage(request.params.id, request.body);
    return reply.code(202).send({ accepted: true });
  });

  app.post<{ Params: { id: string } }>(
    '/api/sessions/:id/stop',
    async (request) => {
      await coordinator.stopSession(request.params.id);
      return { stopped: true };
    },
  );

  app.post<{
    Params: { id: string; approvalId: string };
    Body: { decision: 'allow' | 'deny'; reason?: string };
  }>('/api/sessions/:id/approvals/:approvalId', async (request) => {
    coordinator.resolveApproval(
      request.params.id,
      request.params.approvalId,
      request.body.decision,
      request.body.reason,
    );
    return { resolved: true };
  });

  app.post<{ Params: { id: string }; Body?: { entryId?: string } }>(
    '/api/sessions/:id/fork',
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
  }>('/api/sessions/:id/continue-in-workspace', async (request, reply) => {
    const detail = await coordinator.continueInWorkspace(
      request.params.id,
      request.body.workspaceId,
      Boolean(request.body.archiveSource),
    );
    return reply.code(201).send(detail);
  });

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
    async (request) => ({
      compaction: await coordinator.compactSession(
        request.params.id,
        request.body?.instructions,
      ),
    }),
  );
}

export function registerSessionRoutes(
  app: FastifyInstance,
  coordinator: QingluanSessionCoordinator,
): void {
  registerSessionCrudRoutes(app, coordinator);
  registerSessionActionRoutes(app, coordinator);
}
