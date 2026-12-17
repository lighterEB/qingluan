import type { ModelRuntime } from '@earendil-works/pi-coding-agent';

import type {
  CustomModelInput,
  CustomProviderInput,
  ModelDirectoryProtocol,
  SettingsStore,
} from '../database/settings-store.js';
import {
  ServiceError,
  validateModelConfig,
  validateProviderBaseUrl,
  directoryProtocolFor,
  writeModelsJson,
  type ModelSummary,
  type ProviderCheckResult,
  type ProviderSummary,
} from './provider-types.js';

const DEFAULT_PROVIDER_API = 'openai-completions';

export interface CustomProviderDeps {
  readonly modelsPath: string;
  readonly modelRuntime: ModelRuntime;
  readonly settingsStore: SettingsStore;
  readonly checkResults: Map<string, ProviderCheckResult>;
  readonly getProviderSummaryOrThrow: (providerId: string) => ProviderSummary;
  readonly listModels: () => ModelSummary[];
  readonly setApiKey: (
    providerId: string,
    apiKey: string,
  ) => Promise<ProviderSummary>;
}

export async function syncModelsJsonAndRefresh(
  deps: Pick<
    CustomProviderDeps,
    'modelsPath' | 'settingsStore' | 'modelRuntime'
  >,
): Promise<void> {
  await writeModelsJson(
    deps.modelsPath,
    deps.settingsStore.getCustomProviders(),
  );
  await deps.modelRuntime.refresh({ allowNetwork: false });
}

async function rollbackCustomProviders(
  deps: Pick<
    CustomProviderDeps,
    'modelsPath' | 'settingsStore' | 'modelRuntime'
  >,
  previousMap: Record<string, CustomProviderInput>,
  cleanupAuthProviderId?: string,
): Promise<void> {
  deps.settingsStore.setCustomProviders(previousMap);
  if (cleanupAuthProviderId) {
    try {
      await deps.modelRuntime.logout(cleanupAuthProviderId);
      await deps.modelRuntime.settleCredentialWrites();
    } catch {
      // Best-effort credential rollback.
    }
  }
  try {
    await syncModelsJsonAndRefresh(deps);
  } catch {
    // Best-effort derived models.json rollback.
  }
}

export interface AddCustomProviderInput {
  readonly id: string;
  readonly name: string;
  readonly api: string;
  readonly baseUrl: string;
  readonly directoryProtocol?: ModelDirectoryProtocol;
  readonly apiKey?: string;
  readonly models?: CustomModelInput[];
}

export interface UpdateProviderPatch {
  readonly name?: string;
  readonly api?: string;
  readonly baseUrl?: string;
  readonly directoryProtocol?: ModelDirectoryProtocol;
  readonly enabled?: boolean;
}

export async function addCustomProvider(
  deps: CustomProviderDeps,
  input: AddCustomProviderInput,
): Promise<ProviderSummary> {
  const id = input.id.trim().toLowerCase();
  if (!/^[a-z0-9][a-z0-9-_]{1,62}$/.test(id)) {
    throw new ServiceError(
      400,
      'invalid_provider_id',
      '服务商标识仅支持小写字母、数字、连字符或下划线',
    );
  }
  if (deps.modelRuntime.getProvider(id)) {
    throw new ServiceError(409, 'provider_exists', '该服务商标识已存在');
  }
  const models = (input.models ?? []).map((model) => {
    validateModelConfig(model);
    return { ...model, directoryMissing: false };
  });
  const custom: CustomProviderInput = {
    id,
    name: input.name.trim() || id,
    api: input.api.trim() || DEFAULT_PROVIDER_API,
    baseUrl: validateProviderBaseUrl(input.baseUrl),
    directoryProtocol: input.directoryProtocol ?? directoryProtocolFor(input),
    models,
  };
  const previousMap = deps.settingsStore.getCustomProviders();
  const nextMap = { ...previousMap, [id]: custom };
  deps.settingsStore.setCustomProviders(nextMap);
  try {
    await syncModelsJsonAndRefresh(deps);
    if (input.apiKey?.trim()) {
      await deps.setApiKey(id, input.apiKey.trim());
    }
    return deps.getProviderSummaryOrThrow(id);
  } catch (error) {
    await rollbackCustomProviders(deps, previousMap, id);
    throw error;
  }
}

