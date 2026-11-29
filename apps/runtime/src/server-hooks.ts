import type { FastifyInstance } from 'fastify';

import { createAuthHook } from './transport/auth.js';
import type { WsHub } from './transport/ws-hub.js';
import type { QingluanSessionCoordinator } from './agent/session-manager.js';
import { ServiceError } from './settings/provider-service.js';
import type { RuntimeConfig } from './config.js';

export function registerCoreMiddleware(
  app: FastifyInstance,
  token: string,
): void {
  app.setErrorHandler((error, _request, reply) => {
    if (error instanceof ServiceError) {
      return reply.code(error.statusCode).send({
        error: error.code,
        message: error.message,
      });
    }
    if (error instanceof Error && 'validation' in error && error.validation) {
      return reply.code(400).send({
        error: 'bad_request',
        message: '请求参数不正确',
      });
    }
    const statusCode =
      typeof (error as { statusCode?: number }).statusCode === 'number'
        ? (error as { statusCode: number }).statusCode
        : 500;
    const message = error instanceof Error ? error.message : '内部错误';
    app.log.error({ err: error }, 'Request failed');
    return reply.code(statusCode).send({
      error: statusCode >= 500 ? 'internal_error' : 'bad_request',
      message,
    });
  });

  app.addHook('preValidation', (request, _reply, done) => {
    if (
      request.routeOptions.schema?.body !== undefined &&
      request.body === undefined
    ) {
      request.body = null;
    }
    done();
  });

  app.addHook('onRequest', createAuthHook(token));
}

export function registerSystemRoutes(
  app: FastifyInstance,
  config: RuntimeConfig,
  wsHub: WsHub,
  coordinator: QingluanSessionCoordinator,
  onShutdownRequest?: () => void,
): void {
  app.get('/api/health', async () => ({
    status: 'ok',
    version: config.appVersion,
    piVersion: config.piVersion,
    pid: process.pid,
  }));

  app.post('/api/runtime/shutdown', async (_request, reply) => {
    void reply.code(202).send({ shuttingDown: true });
    if (onShutdownRequest) {
      setImmediate(onShutdownRequest);
    }
  });

  app.get('/ws', { websocket: true }, (socket) => {
    wsHub.add(socket, {
      type: 'runtime.ready',
      version: config.appVersion,
      piVersion: config.piVersion,
      activeSessions: coordinator.getActiveStatusSummaries(),
    });
  });
}
