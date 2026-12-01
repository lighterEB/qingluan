import { readFile, writeFile } from 'node:fs/promises';

import type { Api, Model } from '@earendil-works/pi-ai';
import type { ModelRuntime } from '@earendil-works/pi-coding-agent';

import {
  modelKey,
  type AppSettingsSnapshot,
  type CustomProviderInput,
  type ThinkingLevelSetting,
} from '../database/settings-store.js';

const ALL_THINKING_LEVELS: readonly ThinkingLevelSetting[] = [
  'off',
  'minimal',
  'low',
  'medium',
  'high',
  'xhigh',
];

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
}

export interface ModelSummary {
  readonly providerId: string;
  readonly modelId: string;
  readonly name: string;
  readonly api: string;
  readonly isCustom: boolean;
  readonly enabled: boolean;
  readonly available: boolean;
  readonly reasoning: boolean;
  readonly supportsImages: boolean;
  readonly thinkingLevels: ThinkingLevelSetting[];
  readonly contextWindow: number;
  readonly maxTokens: number;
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

export function computeThinkingLevels(
  model: Model<Api>,
): ThinkingLevelSetting[] {
  if (!model.reasoning) return ['off'];
  const map = model.thinkingLevelMap;
  if (!map) return [...ALL_THINKING_LEVELS];
  return ALL_THINKING_LEVELS.filter((level) => map[level] !== null);
}

function buildThinkingMap(
  reasoning: boolean,
  levels?: ThinkingLevelSetting[],
): Record<string, string | null> | undefined {
  if (!reasoning || !levels || levels.length === 0) return undefined;
  const allowed = new Set<ThinkingLevelSetting>(levels);
  const map: Record<string, string | null> = {};
  for (const level of ALL_THINKING_LEVELS) {
    if (level === 'off') continue;
    map[level] = allowed.has(level) ? level : null;
  }
  return map;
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
  };
}

export function mapModelSummary(params: {
  readonly model: Model<Api>;
  readonly isCustom: boolean;
  readonly enabled: boolean;
  readonly configured: boolean;
}): ModelSummary {
  const { model, isCustom, enabled, configured } = params;
  return {
    providerId: model.provider,
    modelId: model.id,
    name: model.name,
    api: model.api,
    isCustom,
    enabled,
    available: enabled && configured,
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
      modelCount: models.length,
      lastCheck: checkResults.get(provider.id) ?? null,
    });
  });
}

export function buildModelSummaries(
  modelRuntime: ModelRuntime,
  settings: AppSettingsSnapshot,
  customMap: Record<string, CustomProviderInput>,
): ModelSummary[] {
  const disabledProviders = new Set(settings.disabledProviders);
  const disabledModels = new Set(settings.disabledModels);
  return modelRuntime.getModels().map((model) => {
    const enabled =
      !disabledProviders.has(model.provider) &&
      !disabledModels.has(modelKey(model.provider, model.id));
    const auth = modelRuntime.getProviderAuthStatus(model.provider);
    const custom = customMap[model.provider];
    return mapModelSummary({
      model,
      isCustom: Boolean(custom?.models.some((m) => m.id === model.id)),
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
    await readFile(modelsPath, 'utf8');
  } catch {
    await writeModelsJson(modelsPath, customProviders);
  }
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
        thinkingLevelMap: buildThinkingMap(m.reasoning, m.thinkingLevels),
        input: m.supportsImages ? ['text', 'image'] : ['text'],
        contextWindow: m.contextWindow,
        maxTokens: m.maxTokens,
        cost: { input: 0, output: 0, cacheRead: 0, cacheWrite: 0 },
      })),
    };
  }
  await writeFile(modelsPath, JSON.stringify({ providers }, null, 2), 'utf8');
}
