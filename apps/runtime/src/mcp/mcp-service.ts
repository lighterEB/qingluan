import { randomUUID } from 'node:crypto';
import { mkdir, readFile, rename, unlink, writeFile } from 'node:fs/promises';
import { dirname, join, resolve } from 'node:path';
import {
  McpClient,
  StdioTransport,
  StreamableHttpTransport,
} from '@earendil-works/pi-mcp';

import type { RuntimeConfig } from '../config.js';
import {
  SETTINGS_KEYS,
  type SettingsStore,
} from '../database/settings-store.js';
import type { WorkspaceStore } from '../database/workspace-store.js';
import { isDirectory } from '../fs-utils.js';
import { ServiceError } from '../settings/provider-service.js';
import type { WorkspaceTrustService } from '../workspace/trust-service.js';
import {
  assertValidServerName,
  mergeMcpServerEntry,
  normalizeMcpServerEntry,
  parseMcpImportPayload,
  type McpExposure,
  type McpFileDocument,
  type McpServerConfigEntry,
} from './mcp-config.js';

export interface McpServerItemDto {
  readonly name: string;
  readonly scope: 'user' | 'workspace';
  readonly transport: 'stdio' | 'http';
  readonly enabled: boolean;
  readonly exposure: McpExposure;
  readonly description: string;
  readonly command?: string;
  readonly args: string[];
  readonly envKeys: string[];
  readonly cwd?: string;
  readonly url?: string;
  readonly headerKeys: string[];
  readonly timeout: number;
  readonly protocol: 'auto' | '2026-07-28';
  readonly toolExposure: Record<string, McpExposure>;
  readonly configPath: string;
}

export interface McpSettingsDto {
  readonly autoEnableCodemode: boolean;
  readonly codemodeMode: 'on' | 'only';
  readonly codemodeInlineBudget: number;
}

export interface McpProbeResultDto {
  readonly ok: boolean;
  readonly latencyMs: number;
  readonly serverName?: string;
  readonly serverVersion?: string;
  readonly tools: Array<{
    readonly name: string;
    readonly description: string;
  }>;
  readonly error?: string;
}

const MCP_SCHEMA_URL = 'https://pi.dev/schemas/mcp.schema.json';

async function readMcpFile(path: string): Promise<McpFileDocument> {
  try {
    const text = await readFile(path, 'utf8');
    const parsed = JSON.parse(text) as McpFileDocument;
    return parsed && typeof parsed === 'object' ? parsed : {};
  } catch (error) {
    if (error instanceof Error && 'code' in error && error.code === 'ENOENT') {
      return {};
    }
    throw error;
  }
}

async function writeMcpFile(path: string, doc: McpFileDocument): Promise<void> {
  const dir = dirname(path);
  await mkdir(dir, { recursive: true });
  const payload: McpFileDocument = {
    $schema: doc.$schema ?? MCP_SCHEMA_URL,
    ...(doc.autoEnableCodemode !== undefined
      ? { autoEnableCodemode: doc.autoEnableCodemode }
      : {}),
    mcpServers: doc.mcpServers ?? {},
  };
  const tmpPath = join(dir, `.mcp-${process.pid}-${randomUUID()}.tmp`);
  try {
    await writeFile(tmpPath, `${JSON.stringify(payload, null, 2)}\n`, 'utf8');
    await rename(tmpPath, path);
  } catch (error) {
    await unlink(tmpPath).catch(() => {});
    throw error;
  }
}

function toDto(
  name: string,
  entry: McpServerConfigEntry,
  scope: 'user' | 'workspace',
  configPath: string,
): McpServerItemDto {
  return {
    name,
    scope,
    transport: entry.url ? 'http' : 'stdio',
    enabled: entry.enabled !== false,
    exposure: entry.exposure ?? 'codemode',
    description: entry.description ?? '',
    ...(entry.command ? { command: entry.command } : {}),
    args: entry.args ?? [],
    envKeys: Object.keys(entry.env ?? {}),
    ...(entry.cwd ? { cwd: entry.cwd } : {}),
    ...(entry.url ? { url: entry.url } : {}),
    headerKeys: Object.keys(entry.headers ?? {}),
    timeout: entry.timeout ?? 60,
    protocol: entry.protocol ?? 'auto',
    toolExposure: entry.toolExposure ?? {},
    configPath,
  };
}

export class McpService {
  private readonly fileLocks = new Map<string, Promise<void>>();

  constructor(
    private readonly config: RuntimeConfig,
    private readonly workspaceStore: WorkspaceStore,
    private readonly trustService: WorkspaceTrustService,
    private readonly settingsStore: SettingsStore,
  ) {}

