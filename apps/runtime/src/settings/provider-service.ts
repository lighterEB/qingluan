import { chmod } from 'node:fs/promises';
import { join } from 'node:path';

import type { Api, Model } from '@earendil-works/pi-ai';
import { ModelRuntime } from '@earendil-works/pi-coding-agent';

import type { RuntimeConfig } from '../config.js';
import {
  modelKey,
  type CustomModelInput,
  type CustomProviderInput,
  type SettingsStore,
} from '../database/settings-store.js';
import {
  probeProviderEndpoint,
  selectEffectiveModel,
} from './provider-probe.js';
import {
  computeThinkingLevels,
  ensureModelsJson,
  ServiceError,
  validateProviderBaseUrl,
  writeModelsJson,
  type ModelSummary,
  type ProviderCheckResult,
  type ProviderSummary,
} from './provider-types.js';

export {
  computeThinkingLevels,
  ServiceError,
  validateProviderBaseUrl,
  type ModelSummary,
  type ProviderCheckResult,
  type ProviderSummary,
} from './provider-types.js';

export class ProviderService {
  readonly modelRuntime: ModelRuntime;
  private readonly authPath: string;
  private readonly modelsPath: string;
  private readonly checkResults = new Map<string, ProviderCheckResult>();

  private constructor(
    modelRuntime: ModelRuntime,
    config: RuntimeConfig,
    private readonly settingsStore: SettingsStore,
  ) {
    this.modelRuntime = modelRuntime;
    this.authPath = join(config.agentDir, 'auth.json');
    this.modelsPath = join(config.agentDir, 'models.json');
  }

  static async create(
    config: RuntimeConfig,
    settingsStore: SettingsStore,
  ): Promise<ProviderService> {
    const modelsPath = join(config.agentDir, 'models.json');
    const authPath = join(config.agentDir, 'auth.json');
    await ensureModelsJson(modelsPath, settingsStore.getCustomProviders());
    const modelRuntime = await ModelRuntime.create({
      authPath,
      modelsPath,
      allowModelNetwork: false,
      refreshOnCreate: false,
    });
    await modelRuntime.refresh({ allowNetwork: false });
    return new ProviderService(modelRuntime, config, settingsStore);
  }

  private async syncModelsJsonAndRefresh(): Promise<void> {
    await writeModelsJson(
      this.modelsPath,
      this.settingsStore.getCustomProviders(),
    );
    await this.modelRuntime.refresh({ allowNetwork: false });
  }

  listProviders(): ProviderSummary[] {
    const disabled = new Set(
      this.settingsStore.getSnapshot().disabledProviders,
    );
    const customMap = this.settingsStore.getCustomProviders();
    return this.modelRuntime.getProviders().map((provider) => {
      const models = this.modelRuntime.getModels(provider.id);
      const custom = customMap[provider.id];
      const authStatus = this.modelRuntime.getProviderAuthStatus(provider.id);
      const firstModel = models[0];
      return {
        id: provider.id,
        name: custom?.name ?? provider.name ?? provider.id,
        isCustom: Boolean(custom),
        enabled: !disabled.has(provider.id),
        api: custom?.api ?? firstModel?.api ?? null,
        baseUrl: custom?.baseUrl ?? firstModel?.baseUrl ?? null,
        configured: authStatus.configured,
        authSource: authStatus.source ?? null,
        modelCount: models.length,
        lastCheck: this.checkResults.get(provider.id) ?? null,
      };
    });
  }

  listModels(): ModelSummary[] {
    const settings = this.settingsStore.getSnapshot();
    const disabledProviders = new Set(settings.disabledProviders);
    const disabledModels = new Set(settings.disabledModels);
    const customMap = this.settingsStore.getCustomProviders();

    return this.modelRuntime.getModels().map((model) => {
      const enabled =
        !disabledProviders.has(model.provider) &&
        !disabledModels.has(modelKey(model.provider, model.id));
      const auth = this.modelRuntime.getProviderAuthStatus(model.provider);
      const custom = customMap[model.provider];
      return {
        providerId: model.provider,
        modelId: model.id,
        name: model.name,
        api: model.api,
        isCustom: Boolean(custom?.models.some((m) => m.id === model.id)),
        enabled,
        available: enabled && auth.configured,
        reasoning: model.reasoning,
        supportsImages: model.input.includes('image'),
        thinkingLevels: computeThinkingLevels(model),
        contextWindow: model.contextWindow,
        maxTokens: model.maxTokens,
      };
    });
  }

