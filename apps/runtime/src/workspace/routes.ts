import { randomUUID } from 'node:crypto';
import { basename, resolve } from 'node:path';
import type { FastifyInstance } from 'fastify';

import type { ProjectResourcePolicy } from '../database/settings-store.js';
import type {
  WorkspaceRecord,
  WorkspaceStore,
} from '../database/workspace-store.js';
import { isDirectory } from '../fs-utils.js';
import { ServiceError } from '../settings/provider-service.js';
import {
  cloneGitWorkspace,
  createGitWorktreeWorkspace,
} from './git-workspace-service.js';
import type { TrustDecision, WorkspaceTrustService } from './trust-service.js';
import {
  cloneGitWorkspaceBodySchema,
  createGitWorktreeBodySchema,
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

async function toWorkspaceDto(ws: WorkspaceRecord, deps: WorkspaceRouteDeps) {
  const exists = await isDirectory(ws.path);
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

function resolveUniqueWorkspaceTarget(
  rawTarget: string,
  emptyMessage: string,
  workspaceStore: WorkspaceStore,
): string {
  const trimmed = rawTarget.trim();
  if (!trimmed) {
    throw new ServiceError(400, 'invalid_path', emptyMessage);
  }
  const normalizedTarget = resolve(trimmed);
  if (workspaceStore.getByPath(normalizedTarget)) {
    throw new ServiceError(409, 'workspace_exists', '该目录已添加为工作区');
  }
  return normalizedTarget;
}

function registerGitWorkspaceRoutes(
  app: FastifyInstance,
  deps: WorkspaceRouteDeps,
): void {
  app.post<{
    Body: {
      repoUrl: string;
      targetDir: string;
      name?: string | null;
      branch?: string | null;
      depth?: number;
    };
  }>(
    '/api/workspaces/git/clone',
    { schema: { body: cloneGitWorkspaceBodySchema } },
    async (request, reply) => {
      const normalizedTarget = resolveUniqueWorkspaceTarget(
        request.body.targetDir,
        '目标目录不能为空',
        deps.workspaceStore,
      );
      const cloned = await cloneGitWorkspace({
        repoUrl: request.body.repoUrl,
        targetDir: normalizedTarget,
        branch: request.body.branch ?? undefined,
        depth: request.body.depth,
      });
      if (deps.workspaceStore.getByPath(cloned.path)) {
        throw new ServiceError(409, 'workspace_exists', '该目录已添加为工作区');
      }
      const now = new Date().toISOString();
      const created = deps.workspaceStore.create({
        id: randomUUID(),
        name: request.body.name?.trim() || basename(cloned.path) || cloned.path,
        path: cloned.path,
        sourceType: 'git_clone',
        gitUrl: cloned.repoUrl,
        gitBranch: cloned.branch,
        createdAt: now,
        updatedAt: now,
      });
      return reply
        .code(201)
        .send({ workspace: await toWorkspaceDto(created, deps) });
    },
  );

  app.post<{
    Body: {
      repoPath: string;
      targetDir: string;
      branch: string;
      createBranch?: boolean;
      name?: string | null;
    };
  }>(
    '/api/workspaces/git/worktree',
    { schema: { body: createGitWorktreeBodySchema } },
    async (request, reply) => {
      const normalizedTarget = resolveUniqueWorkspaceTarget(
        request.body.targetDir,
        '主仓库目录和目标目录均不能为空',
        deps.workspaceStore,
      );
      const createdWt = await createGitWorktreeWorkspace({
        repoPath: request.body.repoPath,
        targetDir: normalizedTarget,
        branch: request.body.branch,
        createBranch: request.body.createBranch,
      });
      if (deps.workspaceStore.getByPath(createdWt.path)) {
        throw new ServiceError(409, 'workspace_exists', '该目录已添加为工作区');
      }
      const now = new Date().toISOString();
      const created = deps.workspaceStore.create({
        id: randomUUID(),
        name:
          request.body.name?.trim() ||
          basename(createdWt.path) ||
          createdWt.path,
        path: createdWt.path,
        sourceType: 'git_worktree',
        gitBranch: createdWt.branch,
        gitParentPath: createdWt.parentPath,
        createdAt: now,
        updatedAt: now,
      });
      return reply
        .code(201)
        .send({ workspace: await toWorkspaceDto(created, deps) });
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
      if (!(await isDirectory(normalizedPath))) {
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

  registerGitWorkspaceRoutes(app, deps);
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
      if (!deps.workspaceStore.delete(workspace.id)) {
        throw new ServiceError(
          409,
          'workspace_has_sessions',
          '此工作区仍有关联会话，不能移除',
        );
      }
      return reply.code(204).send();
    },
  );
}