  private async withFileLock<T>(
    filePath: string,
    operation: () => Promise<T>,
  ): Promise<T> {
    const key = resolve(filePath);
    const previous = this.fileLocks.get(key) ?? Promise.resolve();
    let release!: () => void;
    const current = new Promise<void>((resolveLock) => {
      release = resolveLock;
    });
    const tail = previous.then(() => current);
    this.fileLocks.set(key, tail);
    await previous;
    try {
      return await operation();
    } finally {
      release();
      if (this.fileLocks.get(key) === tail) {
        this.fileLocks.delete(key);
      }
    }
  }

  private userMcpPath(): string {
    return join(this.config.agentDir, 'mcp.json');
  }

  private async resolveWorkspaceMcpPath(
    workspaceId: string,
    requireTrusted: boolean,
  ): Promise<{ path: string; cwd: string; trusted: boolean } | null> {
    const ws = this.workspaceStore.getById(workspaceId);
    if (!ws) throw new ServiceError(404, 'workspace_not_found', '未找到工作区');
    if (!(await isDirectory(ws.path))) return null;
    const trusted = this.trustService.isPathTrusted(ws.path);
    if (requireTrusted && !trusted) {
      throw new ServiceError(
        403,
        'workspace_untrusted',
        '请先信任该工作区后再修改项目级 MCP 配置',
      );
    }
    return { path: join(ws.path, '.pi', 'mcp.json'), cwd: ws.path, trusted };
  }

  async list(workspaceId?: string): Promise<{
    servers: McpServerItemDto[];
    settings: McpSettingsDto;
  }> {
    const userPath = this.userMcpPath();
    const userDoc = await readMcpFile(userPath);
    const merged = new Map<string, McpServerItemDto>();
    for (const [name, entry] of Object.entries(userDoc.mcpServers ?? {})) {
      merged.set(name, toDto(name, entry, 'user', userPath));
    }
    let autoEnableCodemode = userDoc.autoEnableCodemode ?? true;
    if (workspaceId) {
      const wsCtx = await this.resolveWorkspaceMcpPath(workspaceId, false);
      if (wsCtx?.trusted) {
        const projDoc = await readMcpFile(wsCtx.path);
        if (typeof projDoc.autoEnableCodemode === 'boolean') {
          autoEnableCodemode = projDoc.autoEnableCodemode;
        }
        for (const [name, entry] of Object.entries(projDoc.mcpServers ?? {})) {
          const base = userDoc.mcpServers?.[name];
          const combined =
            !entry.command && !entry.url && base
              ? { ...base, ...entry }
              : entry;
          merged.set(name, toDto(name, combined, 'workspace', wsCtx.path));
        }
      }
    }

    const codemode = this.settingsStore.getJson<{
      mode?: 'on' | 'only';
      inlineBudget?: number;
    }>(SETTINGS_KEYS.codemodeSettings, {});
    return {
      servers: [...merged.values()],
      settings: {
        autoEnableCodemode,
        codemodeMode: codemode.mode === 'only' ? 'only' : 'on',
        codemodeInlineBudget: codemode.inlineBudget ?? 0,
      },
    };
  }

  async upsertServer(options: {
    name: string;
    scope: 'user' | 'workspace';
    workspaceId?: string;
    config: Record<string, unknown>;
  }): Promise<McpServerItemDto> {
    const cleanName = assertValidServerName(options.name);
    const targetPath = await this.targetFilePath(
      options.scope,
      options.workspaceId,
    );
    return this.withFileLock(targetPath, async () => {
      const doc = await readMcpFile(targetPath);
      const existing = doc.mcpServers?.[cleanName];
      const entry = existing
        ? mergeMcpServerEntry(existing, options.config, {
            allowProjectOverride: options.scope === 'workspace',
          })
        : normalizeMcpServerEntry(options.config, {
            allowProjectOverride: options.scope === 'workspace',
          });
      const nextServers = { ...(doc.mcpServers ?? {}), [cleanName]: entry };
      await writeMcpFile(targetPath, { ...doc, mcpServers: nextServers });
      return toDto(cleanName, entry, options.scope, targetPath);
    });
  }

  async deleteServer(options: {
    name: string;
    scope: 'user' | 'workspace';
    workspaceId?: string;
  }): Promise<void> {
    const cleanName = assertValidServerName(options.name);
    const targetPath = await this.targetFilePath(
      options.scope,
      options.workspaceId,
    );
    await this.withFileLock(targetPath, async () => {
      const doc = await readMcpFile(targetPath);
      const current = { ...(doc.mcpServers ?? {}) };
      if (!(cleanName in current)) {
        throw new ServiceError(
          404,
          'mcp_server_not_found',
          '未找到指定 MCP 服务',
        );
      }
      delete current[cleanName];
      await writeMcpFile(targetPath, { ...doc, mcpServers: current });
    });
  }

