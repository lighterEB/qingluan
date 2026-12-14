import type { Api, Model } from '@earendil-works/pi-ai';
import type {
  CustomModelInput,
  CustomProviderInput,
  ThinkingLevelSetting,
} from '../database/settings-store.js';
import { getSupportedThinkingLevels } from '@earendil-works/pi-ai';

export interface CatalogReference {
  readonly providerId: string;
  readonly reasoning: boolean;
  readonly supportsImages: boolean;
  readonly contextWindow: number;
  readonly maxTokens: number;
  readonly thinkingLevels: ThinkingLevelSetting[];
  readonly thinkingLevelMap: CustomModelInput['thinkingLevelMap'];
}

export function buildCatalogReferences(
  models: readonly Model<Api>[],
  custom: Record<string, CustomProviderInput>,
): Map<string, CatalogReference | null> {
  const refs = new Map<string, CatalogReference | null>();
  for (const model of models) {
    if (custom[model.provider]) continue;
    const key = JSON.stringify([model.api, model.id]);
    if (refs.has(key)) {
      refs.set(key, null);
      continue;
    }
    const thinkingLevels = getSupportedThinkingLevels(model);
    const thinkingLevelMap = Object.fromEntries(
      thinkingLevels.flatMap((level) => {
        const value = model.thinkingLevelMap?.[level];
        return typeof value === 'string' && value !== level
          ? [[level, value]]
          : [];
      }),
    );
    refs.set(key, {
      providerId: model.provider,
      reasoning: model.reasoning,
      supportsImages: model.input.includes('image'),
      contextWindow: model.contextWindow,
      maxTokens: model.maxTokens,
      thinkingLevels,
      thinkingLevelMap,
    });
  }
  return refs;
}
