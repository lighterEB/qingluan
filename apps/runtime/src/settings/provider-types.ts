import { randomUUID } from 'node:crypto';
import { mkdir, readFile, rename, unlink, writeFile } from 'node:fs/promises';
import { dirname, join } from 'node:path';

import {
  getSupportedThinkingLevels,
  type Api,
  type Model,
} from '@earendil-works/pi-ai';
import type { ModelRuntime } from '@earendil-works/pi-coding-agent';

import {
  modelKey,
  type AppSettingsSnapshot,
  type CustomProviderInput,
  type CustomModelInput,
  type ModelCompatibility,
  type ModelDirectoryProtocol,
  type ThinkingLevelSetting,
} from '../database/settings-store.js';

import {
  buildCatalogReferences,
  type CatalogReference,
} from './model-capabilities.js';

const ALL_THINKING_LEVELS: readonly ThinkingLevelSetting[] = [
  'off',
  'minimal',
  'low',
  'medium',
  'high',
  'xhigh',
  'max',
];
const MAX_THINKING_MAP_VALUE_LENGTH = 128;

export interface ProviderCheckResult {
  readonly ok: boolean;
  readonly statusCode: number | null;
  readonly latencyMs: number;
  readonly message: string;
  readonly checkedAt: string;
}

export interface ProviderSummary {
  readonly id: string;
  readonly name: string;
  readonly isCustom: boolean;
  readonly enabled: boolean;
  readonly api: string | null;
  readonly baseUrl: string | null;
  readonly configured: boolean;
  readonly authSource: string | null;
  readonly modelCount: number;
  readonly lastCheck: ProviderCheckResult | null;
  readonly directoryProtocol?: ModelDirectoryProtocol;
  readonly directoryRefreshedAt?: string;
}

export interface ModelSummary {
  readonly providerId: string;
  readonly modelId: string;
  readonly name: string;
  readonly api: string;
  readonly isCustom: boolean;
  readonly managed: boolean;
  readonly enabled: boolean;
  readonly available: boolean;
  readonly reasoning: boolean;
  readonly supportsImages: boolean;
  readonly thinkingLevels: ThinkingLevelSetting[];
  readonly contextWindow: number;
  readonly maxTokens: number;
  readonly discovered: boolean;
  readonly directoryMissing: boolean;
  readonly capabilitySource: 'pi' | 'directory' | 'manual' | 'unconfirmed';
  /** 目录解析出能力的字段，界面据此说明哪些值来自目录。 */
  readonly capabilitiesFromDirectory?: boolean;
  readonly catalogReference?: CatalogReference;
  readonly thinkingLevelMap?: Partial<Record<ThinkingLevelSetting, string>>;
  readonly compat?: ModelCompatibility;
}

export class ServiceError extends Error {
  constructor(
    readonly statusCode: number,
    readonly code: string,
    message: string,
  ) {
    super(message);
  }
}

export function validateModelLimits(
  contextWindow: number,
  maxTokens: number,
): void {
  if (
    !Number.isSafeInteger(contextWindow) ||
    !Number.isSafeInteger(maxTokens) ||
    contextWindow <= 0 ||
    maxTokens <= 0 ||
    maxTokens > contextWindow
  ) {
    throw new ServiceError(
      400,
      'invalid_model_limits',
      '请输入有效的上下文与最大输出上限，且最大输出不能超过上下文',
    );
  }
}

export function validateThinkingLevel(level: string): ThinkingLevelSetting {
  if (!ALL_THINKING_LEVELS.includes(level as ThinkingLevelSetting)) {
    throw new ServiceError(400, 'invalid_thinking_level', '无效的思考档位');
  }
  return level as ThinkingLevelSetting;
}

export function validateModelThinkingConfig(
  input: Pick<CustomModelInput, 'thinkingLevels' | 'thinkingLevelMap'>,
): void {
  for (const level of input.thinkingLevels ?? []) {
    validateThinkingLevel(level);
  }
  for (const [level, mapped] of Object.entries(input.thinkingLevelMap ?? {})) {
    validateThinkingLevel(level);
    if (
      typeof mapped !== 'string' ||
      mapped.length === 0 ||
      mapped.length > MAX_THINKING_MAP_VALUE_LENGTH
    ) {
      throw new ServiceError(
        400,
        'invalid_thinking_level',
        '无效的思考档位映射',
      );
    }
  }
}

export function validateModelConfig(
  input: Pick<
    CustomModelInput,
    'contextWindow' | 'maxTokens' | 'thinkingLevels' | 'thinkingLevelMap'
  >,
): void {
  validateModelLimits(input.contextWindow, input.maxTokens);
  validateModelThinkingConfig(input);
}

