import { mkdir, readFile, unlink, writeFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';
import {
  DefaultResourceLoader,
  SettingsManager,
} from '@earendil-works/pi-coding-agent';

import type { RuntimeConfig } from '../config.js';
import type { AssistantStore } from '../database/assistant-store.js';
import { resolveAssistantDefaults } from '../agent/assistant-config.js';
import type { WorkspaceStore } from '../database/workspace-store.js';
import { isDirectory } from '../fs-utils.js';
import { ServiceError } from '../settings/provider-service.js';
import type { WorkspaceTrustService } from '../workspace/trust-service.js';

export interface GlobalPromptsDto {
  readonly appendSystem: string;
  readonly appendSystemPath: string;
  readonly systemOverride: string;
  readonly systemOverridePath: string;
  readonly personalRules: string;
  readonly personalRulesPath: string;
}

export interface PromptTemplateDto {
  readonly name: string;
  readonly command: string;
  readonly description: string;
  readonly argumentHint?: string;
  readonly content: string;
  readonly scope: 'user' | 'workspace';
  readonly filePath: string;
  readonly editable: boolean;
}

export interface PromptLayerDto {
  readonly kind:
    | 'system_override'
    | 'append_system'
    | 'personal_rules'
    | 'project_context'
    | 'assistant_prompt';
  readonly label: string;
  readonly sourcePath?: string;
  readonly content: string;
  readonly charCount: number;
}

export interface PromptPreviewDto {
  readonly layers: PromptLayerDto[];
  readonly composedPreview: string;
  readonly totalChars: number;
}

const TEMPLATE_NAME_RE = /^[a-zA-Z0-9][a-zA-Z0-9_-]{0,63}$/;
const RESERVED_COMMAND_NAMES = new Set(['new', 'name', 'compact']);

async function readOptionalFile(path: string): Promise<string> {
  try {
    return await readFile(path, 'utf8');
  } catch (error) {
    if (error instanceof Error && 'code' in error && error.code === 'ENOENT') {
      return '';
    }
    throw error;
  }
}

async function writeOrRemoveFile(path: string, content: string): Promise<void> {
  if (content.trim() === '') {
    try {
      await unlink(path);
    } catch (error) {
      if (!(
        error instanceof Error &&
        'code' in error &&
        error.code === 'ENOENT'
      )) {
        throw error;
      }
    }
    return;
  }
  await writeFile(path, content, 'utf8');
}

function parseFrontmatterArgumentHint(rawFile: string): string | undefined {
  const match = rawFile.match(/^---\r?\n([\s\S]*?)\r?\n---/);
  if (!match) return undefined;
  const line = match[1]
    .split(/\r?\n/)
    .find((l) => /^\s*argument-hint\s*:/i.test(l));
  if (!line) return undefined;
  const raw = line.replace(/^\s*argument-hint\s*:/i, '').trim();
  const unquoted = raw.replace(/^["']|["']$/g, '').trim();
  return unquoted || undefined;
}

function serializeTemplateFile(options: {
  description?: string;
  argumentHint?: string;
  content: string;
}): string {
  const headerLines: string[] = [];
  const desc = options.description?.trim() ?? '';
  const hint = options.argumentHint?.trim() ?? '';
  if (desc) headerLines.push(`description: ${JSON.stringify(desc)}`);
  if (hint) headerLines.push(`argument-hint: ${JSON.stringify(hint)}`);
  const body = options.content.replace(/^\r?\n+/, '');
  if (headerLines.length === 0) return `${body}\n`;
  return `---\n${headerLines.join('\n')}\n---\n${body}\n`;
}

export class PromptService {
  constructor(
    private readonly config: RuntimeConfig,
    private readonly workspaceStore: WorkspaceStore,
    private readonly assistantStore: AssistantStore,
    private readonly trustService: WorkspaceTrustService,
  ) {}

  private globalPaths() {
    return {
      appendSystemPath: join(this.config.agentDir, 'APPEND_SYSTEM.md'),
      systemOverridePath: join(this.config.agentDir, 'SYSTEM.md'),
      personalRulesPath: join(this.config.agentDir, 'AGENTS.md'),
      promptsDir: join(this.config.agentDir, 'prompts'),
    };
  }

  async getGlobalPrompts(): Promise<GlobalPromptsDto> {
    const paths = this.globalPaths();
    const [appendSystem, systemOverride, personalRules] = await Promise.all([
      readOptionalFile(paths.appendSystemPath),
      readOptionalFile(paths.systemOverridePath),
      readOptionalFile(paths.personalRulesPath),
    ]);
    return {
      appendSystem,
      appendSystemPath: paths.appendSystemPath,
      systemOverride,
      systemOverridePath: paths.systemOverridePath,
      personalRules,
      personalRulesPath: paths.personalRulesPath,
    };
  }

  async updateGlobalPrompts(input: {
    appendSystem?: string;
    systemOverride?: string;
    personalRules?: string;
  }): Promise<GlobalPromptsDto> {
    const paths = this.globalPaths();
    if (input.appendSystem !== undefined) {
      await writeOrRemoveFile(paths.appendSystemPath, input.appendSystem);
    }
    if (input.systemOverride !== undefined) {
      await writeOrRemoveFile(paths.systemOverridePath, input.systemOverride);
    }
    if (input.personalRules !== undefined) {
      await writeOrRemoveFile(paths.personalRulesPath, input.personalRules);
    }
    return this.getGlobalPrompts();
  }

  private async resolveWorkspaceContext(workspaceId?: string): Promise<{
    cwd: string;
    isWorkspace: boolean;
    trusted: boolean;
  }> {
    if (!workspaceId) {
      return {
        cwd: this.config.freeChatDir,
        isWorkspace: false,
        trusted: false,
      };
    }
    const workspace = this.workspaceStore.getById(workspaceId);
    if (!workspace) {
      throw new ServiceError(404, 'workspace_not_found', '未找到工作区');
    }
    const available = await isDirectory(workspace.path);
    return {
      cwd: available ? workspace.path : this.config.freeChatDir,
      isWorkspace: available,
      trusted: available && this.trustService.isPathTrusted(workspace.path),
    };
  }

  async listTemplates(workspaceId?: string): Promise<PromptTemplateDto[]> {
    const ctx = await this.resolveWorkspaceContext(workspaceId);
    const settingsManager = SettingsManager.create(
      ctx.cwd,
      this.config.agentDir,
    );
    settingsManager.setProjectTrusted(ctx.isWorkspace && ctx.trusted);
    const loader = new DefaultResourceLoader({
      cwd: ctx.cwd,
      agentDir: this.config.agentDir,
      settingsManager,
      noExtensions: true,
      noSkills: true,
      noPromptTemplates: false,
      noThemes: true,
      noContextFiles: true,
      packageCommandOutput: 'capture',
    });
    await loader.reload();
    const promptsDirResolved = resolve(this.globalPaths().promptsDir);
    const results: PromptTemplateDto[] = [];
    for (const item of loader.getPrompts().prompts) {
      const raw = await readOptionalFile(item.filePath);
      const isUser = resolve(item.filePath).startsWith(promptsDirResolved);
      results.push({
        name: item.name,
        command: `/${item.name}`,
        description: item.description,
        argumentHint: parseFrontmatterArgumentHint(raw),
        content: item.content,
        scope: item.sourceInfo.scope === 'project' ? 'workspace' : 'user',
        filePath: item.filePath,
        editable: isUser,
      });
    }
    return results;
  }

  async saveTemplate(options: {
    name: string;
    description?: string;
    argumentHint?: string;
    content: string;
    mustExist?: boolean;
  }): Promise<PromptTemplateDto> {
    const cleanName = options.name.trim();
    if (!TEMPLATE_NAME_RE.test(cleanName)) {
      throw new ServiceError(
        400,
        'invalid_template_name',
        '模板名仅支持字母、数字、连字符和下划线（1–64 字符）',
      );
    }
    if (RESERVED_COMMAND_NAMES.has(cleanName.toLowerCase())) {
      throw new ServiceError(
        400,
        'reserved_template_name',
        `模板名 /${cleanName} 与内置命令冲突`,
      );
    }
    if (!options.content.trim()) {
      throw new ServiceError(
        400,
        'empty_template_content',
        '提示词模板正文不能为空',
      );
    }
    const { promptsDir } = this.globalPaths();
    await mkdir(promptsDir, { recursive: true });
    const filePath = join(promptsDir, `${cleanName}.md`);
    const payload = serializeTemplateFile({
      description: options.description,
      argumentHint: options.argumentHint,
      content: options.content,
    });
    if (options.mustExist) {
      const existing = await readOptionalFile(filePath);
      if (!existing) {
        throw new ServiceError(404, 'template_not_found', '未找到指定模板');
      }
      await writeFile(filePath, payload, 'utf8');
    } else {
      try {
        await writeFile(filePath, payload, { encoding: 'utf8', flag: 'wx' });
      } catch (error) {
        if (
          error instanceof Error &&
          'code' in error &&
          error.code === 'EEXIST'
        ) {
          throw new ServiceError(
            409,
            'template_exists',
            `提示词模板 /${cleanName} 已存在`,
          );
        }
        throw error;
      }
    }
    const templates = await this.listTemplates();
    const saved = templates.find((t) => t.name === cleanName);
    if (!saved) {
      throw new ServiceError(500, 'template_save_failed', '模板写入后未能读取');
    }
    return saved;
  }

  async deleteTemplate(name: string): Promise<void> {
    const cleanName = name.trim();
    if (!TEMPLATE_NAME_RE.test(cleanName)) {
      throw new ServiceError(400, 'invalid_template_name', '无效的模板名称');
    }
    const filePath = join(this.globalPaths().promptsDir, `${cleanName}.md`);
    try {
      await unlink(filePath);
    } catch (error) {
      if (
        error instanceof Error &&
        'code' in error &&
        error.code === 'ENOENT'
      ) {
        throw new ServiceError(404, 'template_not_found', '未找到指定模板');
      }
      throw error;
    }
  }

  async buildPreview(options: {
    workspaceId?: string;
    assistantId?: string;
  }): Promise<PromptPreviewDto> {
    const ctx = await this.resolveWorkspaceContext(options.workspaceId);
    const assistant = resolveAssistantDefaults(
      options.assistantId,
      this.assistantStore,
    );
    const settingsManager = SettingsManager.create(
      ctx.cwd,
      this.config.agentDir,
    );
    settingsManager.setProjectTrusted(ctx.isWorkspace && ctx.trusted);
    const agentDirResolved = resolve(this.config.agentDir);
    const loader = new DefaultResourceLoader({
      cwd: ctx.cwd,
      agentDir: this.config.agentDir,
      settingsManager,
      noExtensions: true,
      noSkills: true,
      noPromptTemplates: true,
      noThemes: true,
      noContextFiles: false,
      agentsFilesOverride: ctx.isWorkspace
        ? undefined
        : (current) => ({
            agentsFiles: current.agentsFiles.filter((file) =>
              resolve(file.path).startsWith(agentDirResolved),
            ),
          }),
      packageCommandOutput: 'capture',
    });
    await loader.reload();

    const layers: PromptLayerDto[] = [];
    const sysPrompt = loader.getSystemPrompt();
    if (sysPrompt?.trim()) {
      layers.push({
        kind: 'system_override',
        label: '全局基础提示词覆盖（SYSTEM.md）',
        sourcePath: loader.getSystemPromptSource()?.path,
        content: sysPrompt,
        charCount: sysPrompt.length,
      });
    }
    const appendSources = loader.getAppendSystemPromptSources();
    loader.getAppendSystemPrompt().forEach((text, index) => {
      if (!text.trim()) return;
      layers.push({
        kind: 'append_system',
        label: '全局附加提示词（APPEND_SYSTEM.md）',
        sourcePath: appendSources[index]?.path,
        content: text,
        charCount: text.length,
      });
    });
    for (const file of loader.getAgentsFiles().agentsFiles) {
      if (!file.content.trim()) continue;
      const isPersonal = resolve(file.path).startsWith(agentDirResolved);
      layers.push({
        kind: isPersonal ? 'personal_rules' : 'project_context',
        label: isPersonal ? '个人规则与偏好（AGENTS.md）' : '工作区项目规则',
        sourcePath: file.path,
        content: file.content,
        charCount: file.content.length,
      });
    }
    if (assistant.systemPrompt.trim()) {
      layers.push({
        kind: 'assistant_prompt',
        label: `助手角色指令（${assistant.name}）`,
        content: assistant.systemPrompt,
        charCount: assistant.systemPrompt.length,
      });
    }
    const composedPreview = layers
      .map((l) => `### ${l.label}\n${l.content.trim()}`)
      .join('\n\n');
    return {
      layers,
      composedPreview,
      totalChars: layers.reduce((sum, item) => sum + item.charCount, 0),
    };
  }
}
