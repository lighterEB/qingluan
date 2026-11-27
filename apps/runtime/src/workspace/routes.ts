import { randomUUID } from 'node:crypto';
import { stat } from 'node:fs/promises';
import { basename, resolve } from 'node:path';
import type { FastifyInstance } from 'fastify';

import type { WorkspaceStore } from '../database/workspace-store.js';
import { ServiceError } from '../settings/provider-service.js';

export interface WorkspaceRouteDeps {
  readonly workspaceStore: WorkspaceStore;
  readonly isWorkspaceBusy: (workspaceId: string) => boolean;
}

async function directoryExists(dirPath: string): Promise<boolean> {
  try {
    const info = await stat(dirPath);
    return info.isDirectory();
  } catch {
    return false;
  }
}

export function registerWorkspaceRoutes(
  app: FastifyInstance,
  deps: WorkspaceRouteDeps,
): void {
  app.get('/api/workspaces', async () => {
    const records = deps.workspaceStore.list();
    const workspaces = await Promise.all(
      records.map(async (ws) => ({
        ...ws,
        exists: await directoryExists(ws.path),
      })),
    );
    return { workspaces };
  });

  app.post<{
    Body: { name?: string; path: string };
  }>('/api/workspaces', async (request, reply) => {
    const rawPath = request.body.path?.trim();
    if (!rawPath) {
      throw new ServiceError(400, 'invalid_path', '工作区目录路径不能为空');
    }
    const normalizedPath = resolve(rawPath);
    if (!(await directoryExists(normalizedPath))) {
      throw new ServiceError(400, 'directory_not_found', '指定目录不存在');
    }

    const existing = deps.workspaceStore.getByPath(normalizedPath);
    if (existing) {
      throw new ServiceError(409, 'workspace_exists', '该目录已添加为工作区');
    }

    const now = new Date().toISOString();
    const name =
      request.body.name?.trim() || basename(normalizedPath) || normalizedPath;
    const created = deps.workspaceStore.create({
      id: randomUUID(),
      name,
      path: normalizedPath,
      createdAt: now,
      updatedAt: now,
    });
    return reply.code(201).send({ workspace: { ...created, exists: true } });
  });

  app.delete<{ Params: { id: string } }>(
    '/api/workspaces/:id',
    async (request, reply) => {
      const workspace = deps.workspaceStore.getById(request.params.id);
      if (!workspace) {
        throw new ServiceError(404, 'workspace_not_found', '未找到工作区');
      }
      if (deps.isWorkspaceBusy(workspace.id)) {
        throw new ServiceError(
          409,
          'workspace_busy',
          '该工作区有任务正在运行，请先停止任务后再移除',
        );
      }
      deps.workspaceStore.delete(workspace.id);
      return reply.code(204).send();
    },
  );
}
