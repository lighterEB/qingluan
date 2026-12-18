import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import type { McpServerConfig } from '@earendil-works/pi-mcp';

import { ServiceError } from '../settings/provider-service.js';

export type McpExposure = 'codemode' | 'deferred' | 'direct' | 'hidden';
export type McpProtocol = 'auto' | '2026-07-28';

export interface McpOAuthConfig {
  readonly clientId?: string;
  readonly clientSecret?: string;
  readonly callbackPort?: number;
  readonly callbackUrl?: string;
  readonly scope?: string;
  readonly clientName?: string;
  readonly clientRegistration?: 'auto' | 'cimd' | 'dcr';
  readonly authServerMetadataUrl?: string;
}

export interface McpServerConfigEntry {
  readonly type?: 'stdio' | 'http' | 'streamable-http';
  readonly command?: string;
  readonly args?: string[];
  readonly env?: Record<string, string>;
  readonly cwd?: string;
  readonly url?: string;
  readonly headers?: Record<string, string>;
  readonly oauth?: McpOAuthConfig;
  readonly auth?: { readonly provider: string };
  readonly description?: string;
  readonly enabled?: boolean;
  readonly timeout?: number;
  readonly protocol?: McpProtocol;
  readonly exposure?: McpExposure;
  readonly toolExposure?: Record<string, McpExposure>;
}

export interface McpFileDocument {
  readonly $schema?: string;
  readonly mcpServers?: Record<string, McpServerConfigEntry>;
  readonly autoEnableCodemode?: boolean;
}

const SERVER_NAME_RE = /^[A-Za-z0-9_-]{1,64}$/;
const VALID_EXPOSURES = new Set<McpExposure>([
  'codemode',
  'deferred',
  'direct',
  'hidden',
]);

export function assertValidServerName(name: string): string {
  const clean = name.trim();
  if (!SERVER_NAME_RE.test(clean)) {
    throw new ServiceError(
      400,
      'invalid_mcp_name',
      '服务名称仅支持字母、数字、连字符和下划线（1–64 字符）',
    );
  }
  return clean;
}

function normalizeStringMap(
  value: unknown,
  field: string,
): Record<string, string> | undefined {
  if (value === undefined) return undefined;
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    throw new ServiceError(
      400,
      'invalid_mcp_config',
      `${field} 必须是键值对对象`,
    );
  }
  const out: Record<string, string> = {};
  for (const [k, v] of Object.entries(value)) {
    if (typeof v !== 'string') {
      throw new ServiceError(
        400,
        'invalid_mcp_config',
        `${field}.${k} 必须是字符串`,
      );
    }
    out[k] = v;
  }
  return out;
}

function normalizeExposure(value: unknown, field: string): McpExposure {
  if (typeof value === 'string' && VALID_EXPOSURES.has(value as McpExposure)) {
    return value as McpExposure;
  }
  throw new ServiceError(
    400,
    'invalid_mcp_config',
    `${field} 仅支持 codemode / deferred / direct / hidden`,
  );
}

function normalizeToolExposure(
  value: unknown,
): Record<string, McpExposure> | undefined {
  if (value === undefined) return undefined;
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    throw new ServiceError(
      400,
      'invalid_mcp_config',
      'toolExposure 必须是工具名到暴露档位的映射',
    );
  }
  const out: Record<string, McpExposure> = {};
  for (const [k, v] of Object.entries(value)) {
    out[k] = normalizeExposure(v, `toolExposure.${k}`);
  }
  return out;
}

function normalizeOAuth(value: unknown): McpOAuthConfig | undefined {
  if (value === undefined) return undefined;
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    throw new ServiceError(400, 'invalid_mcp_config', 'oauth 必须是对象');
  }
  const raw = value as Record<string, unknown>;
  const oauth: McpOAuthConfig = {
    ...(typeof raw.clientId === 'string' && raw.clientId.trim()
      ? { clientId: raw.clientId.trim() }
      : {}),
    ...(typeof raw.clientSecret === 'string' && raw.clientSecret
      ? { clientSecret: raw.clientSecret }
      : {}),
    ...(typeof raw.callbackPort === 'number' &&
    Number.isInteger(raw.callbackPort) &&
    raw.callbackPort > 0
      ? { callbackPort: raw.callbackPort }
      : {}),
    ...(typeof raw.callbackUrl === 'string' && raw.callbackUrl.trim()
      ? { callbackUrl: raw.callbackUrl.trim() }
      : {}),
    ...(typeof raw.scope === 'string' && raw.scope.trim()
      ? { scope: raw.scope.trim() }
      : {}),
    ...(typeof raw.clientName === 'string' && raw.clientName.trim()
      ? { clientName: raw.clientName.trim() }
      : {}),
    ...(raw.clientRegistration === 'auto' ||
    raw.clientRegistration === 'cimd' ||
    raw.clientRegistration === 'dcr'
      ? { clientRegistration: raw.clientRegistration }
      : {}),
    ...(typeof raw.authServerMetadataUrl === 'string' &&
    raw.authServerMetadataUrl.trim()
      ? { authServerMetadataUrl: raw.authServerMetadataUrl.trim() }
      : {}),
  };
  return Object.keys(oauth).length > 0 ? oauth : undefined;
}

