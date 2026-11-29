import { stat } from 'node:fs/promises';
import { resolve } from 'node:path';

import {
  DefaultPackageManager,
  SettingsManager,
} from '@earendil-works/pi-coding-agent';

import type { RuntimeConfig } from '../config.js';
import type { WorkspaceStore } from '../database/workspace-store.js';
import { ServiceError } from '../settings/provider-service.js';

export interface ResourceScopeInput {
  readonly workspaceId?: string;
  readonly scope: 'user' | 'workspace';
}

export interface InstallResourceInput extends ResourceScopeInput {
  readonly source: string;
  readonly local?: boolean;
}

export interface ToggleResourceInput extends ResourceScopeInput {
  readonly kind: 'skill' | 'extension';
  readonly path: string;
  readonly enabled: boolean;
}

async function isDirectory(path: string): Promise<boolean> {
  try {
    return (await stat(path)).isDirectory();
  } catch {
    return false;
  }
}

export class ResourceService {
  constructor(
    private readonly config: RuntimeConfig,
    private readonly workspaceStore: WorkspaceStore,
  ) {}

  async install(input: InstallResourceInput): Promise<void> {
    const source = input.source.trim();
    if (!source) {
      throw new ServiceError(400, 'invalid_source', '资源来源不能为空');
    }
    const local = input.local ?? this.isLocalPath(source);
    const resolvedSource = local ? resolve(source) : source;
    if (local && !(await isDirectory(resolvedSource))) {
      throw new ServiceError(400, 'source_not_found', '本地资源目录不存在');
    }
    const { cwd, settings } = this.scopeSettings(input);
    const packages = this.createPackageManager(cwd, settings);
    try {
      await packages.installAndPersist(resolvedSource, {
        local: input.scope === 'workspace',
      });
      await settings.flush();
    } catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      throw new ServiceError(400, 'install_failed', `安装失败：${message}`);
    }
  }

  async remove(input: InstallResourceInput): Promise<void> {
    const source = input.source.trim();
    if (!source) {
      throw new ServiceError(400, 'invalid_source', '资源来源不能为空');
    }
    const local = input.local ?? this.isLocalPath(source);
    const resolvedSource = local ? resolve(source) : source;
    const { cwd, settings } = this.scopeSettings(input);
    const packages = this.createPackageManager(cwd, settings);
    const removed = await packages.removeAndPersist(resolvedSource, {
      local: input.scope === 'workspace',
    });
    if (!removed) {
      throw new ServiceError(404, 'package_not_found', '未找到已安装的资源包');
    }
    await settings.flush();
  }

  async toggle(input: ToggleResourceInput): Promise<void> {
    const { settings } = this.scopeSettings(input);
    const current = this.readPaths(
      input.kind === 'skill'
        ? settings.getSkillPaths()
        : settings.getExtensionPaths(),
    );
    const pattern = `!${resolve(input.path)}`;
    const next = input.enabled
      ? current.filter((item) => item !== pattern)
      : [...current.filter((item) => item !== pattern), pattern];
    if (input.kind === 'skill') {
      settings.setSkillPaths(next);
    } else {
      settings.setExtensionPaths(next);
    }
    await settings.flush();
  }

  private createPackageManager(
    cwd: string,
    settings: SettingsManager,
  ): DefaultPackageManager {
    return new DefaultPackageManager({
      cwd,
      agentDir: this.config.agentDir,
      settingsManager: settings,
      commandOutput: 'capture',
    });
  }

  private isLocalPath(source: string): boolean {
    return (
      source.startsWith('/') ||
      source.startsWith('./') ||
      source.startsWith('../') ||
      /^[A-Za-z]:[\\/]/.test(source)
    );
  }

  private scopeSettings(input: ResourceScopeInput): {
    cwd: string;
    settings: SettingsManager;
  } {
    if (input.scope === 'user') {
      return {
        cwd: this.config.freeChatDir,
        settings: SettingsManager.create(
          this.config.freeChatDir,
          this.config.agentDir,
        ),
      };
    }
    const workspace = input.workspaceId
      ? this.workspaceStore.getById(input.workspaceId)
      : this.workspaceStore.list()[0];
    if (!workspace) {
      throw new ServiceError(400, 'workspace_required', '请先选择工作区');
    }
    return {
      cwd: workspace.path,
      settings: SettingsManager.create(workspace.path, this.config.agentDir),
    };
  }

  private readPaths(values: readonly string[]): string[] {
    return values.filter((item) => typeof item === 'string');
  }
}
