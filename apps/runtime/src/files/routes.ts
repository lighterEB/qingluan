import type { FastifyInstance } from 'fastify';

import type { WorkspaceStore } from '../database/workspace-store.js';
import { ServiceError } from '../settings/provider-service.js';
import {
  listWorkspaceFiles,
  readWorkspaceFilePreview,
} from './file-service.js';

export function registerFileRoutes(
  app: FastifyInstance,
  workspaceStore: WorkspaceStore,
): void {
  app.get<{
    Params: { id: string };
    Querystring: { q?: string };
  }>('/api/workspaces/:id/files', async (request) => {
    const workspace = workspaceStore.getById(request.params.id);
    if (!workspace) {
      throw new ServiceError(404, 'workspace_not_found', '未找到工作区');
    }
    const result = await listWorkspaceFiles(
      workspace.path,
      request.query.q ?? '',
    );
    return result;
  });

  app.get<{
    Params: { id: string };
    Querystring: { path?: string };
  }>('/api/workspaces/:id/file-content', async (request) => {
    const workspace = workspaceStore.getById(request.params.id);
    if (!workspace) {
      throw new ServiceError(404, 'workspace_not_found', '未找到工作区');
    }
    const preview = await readWorkspaceFilePreview(
      workspace.path,
      request.query.path ?? '',
    );
    return { preview };
  });
}