  async addCustomProvider(input: {
    id: string;
    name: string;
    api: string;
    baseUrl: string;
    apiKey?: string;
    models?: CustomModelInput[];
  }): Promise<ProviderSummary> {
    const id = input.id.trim().toLowerCase();
    if (!/^[a-z0-9][a-z0-9-_]{1,62}$/.test(id)) {
      throw new ServiceError(
        400,
        'invalid_provider_id',
        '服务商标识仅支持小写字母、数字、连字符或下划线',
      );
    }
    if (this.modelRuntime.getProvider(id)) {
      throw new ServiceError(409, 'provider_exists', '该服务商标识已存在');
    }
    const custom: CustomProviderInput = {
      id,
      name: input.name.trim() || id,
      api: input.api.trim() || 'openai-completions',
      baseUrl: validateProviderBaseUrl(input.baseUrl),
      models: input.models ?? [],
    };
    const customMap = this.settingsStore.getCustomProviders();
    customMap[id] = custom;
    this.settingsStore.setCustomProviders(customMap);
    await this.syncModelsJsonAndRefresh();

    if (input.apiKey?.trim()) {
      await this.setApiKey(id, input.apiKey.trim());
    }
    return this.getProviderSummaryOrThrow(id);
  }

  async updateProvider(
    providerId: string,
    patch: { name?: string; api?: string; baseUrl?: string; enabled?: boolean },
  ): Promise<ProviderSummary> {
    if (!this.modelRuntime.getProvider(providerId)) {
      throw new ServiceError(404, 'provider_not_found', '未找到模型服务商');
    }
    if (typeof patch.enabled === 'boolean') {
      const disabled = new Set(
        this.settingsStore.getSnapshot().disabledProviders,
      );
      if (patch.enabled) disabled.delete(providerId);
      else disabled.add(providerId);
      this.settingsStore.setJson('disabled_providers', [...disabled]);
    }

    const customMap = this.settingsStore.getCustomProviders();
    const custom = customMap[providerId];
    if (
      custom &&
      (patch.name !== undefined ||
        patch.api !== undefined ||
        patch.baseUrl !== undefined)
    ) {
      const updated: CustomProviderInput = {
        ...custom,
        name:
          patch.name !== undefined
            ? patch.name.trim() || custom.name
            : custom.name,
        api:
          patch.api !== undefined ? patch.api.trim() || custom.api : custom.api,
        baseUrl:
          patch.baseUrl !== undefined
            ? validateProviderBaseUrl(patch.baseUrl)
            : custom.baseUrl,
      };
      customMap[providerId] = updated;
      this.settingsStore.setCustomProviders(customMap);
      await this.syncModelsJsonAndRefresh();
      this.checkResults.delete(providerId);
    }
    return this.getProviderSummaryOrThrow(providerId);
  }

