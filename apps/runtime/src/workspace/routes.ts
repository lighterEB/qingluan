import { randomUUID } from 'node:crypto';
import { stat } from 'node:fs/promises';
import { basename, resolve } from 'node:path';
import type { FastifyInstance } from 'fastify';

import type { ProjectResourcePolicy } from '../database/settings-store.js';
import type {
  WorkspaceRecord,
  WorkspaceStore,
} from '../database/workspace-store.js';
import { ServiceError } from '../settings/provider-service.js';
import type { TrustDecision, WorkspaceTrustService } from './trust-service.js';
import {
  createWorkspaceBodySchema,
  workspaceTrustBodySchema,
} from './request-schemas.js';

export interface WorkspaceRouteDeps {
  readonly workspaceStore: WorkspaceStore;
  readonly isWorkspaceBusy: (workspaceId: string) => boolean;
  readonly trustService: WorkspaceTrustService;
  readonly getResourcePolicy: () => ProjectResourcePolicy;
  readonly onWorkspaceTrustChanged: (workspaceId: string) => Promise<void>;
}

const VALID_TRUST_DECISIONS = new Set<TrustDecision>([
  'trust',
  'deny',
  'deny_once',
  'reset',
]);

async function directoryExists(dirPath: string): Promise<boolean> {
  try {
    const info = await stat(dirPath);
    return info.isDirectory();
  } catch {
    return false;
  }
}

async function toWorkspaceDto(ws: WorkspaceRecord, deps: WorkspaceRouteDeps) {
  const exists = await directoryExists(ws.path);
  const trust = deps.trustService.getInfo(ws.path, deps.getResourcePolicy());
  return { ...ws, exists, ...trust };
}

function registerWorkspaceTrustRoute(
  app: FastifyInstance,
  deps: WorkspaceRouteDeps,
): void {
  app.put<{
    Params: { id: string };
    Body: { decision?: TrustDecision | null };
  }>(
    '/api/workspaces/:id/trust',
    { schema: { body: workspaceTrustBodySchema } },
    async (request) => {
      const workspace = deps.workspaceStore.getById(request.params.id);
      if (!workspace) {
        throw new ServiceError(404, 'workspace_not_found', '未找到工作区');
      }
      const decision = request.body?.decision;
      if (!decision || !VALID_TRUST_DECISIONS.has(decision)) {
        throw new ServiceError(
          400,
          'invalid_trust_decision',
          '无效的工作区信任操作',
        );
      }
      if (deps.isWorkspaceBusy(workspace.id)) {
        throw new ServiceError(
          409,
          'workspace_busy',
          '该工作区有任务正在运行，请先停止任务后再变更信任设置',
        );
      }
      deps.trustService.applyDecision(workspace.path, decision);
      await deps.onWorkspaceTrustChanged(workspace.id);
      return { workspace: await toWorkspaceDto(workspace, deps) };
    },
  );
}

export function registerWorkspaceRoutes(
  app: FastifyInstance,
  deps: WorkspaceRouteDeps,
): void {
  app.get('/api/workspaces', async () => {
    const records = deps.workspaceStore.list();
    const workspaces = await Promise.all(
      records.map((ws) => toWorkspaceDto(ws, deps)),
    );
    return { workspaces };
  });

  app.post<{
    Body: { name?: string | null; path?: string | null };
  }>(
    '/api/workspaces',
    { schema: { body: createWorkspaceBodySchema } },
    async (request, reply) => {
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
      return reply
        .code(201)
        .send({ workspace: await toWorkspaceDto(created, deps) });
    },
  );

  registerWorkspaceTrustRoute(app, deps);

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