function normalizeAuth(value: unknown): { provider: string } | undefined {
  if (value === undefined) return undefined;
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    throw new ServiceError(400, 'invalid_mcp_config', 'auth 必须是对象');
  }
  const provider = (value as Record<string, unknown>).provider;
  if (typeof provider !== 'string' || !provider.trim()) {
    throw new ServiceError(
      400,
      'invalid_mcp_config',
      'auth.provider 必须是非空字符串',
    );
  }
  return { provider: provider.trim() };
}

type McpServerType = 'stdio' | 'http' | 'streamable-http';

function normalizeServerEndpoint(
  raw: Record<string, unknown>,
  allowProjectOverride: boolean,
): {
  type?: McpServerType;
  command?: string;
  url?: string;
} {
  const rawType = typeof raw.type === 'string' ? raw.type.trim() : undefined;
  if (rawType === 'sse') {
    throw new ServiceError(
      400,
      'unsupported_mcp_transport',
      '不支持旧版 SSE 传输，请改用 Streamable HTTP（type: "streamable-http" 或 "http"）',
    );
  }
  if (
    rawType !== undefined &&
    rawType !== 'stdio' &&
    rawType !== 'http' &&
    rawType !== 'streamable-http'
  ) {
    throw new ServiceError(
      400,
      'invalid_mcp_config',
      `不支持的传输类型：${rawType}`,
    );
  }

  const command =
    typeof raw.command === 'string' && raw.command.trim()
      ? raw.command.trim()
      : undefined;
  const url =
    typeof raw.url === 'string' && raw.url.trim() ? raw.url.trim() : undefined;

  if (command && url) {
    throw new ServiceError(
      400,
      'invalid_mcp_config',
      '同一 MCP 服务不能同时配置 command 与 url',
    );
  }
  if (!command && !url && !allowProjectOverride) {
    throw new ServiceError(
      400,
      'invalid_mcp_config',
      '请配置 stdio 的 command 或 Streamable HTTP 的 url',
    );
  }
  if (url && !/^https?:\/\/\S/.test(url)) {
    throw new ServiceError(
      400,
      'invalid_mcp_config',
      'HTTP 服务地址必须以 http:// 或 https:// 开头',
    );
  }
  return {
    ...(rawType ? { type: rawType } : {}),
    ...(command ? { command } : {}),
    ...(url ? { url } : {}),
  };
}

export function normalizeMcpServerEntry(
  raw: Record<string, unknown>,
  options: { allowProjectOverride?: boolean } = {},
): McpServerConfigEntry {
  const { type, command, url } = normalizeServerEndpoint(
    raw,
    options.allowProjectOverride === true,
  );

  const args = Array.isArray(raw.args)
    ? raw.args.map((a) => String(a))
    : undefined;
  const env = normalizeStringMap(raw.env, 'env');
  const headers = normalizeStringMap(raw.headers, 'headers');
  const oauth = normalizeOAuth(raw.oauth);
  const auth = normalizeAuth(raw.auth);
  const toolExposure = normalizeToolExposure(raw.toolExposure);
  const exposure =
    raw.exposure !== undefined
      ? normalizeExposure(raw.exposure, 'exposure')
      : undefined;
  const protocol: McpProtocol | undefined =
    raw.protocol === '2026-07-28' || raw.protocol === 'auto'
      ? raw.protocol
      : undefined;
  const timeout =
    typeof raw.timeout === 'number' && raw.timeout > 0
      ? raw.timeout
      : undefined;

  const entry: McpServerConfigEntry = {
    ...(type ? { type } : {}),
    ...(command ? { command } : {}),
    ...(args && args.length > 0 ? { args } : {}),
    ...(env && Object.keys(env).length > 0 ? { env } : {}),
    ...(typeof raw.cwd === 'string' && raw.cwd.trim()
      ? { cwd: raw.cwd.trim() }
      : {}),
    ...(url ? { url } : {}),
    ...(headers && Object.keys(headers).length > 0 ? { headers } : {}),
    ...(oauth ? { oauth } : {}),
    ...(auth ? { auth } : {}),
    ...(typeof raw.description === 'string' && raw.description.trim()
      ? { description: raw.description.trim() }
      : {}),
    ...(typeof raw.enabled === 'boolean' ? { enabled: raw.enabled } : {}),
    ...(timeout !== undefined ? { timeout } : {}),
    ...(protocol ? { protocol } : {}),
    ...(exposure ? { exposure } : {}),
    ...(toolExposure && Object.keys(toolExposure).length > 0
      ? { toolExposure }
      : {}),
  };
  return entry;
}

function isEmptyConfigValue(value: unknown): boolean {
  if (value === null) return true;
  if (typeof value === 'string') return value.trim() === '';
  if (Array.isArray(value)) return value.length === 0;
  if (typeof value === 'object') return Object.keys(value).length === 0;
  return false;
}