  async deleteCustomProvider(
    providerId: string,
    isBusyWithProvider: (providerId: string) => boolean,
  ): Promise<void> {
    const customMap = this.settingsStore.getCustomProviders();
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
        'provider_in_use',
        '该服务商有任务正在运行，暂不可删除',
      );
    }
    delete customMap[providerId];
    this.settingsStore.setCustomProviders(customMap);
    await this.modelRuntime.logout(providerId);
    await this.modelRuntime.settleCredentialWrites();
    await this.syncModelsJsonAndRefresh();
    this.checkResults.delete(providerId);
  }

  async setApiKey(
    providerId: string,
    apiKey: string,
  ): Promise<ProviderSummary> {
    if (!this.modelRuntime.getProvider(providerId)) {
      throw new ServiceError(404, 'provider_not_found', '未找到模型服务商');
    }
    const trimmed = apiKey.trim();
    if (!trimmed) {
      throw new ServiceError(400, 'invalid_api_key', 'API Key 不能为空');
    }
    await this.modelRuntime.login(providerId, 'api_key', {
      async prompt() {
        return trimmed;
      },
      notify() {},
    });
    await this.modelRuntime.settleCredentialWrites();
    await chmod(this.authPath, 0o600).catch(() => undefined);
    this.checkResults.delete(providerId);
    return this.getProviderSummaryOrThrow(providerId);
  }

  async removeApiKey(providerId: string): Promise<ProviderSummary> {
    if (!this.modelRuntime.getProvider(providerId)) {
      throw new ServiceError(404, 'provider_not_found', '未找到模型服务商');
    }
    await this.modelRuntime.logout(providerId);
    await this.modelRuntime.settleCredentialWrites();
    this.checkResults.delete(providerId);
    return this.getProviderSummaryOrThrow(providerId);
  }

  async checkConnection(providerId: string): Promise<ProviderCheckResult> {
    const summary = this.getProviderSummaryOrThrow(providerId);
    const auth = await this.modelRuntime.getAuth(providerId);
    const result = await probeProviderEndpoint(summary, auth?.auth.apiKey);
    this.checkResults.set(providerId, result);
    return result;
  }

  async addCustomModel(
    providerId: string,
    modelInput: CustomModelInput,
  ): Promise<ModelSummary> {
    const customMap = this.settingsStore.getCustomProviders();
    const custom = customMap[providerId];
    if (!custom) {
      throw new ServiceError(
        400,
        'provider_not_custom',
        '仅兼容服务商支持添加自定义模型',
      );
    }
    const id = modelInput.id.trim();
    if (!id)
      throw new ServiceError(400, 'invalid_model_id', '模型 ID 不能为空');
    if (custom.models.some((m) => m.id === id)) {
      throw new ServiceError(409, 'model_exists', '该模型 ID 已存在');
    }
    const nextModel: CustomModelInput = {
      id,
      name: modelInput.name.trim() || id,
      reasoning: Boolean(modelInput.reasoning),
      supportsImages: Boolean(modelInput.supportsImages),
      thinkingLevels: modelInput.thinkingLevels,
      contextWindow:
        Number.isFinite(modelInput.contextWindow) &&
        modelInput.contextWindow > 0
          ? modelInput.contextWindow
          : 128_000,
      maxTokens:
        Number.isFinite(modelInput.maxTokens) && modelInput.maxTokens > 0
          ? modelInput.maxTokens
          : 8192,
    };
    const updated: CustomProviderInput = {
      ...custom,
      models: [...custom.models, nextModel],
    };
    customMap[providerId] = updated;
    this.settingsStore.setCustomProviders(customMap);
    await this.syncModelsJsonAndRefresh();
    const created = this.listModels().find(
      (m) => m.providerId === providerId && m.modelId === id,
    );
    if (!created) {
      throw new ServiceError(500, 'model_register_failed', '模型注册失败');
    }
    return created;
  }

  async deleteCustomModel(providerId: string, modelId: string): Promise<void> {
    const customMap = this.settingsStore.getCustomProviders();
    const custom = customMap[providerId];
    if (!custom || !custom.models.some((m) => m.id === modelId)) {
      throw new ServiceError(
        404,
        'model_not_found',
        '未找到可删除的自定义模型',
      );
    }
    const updated: CustomProviderInput = {
      ...custom,
      models: custom.models.filter((m) => m.id !== modelId),
    };
    customMap[providerId] = updated;
    this.settingsStore.setCustomProviders(customMap);
    await this.syncModelsJsonAndRefresh();
  }

  setModelEnabled(
    providerId: string,
    modelId: string,
    enabled: boolean,
  ): ModelSummary {
    if (!this.modelRuntime.getModel(providerId, modelId)) {
      throw new ServiceError(404, 'model_not_found', '未找到指定模型');
    }
    const disabled = new Set(this.settingsStore.getSnapshot().disabledModels);
    const key = modelKey(providerId, modelId);
    if (enabled) disabled.delete(key);
    else disabled.add(key);
    this.settingsStore.setJson('disabled_models', [...disabled]);
    const updated = this.listModels().find(
      (m) => m.providerId === providerId && m.modelId === modelId,
    );
    if (!updated)
      throw new ServiceError(404, 'model_not_found', '未找到指定模型');
    return updated;
  }

  resolveEffectiveModel(override?: {
    providerId?: string | null;
    modelId?: string | null;
  }): Model<Api> {
    const available = this.listModels().filter((m) => m.available);
    const target = selectEffectiveModel(
      available,
      this.settingsStore.getSnapshot().defaultModel,
      override,
    );
    const sdkModel = this.modelRuntime.getModel(
      target.providerId,
      target.modelId,
    );
    if (!sdkModel) {
      throw new ServiceError(400, 'model_unavailable', '模型未在目录中就绪');
    }
    return sdkModel;
  }

  private getProviderSummaryOrThrow(providerId: string): ProviderSummary {
    const found = this.listProviders().find((p) => p.id === providerId);
    if (!found) {
      throw new ServiceError(404, 'provider_not_found', '未找到模型服务商');
    }
    return found;
  }
}
