import type { FastifyInstance } from 'fastify';
import {
  DefaultResourceLoader,
  SettingsManager,
  type Skill,
} from '@earendil-works/pi-coding-agent';

import type { RuntimeConfig } from '../config.js';
import type { AssistantStore } from '../database/assistant-store.js';
import {
  resolveAssistantDefaults,
  selectAssistantSkills,
} from './assistant-config.js';
import type { WorkspaceStore } from '../database/workspace-store.js';
import { isDirectory } from '../fs-utils.js';
import { ServiceError } from '../settings/provider-service.js';
import type { WorkspaceTrustService } from '../workspace/trust-service.js';

export interface CommandCatalogItem {
  readonly name: string;
  readonly command: string;
  readonly description: string;
  readonly source: 'builtin' | 'skill' | 'prompt';
  readonly scope?: 'user' | 'workspace';
  readonly argHint?: string;
  readonly available: boolean;
}

export interface CommandCatalogDeps {
  readonly config: RuntimeConfig;
  readonly assistantStore: AssistantStore;
  readonly workspaceStore: WorkspaceStore;
  readonly trustService: WorkspaceTrustService;
  readonly getSessionSkills: (sessionId: string) => Promise<Skill[]>;
  readonly listPromptTemplates?: (workspaceId?: string) => Promise<
    Array<{
      readonly name: string;
      readonly command: string;
      readonly description: string;
      readonly argumentHint?: string;
      readonly scope: 'user' | 'workspace';
    }>
  >;
}

export async function loadDefaultSkills(options: {
  cwd: string;
  agentDir: string;
  projectTrusted: boolean;
}): Promise<Skill[]> {
  const settingsManager = SettingsManager.create(options.cwd, options.agentDir);
  settingsManager.setProjectTrusted(options.projectTrusted);
  const loader = new DefaultResourceLoader({
    cwd: options.cwd,
    agentDir: options.agentDir,
    settingsManager,
    noExtensions: true,
    noSkills: false,
    noPromptTemplates: true,
    noThemes: true,
    noContextFiles: true,
    packageCommandOutput: 'capture',
  });
  await loader.reload();
  return loader.getSkills().skills;
}

function builtinCommands(hasSession: boolean): CommandCatalogItem[] {
  return [
    {
      name: 'new',
      command: '/new',
      description: '新建对话',
      source: 'builtin',
      available: true,
    },
    {
      name: 'name',
      command: '/name',
      description: '重命名当前会话',
      source: 'builtin',
      argHint: '<新名称>',
      available: hasSession,
    },
    {
      name: 'compact',
      command: '/compact',
      description: '手动压缩上下文',
      source: 'builtin',
      argHint: '[保留重点]',
      available: hasSession,
    },
  ];
}

function skillCommands(skills: readonly Skill[]): CommandCatalogItem[] {
  return skills.map((skill) => ({
    name: `skill:${skill.name}`,
    command: `/skill:${skill.name}`,
    description: skill.description,
    source: 'skill',
    scope: skill.sourceInfo.scope === 'project' ? 'workspace' : 'user',
    available: true,
  }));
}

async function loadWorkspaceSkills(
  deps: CommandCatalogDeps,
  workspaceId: string,
): Promise<Skill[]> {
  const workspace = deps.workspaceStore.getById(workspaceId);
  if (!workspace) {
    throw new ServiceError(404, 'workspace_not_found', '未找到工作区');
  }
  let cwd = deps.config.freeChatDir;
  let trusted = false;
  if (await isDirectory(workspace.path)) {
    cwd = workspace.path;
    trusted = deps.trustService.isPathTrusted(workspace.path);
  }
  return loadDefaultSkills({
    cwd,
    agentDir: deps.config.agentDir,
    projectTrusted: trusted,
  });
}

async function loadContextSkills(
  deps: CommandCatalogDeps,
  sessionId: string | undefined,
  workspaceId: string | undefined,
): Promise<Skill[]> {
  if (sessionId) return deps.getSessionSkills(sessionId);
  if (workspaceId) return loadWorkspaceSkills(deps, workspaceId);
  return loadDefaultSkills({
    cwd: deps.config.freeChatDir,
    agentDir: deps.config.agentDir,
    projectTrusted: false,
  });
}

export function registerCommandCatalogRoutes(
  app: FastifyInstance,
  deps: CommandCatalogDeps,
): void {
  app.get<{
    Querystring: {
      sessionId?: string;
      workspaceId?: string;
      assistantId?: string;
    };
  }>('/api/commands', async (request) => {
    const sessionId = request.query.sessionId?.trim() || undefined;
    const workspaceId = request.query.workspaceId?.trim() || undefined;
    const discovered = await loadContextSkills(deps, sessionId, workspaceId);
    const skills = sessionId
      ? discovered
      : selectAssistantSkills(
          discovered,
          resolveAssistantDefaults(
            request.query.assistantId,
            deps.assistantStore,
          ).skillIds,
        );
    const promptTemplates = deps.listPromptTemplates
      ? await deps.listPromptTemplates(workspaceId)
      : [];
    const promptCommands: CommandCatalogItem[] = promptTemplates.map(
      (item) => ({
        name: item.name,
        command: item.command,
        description: item.description,
        source: 'prompt',
        scope: item.scope,
        ...(item.argumentHint ? { argHint: item.argumentHint } : {}),
        available: true,
      }),
    );
    return {
      commands: [
        ...builtinCommands(Boolean(sessionId)),
        ...promptCommands,
        ...skillCommands(skills),
      ],
    };
  });
}
