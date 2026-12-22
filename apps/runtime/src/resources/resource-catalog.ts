import { basename, dirname, extname, join } from 'node:path';
import {
  isDirectResourcePath,
  localResourcePaths,
} from './local-resource-paths.js';
import { readFile } from 'node:fs/promises';
import type { AssistantStore } from '../database/assistant-store.js';

import {
  DefaultPackageManager,
  DefaultResourceLoader,
  loadSkills,
  SettingsManager,
  type ResourceDiagnostic,
  type ResolvedResource,
  type Skill,
} from '@earendil-works/pi-coding-agent';

import type { RuntimeConfig } from '../config.js';
import type { WorkspaceStore } from '../database/workspace-store.js';
import { isDirectory } from '../fs-utils.js';
import type { WorkspaceTrustService } from '../workspace/trust-service.js';
import { ServiceError } from '../settings/provider-service.js';
import { configurePackageCommand } from './package-command.js';
import {
  packageSkillMatcher,
  skillStableId,
  stableSkillId,
} from './skill-identity.js';

export interface SkillCandidateDto {
  readonly id: string;
  readonly name: string;
  readonly description: string;
  readonly source: string;
  readonly scope: 'user' | 'workspace';
  readonly available: boolean;
}

export interface ResourceItemDto {
  readonly id: string;
  readonly kind: 'skill' | 'extension';
  readonly name: string;
  readonly description: string;
  readonly source: string;
  readonly scope: 'user' | 'workspace';
  readonly origin: 'package' | 'top-level' | 'builtin';
  readonly enabled: boolean;
  readonly path: string;
  readonly loaded?: boolean;
  readonly removable?: boolean;
  readonly referencingAssistants?: string[];
}

export interface PackageItemDto {
  readonly source: string;
  readonly scope: 'user' | 'workspace';
  readonly filtered: boolean;
  readonly installedPath: string | null;
  readonly version: string | null;
  readonly referencingAssistants: string[];
}

export interface ResourceDiagnosticDto {
  readonly type: ResourceDiagnostic['type'];
  readonly message: string;
  readonly path?: string;
}

export interface ResourceCatalogDto {
  readonly skills: ResourceItemDto[];
  readonly extensions: ResourceItemDto[];
  readonly packages: PackageItemDto[];
  readonly diagnostics: ResourceDiagnosticDto[];
}

function resourceScope(scope: string): 'user' | 'workspace' {
  return scope === 'project' ? 'workspace' : 'user';
}

function toSkillCandidate(skill: Skill): SkillCandidateDto {
  return {
    id: stableSkillId(skill),
    name: skill.name,
    description: skill.description,
    source: skill.sourceInfo.source,
    scope: resourceScope(skill.sourceInfo.scope),
    available: true,
  };
}

function toSkillItem(skill: Skill): ResourceItemDto {
  return {
    id: stableSkillId(skill),
    kind: 'skill',
    name: skill.name,
    description: skill.description,
    source: skill.sourceInfo.source,
    scope: resourceScope(skill.sourceInfo.scope),
    origin: skill.sourceInfo.origin,
    enabled: true,
    path: skill.filePath,
  };
}

function mapExtensionItem(params: {
  readonly path: string;
  readonly scope: string;
  readonly source: string;
  readonly origin: 'package' | 'top-level' | 'builtin';
  readonly enabled: boolean;
}): ResourceItemDto {
  return {
    id: `${params.scope}:${params.source}:${params.path}`,
    kind: 'extension',
    name: basename(params.path),
    description: '',
    source: params.source,
    scope: resourceScope(params.scope),
    origin: params.origin,
    enabled: params.enabled,
    path: params.path,
  };
}

function readDisabledSkillSummary(resource: ResolvedResource): {
  name: string;
  description: string;
} {
  const result = loadSkills({
    cwd: dirname(resource.path),
    agentDir: dirname(resource.path),
    skillPaths: [resource.path],
    includeDefaults: false,
  });
  const skill = result.skills[0];
  if (skill) return { name: skill.name, description: skill.description };
  const name = basename(resource.path);
  return {
    name:
      name === 'SKILL.md'
        ? basename(dirname(resource.path))
        : basename(resource.path, extname(resource.path)),
    description: '',
  };
}

function disabledSkillItem(resource: ResolvedResource): ResourceItemDto {
  const { name, description } = readDisabledSkillSummary(resource);
  return {
    id: skillStableId(
      resource.metadata.scope,
      resource.metadata.source,
      name,
      resource.path,
    ),
    kind: 'skill',
    name,
    description,
    source: resource.metadata.source,
    scope: resourceScope(resource.metadata.scope),
    origin: resource.metadata.origin,
    enabled: false,
    path: resource.path,
  };
}

async function readPackageVersion(
  path: string | undefined,
): Promise<string | null> {
  if (!path) return null;
  try {
    const manifest = JSON.parse(
      await readFile(join(path, 'package.json'), 'utf8'),
    ) as { version?: unknown };
    return typeof manifest.version === 'string' ? manifest.version : null;
  } catch {
    return null;
  }
}

export class ResourceCatalogService {
  constructor(
    private readonly config: RuntimeConfig,
    private readonly workspaceStore: WorkspaceStore,
    private readonly trustService: WorkspaceTrustService,
    private readonly assistantStore: AssistantStore,
  ) {}