  async importJson(options: {
    rawJson: string;
    scope: 'user' | 'workspace';
    workspaceId?: string;
  }): Promise<{ imported: string[] }> {
    const parsed = parseMcpImportPayload(options.rawJson);
    const targetPath = await this.targetFilePath(
      options.scope,
      options.workspaceId,
    );
    return this.withFileLock(targetPath, async () => {
      const doc = await readMcpFile(targetPath);
      const nextServers = { ...(doc.mcpServers ?? {}), ...parsed };
      await writeMcpFile(targetPath, { ...doc, mcpServers: nextServers });
      return { imported: Object.keys(parsed) };
    });
  }

  async updateSettings(patch: {
    autoEnableCodemode?: boolean;
    codemodeMode?: 'on' | 'only';
    codemodeInlineBudget?: number;
  }): Promise<McpSettingsDto> {
    if (patch.autoEnableCodemode !== undefined) {
      const userPath = this.userMcpPath();
      await this.withFileLock(userPath, async () => {
        const doc = await readMcpFile(userPath);
        await writeMcpFile(userPath, {
          ...doc,
          autoEnableCodemode: patch.autoEnableCodemode,
        });
      });
    }
    const current = this.settingsStore.getJson<{
      mode?: 'on' | 'only';
      inlineBudget?: number;
    }>(SETTINGS_KEYS.codemodeSettings, {});
    const next = {
      mode: patch.codemodeMode ?? current.mode ?? 'on',
      inlineBudget:
        patch.codemodeInlineBudget !== undefined
          ? Math.max(0, Math.floor(patch.codemodeInlineBudget))
          : (current.inlineBudget ?? 0),
    };
    this.settingsStore.setJson(SETTINGS_KEYS.codemodeSettings, next);
    return (await this.list()).settings;
  }

  async probeServer(
    name: string,
    workspaceId?: string,
  ): Promise<McpProbeResultDto> {
    const cleanName = assertValidServerName(name);
    const entry = await this.findRawEntry(cleanName, workspaceId);
    if (!entry) {
      throw new ServiceError(
        404,
        'mcp_server_not_found',
        '未找到指定 MCP 服务',
      );
    }
    const started = Date.now();
    const transport = entry.url
      ? new StreamableHttpTransport({
          url: entry.url,
          ...(entry.headers ? { headers: entry.headers } : {}),
          openGetStream: false,
        })
      : new StdioTransport({
          command: entry.command!,
          args: entry.args ?? [],
          ...(entry.env ? { env: entry.env } : {}),
          ...(entry.cwd ? { cwd: entry.cwd } : {}),
          stderr: 'pipe',
        });
    const client = new McpClient({
      name: 'qingluan-probe',
      version: this.config.appVersion,
      protocol: entry.protocol ?? 'auto',
      requestTimeoutMs: 10_000,
      connectTimeoutMs: 10_000,
    });
    try {
      const init = await client.connect(transport);
      const listed = await client.listTools();
      return {
        ok: true,
        latencyMs: Date.now() - started,
        serverName: init.serverInfo?.name,
        serverVersion: init.serverInfo?.version,
        tools: listed.map((tool) => ({
          name: tool.name,
          description: tool.description ?? '',
        })),
      };
    } catch (error) {
      return {
        ok: false,
        latencyMs: Date.now() - started,
        tools: [],
        error: error instanceof Error ? error.message : String(error),
      };
    } finally {
      await client.close().catch(() => undefined);
    }
  }

  private async findRawEntry(
    name: string,
    workspaceId?: string,
  ): Promise<McpServerConfigEntry | null> {
    const userDoc = await readMcpFile(this.userMcpPath());
    let entry: McpServerConfigEntry | undefined = userDoc.mcpServers?.[name];
    if (workspaceId) {
      const wsCtx = await this.resolveWorkspaceMcpPath(workspaceId, false);
      if (wsCtx?.trusted) {
        const projDoc = await readMcpFile(wsCtx.path);
        const projEntry = projDoc.mcpServers?.[name];
        if (projEntry) {
          entry =
            !projEntry.command && !projEntry.url && entry
              ? { ...entry, ...projEntry }
              : projEntry;
        }
      }
    }
    return entry ?? null;
  }

  private async targetFilePath(
    scope: 'user' | 'workspace',
    workspaceId?: string,
  ): Promise<string> {
    if (scope === 'user') return this.userMcpPath();
    if (!workspaceId) {
      throw new ServiceError(400, 'workspace_required', '请先选择工作区');
    }
    const wsCtx = await this.resolveWorkspaceMcpPath(workspaceId, true);
    if (!wsCtx) {
      throw new ServiceError(409, 'workspace_missing', '目标工作区目录不存在');
    }
    return wsCtx.path;
  }
}