/**
 * 字段级合并更新：省略的字段保留原值，null 或空字符串/空数组/空对象显式清空。
 * 敏感字段（env、headers、oauth 等）由既有配置保留，不要求客户端回传。
 */
export function mergeMcpServerEntry(
  existing: McpServerConfigEntry,
  patch: Record<string, unknown>,
  options: { allowProjectOverride?: boolean } = {},
): McpServerConfigEntry {
  const merged: Record<string, unknown> = { ...existing };
  for (const [key, value] of Object.entries(patch)) {
    if (value === undefined) continue;
    if (isEmptyConfigValue(value)) {
      delete merged[key];
    } else {
      merged[key] = value;
    }
  }
  return normalizeMcpServerEntry(merged, options);
}

export function parseMcpImportPayload(
  rawText: string,
): Record<string, McpServerConfigEntry> {
  let parsed: unknown;
  try {
    parsed = JSON.parse(rawText);
  } catch {
    throw new ServiceError(400, 'invalid_json', 'JSON 格式无效，无法解析');
  }
  if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
    throw new ServiceError(400, 'invalid_mcp_config', '需要提供 JSON 对象');
  }
  const obj = parsed as Record<string, unknown>;
  const container =
    obj.mcpServers &&
    typeof obj.mcpServers === 'object' &&
    !Array.isArray(obj.mcpServers)
      ? (obj.mcpServers as Record<string, unknown>)
      : obj;
  const entries: Record<string, McpServerConfigEntry> = {};
  for (const [rawName, rawCfg] of Object.entries(container)) {
    if (rawName === '$schema' || rawName === 'autoEnableCodemode') continue;
    const name = assertValidServerName(rawName);
    if (!rawCfg || typeof rawCfg !== 'object' || Array.isArray(rawCfg)) {
      throw new ServiceError(
        400,
        'invalid_mcp_config',
        `服务 ${name} 的配置必须是对象`,
      );
    }
    entries[name] = normalizeMcpServerEntry(rawCfg as Record<string, unknown>);
  }
  if (Object.keys(entries).length === 0) {
    throw new ServiceError(400, 'empty_mcp_import', '未找到可导入的 MCP 服务');
  }
  return entries;
}

export interface RuntimeLoadedMcpServerEntry {
  name: string;
  config: McpServerConfig;
  source: string;
  scope: 'global' | 'project';
  override?: string;
}

function readJsonFileSync(path: string): McpFileDocument | null {
  if (!existsSync(path)) return null;
  try {
    const parsed = JSON.parse(readFileSync(path, 'utf8')) as McpFileDocument;
    return parsed && typeof parsed === 'object' ? parsed : null;
  } catch {
    return null;
  }
}

export function loadRuntimeMcpConfig(options: {
  agentDir: string;
  cwd: string;
  projectTrusted: boolean;
}): {
  servers: RuntimeLoadedMcpServerEntry[];
  autoEnableCodemode: boolean;
  errors: string[];
  projectConfig?: string;
} {
  const userPath = join(options.agentDir, 'mcp.json');
  const userDoc = readJsonFileSync(userPath);
  const byName = new Map<string, RuntimeLoadedMcpServerEntry>();
  let autoEnableCodemode = userDoc?.autoEnableCodemode ?? true;

  for (const [name, raw] of Object.entries(userDoc?.mcpServers ?? {})) {
    if (!raw || (!raw.command && !raw.url)) continue;
    byName.set(name, {
      name,
      config: raw as unknown as McpServerConfig,
      source: userPath,
      scope: 'global',
    });
  }

  let projectConfig: string | undefined;
  if (options.projectTrusted) {
    projectConfig = join(options.cwd, '.pi', 'mcp.json');
    const projDoc = readJsonFileSync(projectConfig);
    if (typeof projDoc?.autoEnableCodemode === 'boolean') {
      autoEnableCodemode = projDoc.autoEnableCodemode;
    }
    for (const [name, raw] of Object.entries(projDoc?.mcpServers ?? {})) {
      if (!raw) continue;
      const existing = byName.get(name);
      if (!raw.command && !raw.url && existing) {
        byName.set(name, {
          ...existing,
          config: {
            ...existing.config,
            ...(raw.enabled !== undefined ? { enabled: raw.enabled } : {}),
            ...(raw.exposure !== undefined ? { exposure: raw.exposure } : {}),
            ...(raw.toolExposure !== undefined
              ? { toolExposure: raw.toolExposure }
              : {}),
          } as McpServerConfig,
          override: projectConfig,
        });
      } else if (raw.command || raw.url) {
        byName.set(name, {
          name,
          config: raw as unknown as McpServerConfig,
          source: projectConfig,
          scope: 'project',
        });
      }
    }
  }

  return {
    servers: [...byName.values()],
    autoEnableCodemode,
    errors: [],
    ...(projectConfig ? { projectConfig } : {}),
  };
}