  private createLoader(cwd: string, trusted: boolean) {
    const settings = SettingsManager.create(cwd, this.config.agentDir);
    settings.setProjectTrusted(trusted);
    configurePackageCommand(settings);
    const packages = new DefaultPackageManager({
      cwd,
      agentDir: this.config.agentDir,
      settingsManager: settings,
      commandOutput: 'capture',
    });
    const loader = new DefaultResourceLoader({
      cwd,
      agentDir: this.config.agentDir,
      settingsManager: settings,
      noThemes: true,
      noPromptTemplates: true,
      packageCommandOutput: 'capture',
    });
    return { settings, packages, loader };
  }

  async list(workspaceId?: string): Promise<ResourceCatalogDto> {
    const { cwd, trusted } = await this.resolveScope(workspaceId);
    const { settings, packages, loader } = this.createLoader(cwd, trusted);
    await loader.reload();
    // loader.reload() 只暴露启用项；再次解析以取得配置停用的资源。
    const resolved = await packages.resolve(async () => 'skip');
    const skills = loader.getSkills();
    const extensions = loader.getExtensions();

    const skillItems = skills.skills.map(toSkillItem);
    const knownSkillIds = new Set(skillItems.map((item) => item.id));
    for (const resource of resolved.skills) {
      const item = {
        ...disabledSkillItem(resource),
        enabled: resource.enabled,
      };
      if (knownSkillIds.has(item.id)) continue;
      knownSkillIds.add(item.id);
      skillItems.push(item);
    }

    const extensionItems = extensions.extensions.map((ext) =>
      mapExtensionItem({
        path: ext.path,
        scope: ext.sourceInfo.scope,
        source: ext.sourceInfo.source,
        origin: ext.sourceInfo.origin,
        enabled: true,
      }),
    );
    const knownExtensionIds = new Set(extensionItems.map((item) => item.id));
    for (const resource of resolved.extensions) {
      if (resource.path.startsWith('builtin:')) continue;
      const item = mapExtensionItem({
        path: resource.path,
        scope: resource.metadata.scope,
        source: resource.metadata.source,
        origin: resource.metadata.origin,
        enabled: resource.enabled,
      });
      if (knownExtensionIds.has(item.id)) continue;
      knownExtensionIds.add(item.id);
      extensionItems.push(item);
    }

    const configured = packages.listConfiguredPackages();
    const assistants = this.assistantStore.list();
    const annotate = this.resourceAnnotator(
      cwd,
      settings,
      skills,
      extensions,
      assistants,
    );
    return {
      skills: skillItems.map(annotate),
      extensions: extensionItems.map(annotate),
      packages: await Promise.all(
        configured.map(async (item) => {
          const matches = packageSkillMatcher(
            item.scope,
            item.source,
            item.installedPath ??
              (item.scope === 'project' ? join(cwd, '.pi') : undefined),
          );
          return {
            source: item.source,
            scope: resourceScope(item.scope),
            filtered: item.filtered,
            installedPath: item.installedPath ?? null,
            version: await readPackageVersion(item.installedPath),
            referencingAssistants: assistants
              .filter((assistant) => assistant.skillIds?.some(matches))
              .map((assistant) => assistant.name),
          };
        }),
      ),
      diagnostics: [
        ...skills.diagnostics,
        ...extensions.errors.map((error) => ({
          type: 'error' as const,
          message: error.error,
          path: error.path,
        })),
      ].map((item) => ({ ...item })),
    };
  }

  private resourceAnnotator(
    cwd: string,
    settings: SettingsManager,
    skills: ReturnType<DefaultResourceLoader['getSkills']>,
    extensions: ReturnType<DefaultResourceLoader['getExtensions']>,
    assistants: ReturnType<AssistantStore['list']>,
  ): (item: ResourceItemDto) => ResourceItemDto {
    const actualSkills = new Set(
      skills.skills.map((skill) => stableSkillId(skill)),
    );
    const actualExtensions = new Set(
      extensions.extensions.map((ext) => ext.path),
    );
    return (item: ResourceItemDto): ResourceItemDto => {
      const project = item.scope === 'workspace';
      const base = project ? join(cwd, '.pi') : this.config.agentDir;
      const entries = localResourcePaths(settings, project, item.kind);
      return {
        ...item,
        loaded:
          item.kind === 'skill'
            ? actualSkills.has(item.id)
            : actualExtensions.has(item.path),
        removable:
          item.origin === 'top-level' &&
          item.source === 'local' &&
          entries.some((entry) => isDirectResourcePath(entry, base, item.path)),
        referencingAssistants:
          item.kind === 'skill'
            ? assistants
                .filter((assistant) => assistant.skillIds?.includes(item.id))
                .map((assistant) => assistant.name)
            : [],
      };
    };
  }

  async listSkillCandidates(
    workspaceId?: string,
  ): Promise<SkillCandidateDto[]> {
    const { cwd, trusted } = await this.resolveScope(workspaceId);
    const { loader } = this.createLoader(cwd, trusted);
    await loader.reload();
    return loader.getSkills().skills.map(toSkillCandidate);
  }

  private async resolveScope(
    workspaceId?: string,
  ): Promise<{ cwd: string; trusted: boolean }> {
    if (!workspaceId) {
      return { cwd: this.config.freeChatDir, trusted: false };
    }
    const workspace = this.workspaceStore.getById(workspaceId);
    if (!workspace) {
      throw new ServiceError(404, 'workspace_not_found', '未找到工作区');
    }
    if (!(await isDirectory(workspace.path))) {
      throw new ServiceError(400, 'workspace_missing', '工作区目录已不存在');
    }
    return {
      cwd: workspace.path,
      trusted: this.trustService.isPathTrusted(workspace.path),
    };
  }
}
