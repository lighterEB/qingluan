import { stat } from 'node:fs/promises';
import { isAbsolute, relative, resolve, sep, extname } from 'node:path';

import {
  DefaultPackageManager,
  SettingsManager,
  loadSkills,
  type ResolvedResource,
} from '@earendil-works/pi-coding-agent';

import type { AssistantStore } from '../database/assistant-store.js';
import { configurePackageCommand } from './package-command.js';
import { packageSkillMatcher, skillStableId } from './skill-identity.js';
import {
  isDirectResourcePath,
  localResourcePaths,
  setLocalResourcePaths,
  withoutResourcePath,
  type LocalResourceKind,
} from './local-resource-paths.js';
import type { RuntimeConfig } from '../config.js';
import type { WorkspaceStore } from '../database/workspace-store.js';
import { isDirectory } from '../fs-utils.js';
import { ServiceError } from '../settings/provider-service.js';
import type { WorkspaceTrustService } from '../workspace/trust-service.js';

export interface ResourceScopeInput {
  readonly workspaceId?: string;
  readonly scope: 'user' | 'workspace';
}

export interface InstallResourceInput extends ResourceScopeInput {
  readonly source: string;
  readonly local?: boolean;
}

export interface LocalResourceInput extends ResourceScopeInput {
  readonly kind: LocalResourceKind;
  readonly path: string;
}

export interface ToggleResourceInput extends ResourceScopeInput {
  readonly kind: 'skill' | 'extension';
  readonly path: string;
  readonly enabled: boolean;
  readonly source?: string;
}

export class ResourceService {
  constructor(
    private readonly config: RuntimeConfig,
    private readonly workspaceStore: WorkspaceStore,
    private readonly trustService: WorkspaceTrustService,
    private readonly assistantStore: AssistantStore,
  ) {}

