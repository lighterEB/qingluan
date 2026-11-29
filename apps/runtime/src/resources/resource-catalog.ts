import { stat } from 'node:fs/promises';

import {
  DefaultPackageManager,
  DefaultResourceLoader,
  SettingsManager,
  type ResourceDiagnostic,
  type Skill,
} from '@earendil-works/pi-coding-agent';

import type { RuntimeConfig } from '../config.js';
import type { WorkspaceStore } from '../database/workspace-store.js';
import type { WorkspaceTrustService } from '../workspace/trust-service.js';
import { ServiceError } from '../settings/provider-service.js';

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
}

export interface PackageItemDto {
  readonly source: string;
  readonly scope: 'user' | 'workspace';
  readonly filtered: boolean;
  readonly installedPath: string | null;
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

function stableSkillId(skill: Skill): string {
  return `${skill.sourceInfo.scope}:${skill.sourceInfo.source}:${skill.name}`;
}

function toSkillCandidate(skill: Skill): SkillCandidateDto {
  return {
    id: stableSkillId(skill),
    name: skill.name,
    description: skill.description,
    source: skill.sourceInfo.source,
    scope: skill.sourceInfo.scope === 'project' ? 'workspace' : 'user',
    available: true,
  };
}

async function isDirectory(path: string): Promise<boolean> {
  try {
    return (await stat(path)).isDirectory();
  } catch {
    return false;
  }
}

export class ResourceCatalogService {
  constructor(
    private readonly config: RuntimeConfig,
    private readonly workspaceStore: WorkspaceStore,
    private readonly trustService: WorkspaceTrustService,
  ) {}

  private createLoader(cwd: string, trusted: boolean) {
    const settings = SettingsManager.create(cwd, this.config.agentDir);
    settings.setProjectTrusted(trusted);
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
    const { packages, loader } = this.createLoader(cwd, trusted);
    await loader.reload();
    const skills = loader.getSkills();
    const extensions = loader.getExtensions();
    const configured = packages.listConfiguredPackages();
    return {
      skills: skills.skills.map((skill) => ({
        id: stableSkillId(skill),
        kind: 'skill',
        name: skill.name,
        description: skill.description,
        source: skill.sourceInfo.source,
        scope: skill.sourceInfo.scope === 'project' ? 'workspace' : 'user',
        origin: skill.sourceInfo.origin,
        enabled: true,
        path: skill.filePath,
      })),
      extensions: extensions.extensions.map((extension) => ({
        id: `${extension.sourceInfo.scope}:${extension.sourceInfo.source}:${extension.path}`,
        kind: 'extension',
        name: extension.sourceInfo.source,
        description: extension.sourceInfo.source,
        source: extension.sourceInfo.source,
        scope: extension.sourceInfo.scope === 'project' ? 'workspace' : 'user',
        origin: extension.sourceInfo.origin,
        enabled: true,
        path: extension.path,
      })),
      packages: configured.map((item) => ({
        source: item.source,
        scope: item.scope === 'project' ? 'workspace' : 'user',
        filtered: item.filtered,
        installedPath: item.installedPath ?? null,
      })),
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
