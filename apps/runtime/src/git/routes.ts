import type { FastifyInstance } from 'fastify';

import type { WorkspaceStore } from '../database/workspace-store.js';
import { ServiceError } from '../settings/provider-service.js';
import { getGitDiff, getGitStatus, type GitBaseline } from './git-service.js';

export interface GitRouteDeps {
  readonly workspaceStore: WorkspaceStore;
  readonly getTurnBaseline: (sessionId?: string) => GitBaseline | null;
}

export function registerGitRoutes(
  app: FastifyInstance,
  deps: GitRouteDeps,
): void {
  app.get<{
    Params: { id: string };
    Querystring: { sessionId?: string };
  }>('/api/workspaces/:id/git/status', async (request) => {
    const workspace = deps.workspaceStore.getById(request.params.id);
    if (!workspace) {
      throw new ServiceError(404, 'workspace_not_found', '未找到工作区');
    }
    const baseline = deps.getTurnBaseline(request.query.sessionId);
    const status = await getGitStatus(workspace.path, baseline);
    return { status };
  });

  app.get<{
    Params: { id: string };
    Querystring: { path?: string; staged?: string };
  }>('/api/workspaces/:id/git/diff', async (request) => {
    const workspace = deps.workspaceStore.getById(request.params.id);
    if (!workspace) {
      throw new ServiceError(404, 'workspace_not_found', '未找到工作区');
    }
    const diff = await getGitDiff(
      workspace.path,
      request.query.path ?? '',
      request.query.staged === 'true',
    );
    return { diff };
  });
}