export function validateProviderBaseUrl(rawUrl: string): string {
  const trimmed = rawUrl.trim().replace(/\/+$/, '');
  let parsed: URL;
  try {
    parsed = new URL(trimmed);
  } catch {
    throw new ServiceError(400, 'invalid_url', '服务地址格式无效');
  }
  if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
    throw new ServiceError(
      400,
      'invalid_url',
      '服务地址仅支持 http 或 https 协议',
    );
  }
  if (parsed.username || parsed.password || parsed.search || parsed.hash) {
    throw new ServiceError(
      400,
      'invalid_url',
      '服务地址不能包含凭据、查询参数或片段',
    );
  }
  return trimmed;
}

export function directoryProtocolFor(provider: {
  api: string;
  directoryProtocol?: ModelDirectoryProtocol;
}): ModelDirectoryProtocol {
  return (
    provider.directoryProtocol ??
    (provider.api === 'anthropic-messages' ? 'anthropic' : 'openai')
  );
}

export function computeThinkingLevels(
  model: Model<Api>,
): ThinkingLevelSetting[] {
  return getSupportedThinkingLevels(model);
}

function buildThinkingMap(
  model: CustomModelInput,
): Record<string, string | null> | undefined {
  if (!model.reasoning) return undefined;
  const allowed = new Set(
    model.thinkingLevels ?? ['off', 'minimal', 'low', 'medium', 'high'],
  );
  allowed.add('off');
  return Object.fromEntries(
    ALL_THINKING_LEVELS.filter(
      (level) => level !== 'off' || model.thinkingLevelMap?.off !== undefined,
    ).map((level) => [
      level,
      allowed.has(level) ? (model.thinkingLevelMap?.[level] ?? level) : null,
    ]),
  );
}

function modelCompatibility(
  api: string,
  compat?: ModelCompatibility,
): ModelCompatibility | undefined {
  if (!compat) return undefined;
  if (api === 'openai-completions') {
    return {
      supportsDeveloperRole: compat.supportsDeveloperRole,
      supportsStore: compat.supportsStore,
      supportsReasoningEffort: compat.supportsReasoningEffort,
      supportsUsageInStreaming: compat.supportsUsageInStreaming,
      maxTokensField: compat.maxTokensField,
    };
  }
  if (api === 'openai-responses') {
    return {
      supportsDeveloperRole: compat.supportsDeveloperRole,
      supportsMaxOutputTokens: compat.supportsMaxOutputTokens,
    };
  }
  return undefined;
}

export function mapProviderSummary(params: {
  readonly id: string;
  readonly providerName?: string;
  readonly custom?: CustomProviderInput;
  readonly enabled: boolean;
  readonly api: string | null;
  readonly baseUrl: string | null;
  readonly configured: boolean;
  readonly authSource: string | null;
  readonly modelCount: number;
  readonly lastCheck: ProviderCheckResult | null;
}): ProviderSummary {
  return {
    id: params.id,
    name: params.custom?.name ?? params.providerName ?? params.id,
    isCustom: Boolean(params.custom),
    enabled: params.enabled,
    api: params.custom?.api ?? params.api,
    baseUrl: params.custom?.baseUrl ?? params.baseUrl,
    configured: params.configured,
    authSource: params.authSource,
    modelCount: params.modelCount,
    lastCheck: params.lastCheck,
    directoryProtocol: params.custom
      ? directoryProtocolFor(params.custom)
      : undefined,
    directoryRefreshedAt: params.custom?.directoryRefreshedAt,
  };
}

export function mapModelSummary(params: {
  readonly model: Model<Api>;
  readonly isCustom: boolean;
  readonly managed: boolean;
  readonly enabled: boolean;
  readonly configured: boolean;
  readonly discovered?: boolean;
  readonly directoryMissing?: boolean;
  readonly record?: CustomModelInput;
  readonly catalogReference?: CatalogReference;
}): ModelSummary {
  const { model, isCustom, enabled, configured } = params;
  return {
    providerId: model.provider,
    modelId: model.id,
    name: model.name,
    api: model.api,
    isCustom,
    managed: params.managed,
    enabled,
    available: enabled && configured && !params.directoryMissing,
    discovered: params.discovered ?? false,
    directoryMissing: params.directoryMissing ?? false,
    capabilitySource: !isCustom
      ? 'pi'
      : params.record?.capabilitiesConfirmed || !params.record?.discovered
        ? 'manual'
        : params.record?.capabilitiesFromDirectory
          ? 'directory'
          : 'unconfirmed',
    catalogReference: params.catalogReference,
    capabilitiesFromDirectory: params.record?.capabilitiesFromDirectory,
    thinkingLevelMap: params.record?.thinkingLevelMap,
    compat: modelCompatibility(model.api, params.record?.compat),
    reasoning: model.reasoning,
    supportsImages: model.input.includes('image'),
    thinkingLevels: computeThinkingLevels(model),
    contextWindow: model.contextWindow,
    maxTokens: model.maxTokens,
  };
}