  async install(input: InstallResourceInput): Promise<void> {
    const { cwd, settings } = await this.scopeSettings(input);
    const source = await this.installSource(input, cwd);
    const packages = this.createPackageManager(cwd, settings);
    const scope = input.scope === 'workspace' ? 'project' : 'user';
    if (
      packages
        .listConfiguredPackages()
        .some(
          (item) =>
            item.scope === scope &&
            item.installedPath !== undefined &&
            (item.source === source ||
              (input.local !== false && item.installedPath === source)),
        )
    ) {
      return;
    }
    try {
      await packages.installAndPersist(source, {
        local: input.scope === 'workspace',
      });
      await settings.flush();
    } catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      throw new ServiceError(400, 'install_failed', `安装失败：${message}`);
    }
  }

  async remove(input: InstallResourceInput): Promise<string[]> {
    const { cwd, settings } = await this.scopeSettings(input);
    const packages = this.createPackageManager(cwd, settings);
    const scope = input.scope === 'workspace' ? 'project' : 'user';
    const source = input.source.trim();
    const configured = packages
      .listConfiguredPackages()
      .find(
        (item) =>
          item.scope === scope &&
          (item.source === source || item.installedPath === source),
      );
    if (!configured) {
      throw new ServiceError(404, 'package_not_found', '未找到已安装的资源包');
    }
    // Pi stores local references relative to their settings directory.
    const removalSource =
      configured.source.startsWith('npm:') ||
      this.isGitSource(configured.source)
        ? configured.source
        : resolve(
            scope === 'project' ? resolve(cwd, '.pi') : this.config.agentDir,
            configured.source,
          );
    const root =
      configured.installedPath ??
      (scope === 'project'
        ? this.isGitSource(configured.source) ||
          configured.source.startsWith('npm:')
          ? resolve(cwd, '.pi')
          : removalSource
        : undefined);
    const matches = packageSkillMatcher(scope, configured.source, root);
    const removed = await packages.removeAndPersist(removalSource, {
      local: input.scope === 'workspace',
    });
    if (!removed) {
      throw new ServiceError(404, 'package_not_found', '未找到已安装的资源包');
    }
    await settings.flush();
    return this.assistantStore.removeSkillReferences(matches);
  }

  async importLocal(input: LocalResourceInput): Promise<void> {
    const { cwd, settings } = await this.scopeSettings(input);
    if (!isAbsolute(input.path))
      throw new ServiceError(400, 'invalid_source', '请选择本地资源文件');
    const path = resolve(input.path);
    const extension = extname(path).toLowerCase();
    if (
      !(await stat(path).catch(() => null))?.isFile() ||
      (input.kind === 'skill'
        ? extension !== '.md'
        : !['.ts', '.js'].includes(extension))
    ) {
      throw new ServiceError(
        400,
        'invalid_source',
        '请选择有效的技能 Markdown 或扩展 TypeScript/JavaScript 文件',
      );
    }
    if (
      input.kind === 'skill' &&
      !loadSkills({
        cwd,
        agentDir: this.config.agentDir,
        skillPaths: [path],
        includeDefaults: false,
      }).skills.length
    ) {
      throw new ServiceError(400, 'invalid_skill', '技能文件未通过检查');
    }
    const project = input.scope === 'workspace';
    const base = project ? resolve(cwd, '.pi') : this.config.agentDir;
    const entries = localResourcePaths(settings, project, input.kind);
    const resolved = await this.createPackageManager(cwd, settings).resolve(
      async () => 'skip',
    );
    const resources =
      input.kind === 'skill' ? resolved.skills : resolved.extensions;
    if (
      resources.some(
        (item) =>
          item.metadata.scope === (project ? 'project' : 'user') &&
          resolve(item.path) === path,
      ) ||
      entries.some((entry) => isDirectResourcePath(entry, base, path))
    )
      return;
    setLocalResourcePaths(settings, project, input.kind, [...entries, path]);
    await settings.flush();
  }

  async removeLocal(input: LocalResourceInput): Promise<string[]> {
    const { cwd, settings } = await this.scopeSettings(input);
    if (!isAbsolute(input.path))
      throw new ServiceError(400, 'invalid_source', '请选择已导入的本地资源');
    const path = resolve(input.path);
    const project = input.scope === 'workspace';
    const base = project ? resolve(cwd, '.pi') : this.config.agentDir;
    const entries = localResourcePaths(settings, project, input.kind);
    if (!entries.some((entry) => isDirectResourcePath(entry, base, path))) {
      throw new ServiceError(
        404,
        'resource_not_imported',
        '仅可移除手工导入的文件引用',
      );
    }
    const skill =
      input.kind === 'skill'
        ? loadSkills({
            cwd,
            agentDir: this.config.agentDir,
            skillPaths: [path],
            includeDefaults: false,
          }).skills[0]
        : undefined;
    setLocalResourcePaths(
      settings,
      project,
      input.kind,
      withoutResourcePath(entries, base, path),
    );
    await settings.flush();
    if (!skill) return [];
    const id = skillStableId(
      project ? 'project' : 'user',
      'local',
      skill.name,
      path,
    );
    return this.assistantStore.removeSkillReferences(
      (candidate) => candidate === id,
    );
  }

  async toggle(input: ToggleResourceInput): Promise<void> {
    const { cwd, settings } = await this.scopeSettings(input);
    const packages = this.createPackageManager(cwd, settings);
    const resolved = await packages.resolve(async () => 'skip');
    const kind = input.kind === 'skill' ? 'skills' : 'extensions';
    const scope = input.scope === 'workspace' ? 'project' : 'user';
    const resource = resolved[kind].find(
      (item) =>
        item.metadata.scope === scope &&
        resolve(item.path) === resolve(input.path) &&
        (input.source === undefined || item.metadata.source === input.source),
    );
    if (!resource || resource.path.startsWith('builtin:')) {
      throw new ServiceError(404, 'resource_not_found', '未找到可管理的资源');
    }
    if (resource.enabled === input.enabled) return;
    if (resource.metadata.origin === 'package') {
      this.togglePackageResource(settings, resource, kind, input.enabled);
    } else {
      this.toggleTopLevelResource(settings, resource, kind, input.enabled);
    }
    await settings.flush();
  }

  private togglePackageResource(
    settings: SettingsManager,
    resource: ResolvedResource,
    kind: 'skills' | 'extensions',
    enabled: boolean,
  ): void {
    const project = resource.metadata.scope === 'project';
    const scoped = project
      ? settings.getProjectSettings()
      : settings.getGlobalSettings();
    const packages = [...(scoped.packages ?? [])];
    const index = packages.findIndex(
      (item) =>
        (typeof item === 'string' ? item : item.source) ===
        resource.metadata.source,
    );
    const root = resource.metadata.packageRoot;
    if (index < 0 || !root) {
      throw new ServiceError(
        404,
        'package_not_found',
        '未找到资源所属的扩展包',
      );
    }
    const original = packages[index];
    const entry =
      typeof original === 'string' ? { source: original } : { ...original };
    const path = relative(root, resource.path).split(sep).join('/');
    const current = entry[kind];
    // Pi treats an empty filter as "load none"; retain that meaning when enabling one resource.
    const patterns =
      current?.length === 0 && enabled
        ? [path]
        : [
            ...(current ?? []).filter(
              (pattern) => pattern !== `+${path}` && pattern !== `-${path}`,
            ),
            `${enabled ? '+' : '-'}${path}`,
          ];
    packages[index] = { ...entry, [kind]: patterns };
    if (project) settings.setProjectPackages(packages);
    else settings.setPackages(packages);
  }

  private toggleTopLevelResource(
    settings: SettingsManager,
    resource: ResolvedResource,
    kind: 'skills' | 'extensions',
    enabled: boolean,
  ): void {
    const project = resource.metadata.scope === 'project';
    const scoped = project
      ? settings.getProjectSettings()
      : settings.getGlobalSettings();
    const path = resource.path;
    const current = scoped[kind] ?? [];
    const next = [
      ...current.filter(
        (item) =>
          item !== `!${path}` && item !== `-${path}` && item !== `+${path}`,
      ),
      `${enabled ? '+' : '-'}${path}`,
    ];
    if (kind === 'skills') {
      if (project) settings.setProjectSkillPaths(next);
      else settings.setSkillPaths(next);
    } else {
      if (project) settings.setProjectExtensionPaths(next);
      else settings.setExtensionPaths(next);
    }
  }

  private createPackageManager(
    cwd: string,
    settings: SettingsManager,
  ): DefaultPackageManager {
    configurePackageCommand(settings);
    return new DefaultPackageManager({
      cwd,
      agentDir: this.config.agentDir,
      settingsManager: settings,
      commandOutput: 'capture',
    });
  }

  private isGitSource(source: string): boolean {
    return /^(git:|https?:\/\/|ssh:\/\/|git@)/.test(source);
  }

  private async installSource(
    input: InstallResourceInput,
    cwd: string,
  ): Promise<string> {
    const source = input.source.trim();
    if (!source) {
      throw new ServiceError(400, 'invalid_source', '资源来源不能为空');
    }
    const local =
      input.local ?? (!source.startsWith('npm:') && !this.isGitSource(source));
    if (local) {
      const path = isAbsolute(source) ? resolve(source) : resolve(cwd, source);
      if (!(await isDirectory(path))) {
        throw new ServiceError(400, 'source_not_found', '本地资源目录不存在');
      }
      return path;
    }
    if (!source.startsWith('npm:') && !this.isGitSource(source)) {
      throw new ServiceError(
        400,
        'invalid_source',
        '请输入 npm 或 Git 扩展包来源',
      );
    }
    if (
      source.startsWith('npm:') &&
      !/^npm:(?:@[a-z0-9][a-z0-9._-]*\/)?[a-z0-9][a-z0-9._-]*(?:@[a-zA-Z0-9.*^~<>=+| -]+)?$/.test(
        source,
      )
    ) {
      throw new ServiceError(
        400,
        'invalid_source',
        '请输入 npm 包名及可选版本',
      );
    }
    return source.startsWith('git@') ? `git:${source}` : source;
  }

  private async scopeSettings(
    input: ResourceScopeInput,
  ): Promise<{ cwd: string; settings: SettingsManager }> {
    if (input.scope === 'user') {
      const cwd = this.config.freeChatDir;
      const settings = SettingsManager.create(cwd, this.config.agentDir);
      settings.setProjectTrusted(false);
      return { cwd, settings };
    }
    const workspace =
      input.workspaceId && this.workspaceStore.getById(input.workspaceId);
    if (!workspace) {
      throw new ServiceError(400, 'workspace_required', '请先选择工作区');
    }
    if (!(await isDirectory(workspace.path))) {
      throw new ServiceError(400, 'workspace_missing', '工作区目录已不存在');
    }
    if (!this.trustService.isPathTrusted(workspace.path)) {
      throw new ServiceError(409, 'workspace_untrusted', '请先信任该工作区');
    }
    const settings = SettingsManager.create(
      workspace.path,
      this.config.agentDir,
    );
    settings.setProjectTrusted(true);
    return { cwd: workspace.path, settings };
  }
}
