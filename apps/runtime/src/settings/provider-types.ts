import { readFile, writeFile } from 'node:fs/promises';

import type { Api, Model } from '@earendil-works/pi-ai';
import type { ProviderConfig } from '@earendil-works/pi-coding-agent';

import type {
  CustomProviderInput,
  ThinkingLevelSetting,
} from '../database/settings-store.js';

export const ALL_THINKING_LEVELS: readonly ThinkingLevelSetting[] = [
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

export function buildThinkingMap(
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

export function toProviderConfig(custom: CustomProviderInput): ProviderConfig {
  return {
    name: custom.name,
    api: custom.api as Api,
    baseUrl: custom.baseUrl,
    models: custom.models.map((m) => ({
      id: m.id,
      name: m.name,
      api: custom.api as Api,
      baseUrl: custom.baseUrl,
      reasoning: m.reasoning,
      thinkingLevelMap: buildThinkingMap(m.reasoning, m.thinkingLevels),
      input: m.supportsImages ? ['text', 'image'] : ['text'],
      contextWindow: m.contextWindow,
      maxTokens: m.maxTokens,
      cost: { input: 0, output: 0, cacheRead: 0, cacheWrite: 0 },
    })),
  };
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
