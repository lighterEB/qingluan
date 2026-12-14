import type {
  CustomModelInput,
  CustomProviderInput,
  DirectoryModel,
  SettingsStore,
} from '../database/settings-store.js';
import {
  syncModelsJsonAndRefresh,
  type CustomProviderDeps,
} from './custom-providers.js';
import { discoverProviderModels } from './provider-discovery.js';
import { directoryProtocolFor, ServiceError } from './provider-types.js';

function getCustomProvider(
  store: SettingsStore,
  providerId: string,
): CustomProviderInput {
  const provider = store.getCustomProviders()[providerId];
  if (!provider) {
    throw new ServiceError(
      400,
      'provider_not_custom',
      '仅自定义服务商支持刷新模型目录',
    );
  }
  return provider;
}

function directoryChanged(): ServiceError {
  return new ServiceError(
    409,
    'model_directory_changed',
    '服务商配置或目录已变化，请重新获取模型',
  );
}

export function invalidateProviderDirectory(
  store: SettingsStore,
  providerId: string,
): void {
  const providers = store.getCustomProviders();
  const provider = providers[providerId];
  if (!provider?.directoryModels) return;
  providers[providerId] = {
    ...provider,
    directoryModels: undefined,
    directoryRefreshedAt: undefined,
  };
  store.setCustomProviders(providers);
}

export async function refreshProviderDirectory(
  deps: CustomProviderDeps,
  providerId: string,
  assertNotBusy: () => void,
): Promise<{
  models: DirectoryModel[];
  refreshedAt: string;
  missingCount: number;
}> {
  const before = getCustomProvider(deps.settingsStore, providerId);
  const protocol = directoryProtocolFor(before);
  const auth = await deps.modelRuntime.getAuth(providerId);
  const apiKey = auth?.auth.apiKey;
  const directory = await discoverProviderModels({
    baseUrl: before.baseUrl,
    directoryProtocol: protocol,
    apiKey,
  });
  const currentAuth = await deps.modelRuntime.getAuth(providerId);
  assertNotBusy();
  const providers = deps.settingsStore.getCustomProviders();
  const current = providers[providerId];
  if (
    !current ||
    current.baseUrl !== before.baseUrl ||
    directoryProtocolFor(current) !== protocol ||
    currentAuth?.auth.apiKey !== apiKey ||
    current.directoryRefreshedAt !== before.directoryRefreshedAt
  )
    throw directoryChanged();

  const ids = new Set(directory.map((model) => model.id));
  const registered = new Set(current.models.map((model) => model.id));
  const models = current.models.map((model) =>
    model.discovered
      ? { ...model, directoryMissing: !ids.has(model.id) }
      : model,
  );
  const refreshedAt = new Date().toISOString();
  providers[providerId] = {
    ...current,
    directoryProtocol: protocol,
    directoryModels: directory,
    directoryRefreshedAt: refreshedAt,
    models,
  };
  deps.settingsStore.setCustomProviders(providers);
  return {
    models: directory.filter((model) => !registered.has(model.id)),
    refreshedAt,
    missingCount: models.filter((model) => model.directoryMissing).length,
  };
}

export async function importDirectoryModels(
  deps: CustomProviderDeps,
  providerId: string,
  inputs: CustomModelInput[],
  refreshedAt: string,
): Promise<void> {
  const providers = deps.settingsStore.getCustomProviders();
  const provider = getCustomProvider(deps.settingsStore, providerId);
  if (
    !provider.directoryModels ||
    provider.directoryRefreshedAt !== refreshedAt
  ) {
    throw directoryChanged();
  }
  const catalog = new Map(
    provider.directoryModels.map((model) => [model.id, model]),
  );
  const registered = new Set(provider.models.map((model) => model.id));
  const imported = inputs.map((input): CustomModelInput => {
    const discovered = catalog.get(input.id);
    if (!discovered || registered.has(input.id)) throw directoryChanged();
    if (
      !Number.isSafeInteger(input.contextWindow) ||
      !Number.isSafeInteger(input.maxTokens) ||
      input.contextWindow <= 0 ||
      input.maxTokens <= 0 ||
      input.maxTokens > input.contextWindow
    ) {
      throw new ServiceError(
        400,
        'invalid_model_limits',
        '请输入有效的上下文与最大输出上限',
      );
    }
    registered.add(input.id);
    return {
      id: discovered.id,
      name: discovered.name,
      reasoning: false,
      supportsImages: false,
      thinkingLevels: ['off'],
      contextWindow: input.contextWindow,
      maxTokens: input.maxTokens,
      discovered: true,
      directoryMissing: false,
    };
  });
  providers[providerId] = {
    ...provider,
    models: [...provider.models, ...imported],
  };
  deps.settingsStore.setCustomProviders(providers);
  await syncModelsJsonAndRefresh(deps);
}