export function buildProviderSummaries(
  modelRuntime: ModelRuntime,
  disabledProviders: readonly string[],
  customMap: Record<string, CustomProviderInput>,
  checkResults: ReadonlyMap<string, ProviderCheckResult>,
  managedBuiltin: ReadonlySet<string>,
): ProviderSummary[] {
  const disabled = new Set(disabledProviders);
  return modelRuntime.getProviders().map((provider) => {
    const models = modelRuntime.getModels(provider.id);
    const authStatus = modelRuntime.getProviderAuthStatus(provider.id);
    return mapProviderSummary({
      id: provider.id,
      providerName: provider.name,
      custom: customMap[provider.id],
      enabled: !disabled.has(provider.id),
      api: models[0]?.api ?? null,
      baseUrl: models[0]?.baseUrl ?? null,
      configured: authStatus.configured,
      authSource: authStatus.source ?? null,
      modelCount:
        customMap[provider.id]?.models.length ??
        models.filter((m) => managedBuiltin.has(modelKey(provider.id, m.id)))
          .length,
      lastCheck: checkResults.get(provider.id) ?? null,
    });
  });
}

export function buildModelSummaries(
  modelRuntime: ModelRuntime,
  settings: AppSettingsSnapshot,
  customMap: Record<string, CustomProviderInput>,
  managedBuiltin: ReadonlySet<string>,
): ModelSummary[] {
  const disabledProviders = new Set(settings.disabledProviders);
  const disabledModels = new Set(settings.disabledModels);
  const models = modelRuntime.getModels();
  const references = buildCatalogReferences(models, customMap);
  return models.map((model) => {
    const auth = modelRuntime.getProviderAuthStatus(model.provider);
    const custom = customMap[model.provider];
    const record = custom?.models.find((m) => m.id === model.id);
    const key = modelKey(model.provider, model.id);
    const managed = Boolean(record) || managedBuiltin.has(key);
    const enabled =
      managed &&
      !disabledProviders.has(model.provider) &&
      !disabledModels.has(key);
    return mapModelSummary({
      model,
      isCustom: Boolean(record),
      managed,
      discovered: record?.discovered,
      directoryMissing: record?.directoryMissing,
      record,
      catalogReference: record
        ? (references.get(JSON.stringify([model.api, model.id])) ?? undefined)
        : undefined,
      enabled,
      configured: auth.configured,
    });
  });
}

export async function ensureModelsJson(
  modelsPath: string,
  customProviders: Record<string, CustomProviderInput>,
): Promise<void> {
  try {
    const raw = await readFile(modelsPath, 'utf8');
    const parsed = JSON.parse(raw) as unknown;
    if (
      typeof parsed === 'object' &&
      parsed !== null &&
      'providers' in parsed
    ) {
      return;
    }
  } catch {
    // Missing or unreadable models.json — rewrite from authoritative SQLite snapshot.
  }
  await writeModelsJson(modelsPath, customProviders);
}

export async function writeModelsJson(
  modelsPath: string,
  customProviders: Record<string, CustomProviderInput>,
): Promise<void> {
  const providers: Record<string, unknown> = {};
  for (const [id, custom] of Object.entries(customProviders)) {
    providers[id] = {
      baseUrl: custom.baseUrl,
      api: custom.api,
      models: custom.models.map((m) => ({
        id: m.id,
        name: m.name,
        reasoning: m.reasoning,
        thinkingLevelMap: buildThinkingMap(m),
        compat: modelCompatibility(custom.api, m.compat),
        input: m.supportsImages ? ['text', 'image'] : ['text'],
        contextWindow: m.contextWindow,
        maxTokens: m.maxTokens,
        cost: { input: 0, output: 0, cacheRead: 0, cacheWrite: 0 },
      })),
    };
  }
  const dir = dirname(modelsPath);
  await mkdir(dir, { recursive: true });
  const tmpPath = join(dir, `.models-${process.pid}-${randomUUID()}.tmp`);
  try {
    await writeFile(tmpPath, JSON.stringify({ providers }, null, 2), 'utf8');
    await rename(tmpPath, modelsPath);
  } catch (error) {
    await unlink(tmpPath).catch(() => {});
    throw error;
  }
}