export async function updateCustomProviderConfig(
  deps: CustomProviderDeps,
  providerId: string,
  patch: UpdateProviderPatch,
): Promise<void> {
  const previousMap = deps.settingsStore.getCustomProviders();
  const custom = previousMap[providerId];
  if (
    !custom ||
    (patch.name === undefined &&
      patch.api === undefined &&
      patch.baseUrl === undefined &&
      patch.directoryProtocol === undefined)
  ) {
    return;
  }
  const baseUrl =
    patch.baseUrl === undefined
      ? custom.baseUrl
      : validateProviderBaseUrl(patch.baseUrl);
  const directoryProtocol =
    patch.directoryProtocol ?? directoryProtocolFor(custom);
  const directoryChanged =
    baseUrl !== custom.baseUrl ||
    directoryProtocol !== directoryProtocolFor(custom);
  const updated: CustomProviderInput = {
    ...custom,
    name:
      patch.name !== undefined ? patch.name.trim() || custom.name : custom.name,
    api: patch.api !== undefined ? patch.api.trim() || custom.api : custom.api,
    baseUrl,
    directoryProtocol,
    ...(directoryChanged
      ? { directoryModels: undefined, directoryRefreshedAt: undefined }
      : {}),
  };
  deps.settingsStore.setCustomProviders({
    ...previousMap,
    [providerId]: updated,
  });
  try {
    await syncModelsJsonAndRefresh(deps);
    deps.checkResults.delete(providerId);
  } catch (error) {
    await rollbackCustomProviders(deps, previousMap);
    throw error;
  }
}

export async function deleteCustomProvider(
  deps: CustomProviderDeps,
  providerId: string,
  isBusyWithProvider: (providerId: string) => boolean,
): Promise<void> {
  const customMap = deps.settingsStore.getCustomProviders();
  if (!customMap[providerId]) {
    throw new ServiceError(
      400,
      'cannot_delete_builtin',
      '内置模型服务商不支持删除，可停用',
    );
  }
  if (isBusyWithProvider(providerId)) {
    throw new ServiceError(
      409,
      'provider_busy',
      '该服务商有任务正在运行，暂不可删除',
    );
  }
  delete customMap[providerId];
  deps.settingsStore.setCustomProviders(customMap);
  deps.settingsStore.clearDisabledProviderState(providerId);
  await deps.modelRuntime.logout(providerId);
  await deps.modelRuntime.settleCredentialWrites();
  await syncModelsJsonAndRefresh(deps);
  deps.checkResults.delete(providerId);
}

export async function addCustomModel(
  deps: CustomProviderDeps,
  providerId: string,
  modelInput: CustomModelInput,
  edit = false,
): Promise<ModelSummary> {
  const customMap = deps.settingsStore.getCustomProviders();
  const custom = customMap[providerId];
  if (!custom) {
    throw new ServiceError(
      400,
      'provider_not_custom',
      '仅兼容服务商支持添加自定义模型',
    );
  }
  const id = modelInput.id.trim();
  if (!id) {
    throw new ServiceError(400, 'invalid_model_id', '模型 ID 不能为空');
  }
  const exists = custom.models.some((m) => m.id === id);
  if (!edit && exists) {
    throw new ServiceError(409, 'model_exists', '该模型 ID 已存在');
  }
  if (edit && !exists) {
    throw new ServiceError(404, 'model_not_found', '未找到可编辑的自定义模型');
  }
  validateModelConfig(modelInput);
  const nextModel: CustomModelInput = {
    id,
    name: modelInput.name.trim() || id,
    discovered: edit
      ? custom.models.find((m) => m.id === id)?.discovered
      : false,
    directoryMissing: edit
      ? custom.models.find((m) => m.id === id)?.directoryMissing
      : false,
    reasoning: Boolean(modelInput.reasoning),
    supportsImages: Boolean(modelInput.supportsImages),
    thinkingLevels: modelInput.thinkingLevels,
    thinkingLevelMap: modelInput.thinkingLevelMap,
    compat: modelInput.compat,
    capabilitiesConfirmed: true,
    contextWindow: modelInput.contextWindow,
    maxTokens: modelInput.maxTokens,
  };
  const previousMap = deps.settingsStore.getCustomProviders();
  const nextMap = {
    ...previousMap,
    [providerId]: {
      ...custom,
      models: edit
        ? custom.models.map((m) => (m.id === id ? nextModel : m))
        : [...custom.models, nextModel],
    },
  };
  deps.settingsStore.setCustomProviders(nextMap);
  try {
    await syncModelsJsonAndRefresh(deps);
    const created = deps
      .listModels()
      .find((m) => m.providerId === providerId && m.modelId === id);
    if (!created) {
      throw new ServiceError(500, 'model_register_failed', '模型注册失败');
    }
    return created;
  } catch (error) {
    await rollbackCustomProviders(deps, previousMap);
    throw error;
  }
}

export async function deleteCustomModel(
  deps: CustomProviderDeps,
  providerId: string,
  modelId: string,
): Promise<void> {
  const customMap = deps.settingsStore.getCustomProviders();
  const custom = customMap[providerId];
  if (!custom || !custom.models.some((m) => m.id === modelId)) {
    throw new ServiceError(404, 'model_not_found', '未找到可删除的自定义模型');
  }
  customMap[providerId] = {
    ...custom,
    models: custom.models.filter((m) => m.id !== modelId),
  };
  deps.settingsStore.setCustomProviders(customMap);
  deps.settingsStore.clearDisabledModelState(providerId, modelId);
  await syncModelsJsonAndRefresh(deps);
}
