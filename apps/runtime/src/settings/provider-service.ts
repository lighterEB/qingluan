import { chmod } from 'node:fs/promises';
import { join } from 'node:path';

import type { Api, Model } from '@earendil-works/pi-ai';
import { ModelRuntime } from '@earendil-works/pi-coding-agent';

import type { RuntimeConfig } from '../config.js';
import {
  modelKey,
  SETTINGS_KEYS,
  type CustomModelInput,
  type SettingsStore,
} from '../database/settings-store.js';
import {
  addCustomModel as addCustomModelRecord,
  addCustomProvider as addCustomProviderRecord,
  deleteCustomModel as deleteCustomModelRecord,
  deleteCustomProvider as deleteCustomProviderRecord,
  updateCustomProviderConfig,
  type AddCustomProviderInput,
  type CustomProviderDeps,
  type UpdateProviderPatch,
} from './custom-providers.js';
import {
  refreshProviderDirectory,
  importDirectoryModels,
  invalidateProviderDirectory,
} from './provider-directory.js';
import { probeModel, type ModelCheckResult } from './model-probe.js';
import {
  probeProviderEndpoint,
  selectEffectiveModel,
} from './provider-probe.js';
import {
  buildModelSummaries,
  buildProviderSummaries,
  ensureModelsJson,
  ServiceError,
  type ModelSummary,
  type ProviderCheckResult,
  type ProviderSummary,
} from './provider-types.js';

export {
  computeThinkingLevels,
  ServiceError,
  type ModelSummary,
  type ProviderCheckResult,
  type ProviderSummary,
} from './provider-types.js';

function sameProviderCheckConfig(
  before: ProviderSummary,
  after: ProviderSummary,
): boolean {
  return (
    before.name === after.name &&
    before.api === after.api &&
    before.baseUrl === after.baseUrl &&
    before.directoryProtocol === after.directoryProtocol &&
    before.configured === after.configured &&
    before.authSource === after.authSource
  );
}

export class ProviderService {
  readonly modelRuntime: ModelRuntime;
  private readonly modelsPath: string;
  private readonly checkResults = new Map<string, ProviderCheckResult>();
  private readonly customDeps: CustomProviderDeps;

  private constructor(
    modelRuntime: ModelRuntime,
    private readonly authPath: string,
    modelsPath: string,
    private readonly settingsStore: SettingsStore,
  ) {
    this.modelRuntime = modelRuntime;
    this.modelsPath = modelsPath;
    this.customDeps = {
      modelsPath: this.modelsPath,
      modelRuntime: this.modelRuntime,
      settingsStore: this.settingsStore,
      checkResults: this.checkResults,
      getProviderSummaryOrThrow: (id) => this.getProviderSummaryOrThrow(id),
      listModels: () => this.listModels(),
      setApiKey: (id, key) => this.setApiKey(id, key),
    };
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
    if (
      settingsStore.getJson(SETTINGS_KEYS.managedBuiltinModels, null) === null
    ) {
      // 旧库没有添加记录。仅迁入当时已配置的内置目录和已有引用，不随目录扩张。
      const refs = settingsStore.referencedModelKeys();
      const custom = settingsStore.getCustomProviders();
      const keys = modelRuntime.getModels().flatMap(({ provider, id }) => {
        if (custom[provider]?.models.some((model) => model.id === id))
          return [];
        const key = modelKey(provider, id);
        return refs.has(key) ||
          modelRuntime.getProviderAuthStatus(provider).configured
          ? [key]
          : [];
      });
      settingsStore.setJson(SETTINGS_KEYS.managedBuiltinModels, keys);
    }
    return new ProviderService(
      modelRuntime,
      authPath,
      modelsPath,
      settingsStore,
    );
  }

  private managedBuiltin(): Set<string> {
    return new Set(
      this.settingsStore.getJson<string[]>(
        SETTINGS_KEYS.managedBuiltinModels,
        [],
      ),
    );
  }

  listProviders(): ProviderSummary[] {
    return buildProviderSummaries(
      this.modelRuntime,
      this.settingsStore.getSnapshot().disabledProviders,
      this.settingsStore.getCustomProviders(),
      this.checkResults,
      this.managedBuiltin(),
    );
  }

  listModels(): ModelSummary[] {
    return buildModelSummaries(
      this.modelRuntime,
      this.settingsStore.getSnapshot(),
      this.settingsStore.getCustomProviders(),
      this.managedBuiltin(),
    );
  }

  async addCustomProvider(
    input: AddCustomProviderInput,
  ): Promise<ProviderSummary> {
    return addCustomProviderRecord(this.customDeps, input);
  }

  async updateProvider(
    providerId: string,
    patch: UpdateProviderPatch,
  ): Promise<ProviderSummary> {
    this.assertProviderExists(providerId);
    if (typeof patch.enabled === 'boolean') {
      const disabled = new Set(
        this.settingsStore.getSnapshot().disabledProviders,
      );
      if (patch.enabled) disabled.delete(providerId);
      else disabled.add(providerId);
      this.settingsStore.setJson(SETTINGS_KEYS.disabledProviders, [
        ...disabled,
      ]);
    }
    await updateCustomProviderConfig(this.customDeps, providerId, patch);
    return this.getProviderSummaryOrThrow(providerId);
  }

  async deleteCustomProvider(
    providerId: string,
    isBusyWithProvider: (providerId: string) => boolean,
  ): Promise<void> {
    return deleteCustomProviderRecord(
      this.customDeps,
      providerId,
      isBusyWithProvider,
    );
  }

  async setApiKey(
    providerId: string,
    apiKey: string,
  ): Promise<ProviderSummary> {
    this.assertProviderExists(providerId);
    const trimmed = apiKey.trim();
    if (!trimmed) {
      throw new ServiceError(400, 'invalid_api_key', 'API Key 不能为空');
    }
    await this.modelRuntime.login(providerId, 'api_key', {
      prompt: async () => trimmed,
      notify() {},
    });
    const summary = await this.settleCredentialChange(providerId);
    await chmod(this.authPath, 0o600).catch(() => undefined);
    return summary;
  }

  async removeApiKey(providerId: string): Promise<ProviderSummary> {
    this.assertProviderExists(providerId);
    await this.modelRuntime.logout(providerId);
    return this.settleCredentialChange(providerId);
  }

  private async settleCredentialChange(
    providerId: string,
  ): Promise<ProviderSummary> {
    await this.modelRuntime.settleCredentialWrites();
    this.checkResults.delete(providerId);
    invalidateProviderDirectory(this.settingsStore, providerId);
    return this.getProviderSummaryOrThrow(providerId);
  }

  async refreshDirectory(providerId: string, assertNotBusy: () => void) {
    return refreshProviderDirectory(this.customDeps, providerId, assertNotBusy);
  }

  async importDirectory(
    providerId: string,
    models: CustomModelInput[],
    refreshedAt: string,
  ): Promise<void> {
    await importDirectoryModels(
      this.customDeps,
      providerId,
      models,
      refreshedAt,
    );
  }

  async checkConnection(providerId: string): Promise<ProviderCheckResult> {
    const summary = this.getProviderSummaryOrThrow(providerId);
    const apiKey = (await this.modelRuntime.getAuth(providerId))?.auth.apiKey;
    const result = await probeProviderEndpoint(summary, apiKey);
    const currentAuth = await this.modelRuntime.getAuth(providerId);
    const current = this.listProviders().find((p) => p.id === providerId);
    const unchanged =
      current !== undefined &&
      sameProviderCheckConfig(summary, current) &&
      currentAuth?.auth.apiKey === apiKey;
    if (unchanged) this.checkResults.set(providerId, result);
    return result;
  }

  async checkModel(
    providerId: string,
    modelId: string,
  ): Promise<ModelCheckResult> {
    const model = this.resolveEffectiveModel({ providerId, modelId });
    return probeModel(this.modelRuntime, model);
  }

  async addCustomModel(
    providerId: string,
    modelInput: CustomModelInput,
  ): Promise<ModelSummary> {
    return addCustomModelRecord(this.customDeps, providerId, modelInput);
  }

  async updateCustomModel(
    providerId: string,
    modelId: string,
    input: CustomModelInput,
  ): Promise<ModelSummary> {
    if (input.id !== modelId) {
      throw new ServiceError(
        400,
        'model_id_immutable',
        '不能修改现有模型 ID，请添加新模型',
      );
    }
    return addCustomModelRecord(this.customDeps, providerId, input, true);
  }

  async deleteCustomModel(providerId: string, modelId: string): Promise<void> {
    return deleteCustomModelRecord(this.customDeps, providerId, modelId);
  }

  private catalogModel(providerId: string, modelId: string): ModelSummary {
    const model = this.listModels().find(
      (m) => m.providerId === providerId && m.modelId === modelId,
    );
    if (!model)
      throw new ServiceError(404, 'model_not_found', '未找到指定模型');
    return model;
  }

  setModelManaged(providerId: string, modelId: string, managed: boolean): void {
    const model = this.catalogModel(providerId, modelId);
    if (model.isCustom)
      throw new ServiceError(
        400,
        'custom_model_membership',
        '请通过自定义模型管理添加或删除模型',
      );
    if (model.managed === managed) return;
    if (
      managed &&
      !this.modelRuntime.getProviderAuthStatus(providerId).configured
    ) {
      throw new ServiceError(
        400,
        'provider_not_configured',
        '请先配置模型服务商',
      );
    }
    this.settingsStore.setBuiltinMembership(providerId, modelId, managed);
  }

  setModelEnabled(
    providerId: string,
    modelId: string,
    enabled: boolean,
  ): ModelSummary {
    if (!this.catalogModel(providerId, modelId).managed) {
      throw new ServiceError(400, 'model_not_managed', '请先添加模型');
    }
    const disabled = new Set(this.settingsStore.getSnapshot().disabledModels);
    const key = modelKey(providerId, modelId);
    if (enabled) disabled.delete(key);
    else disabled.add(key);
    this.settingsStore.setJson(SETTINGS_KEYS.disabledModels, [...disabled]);
    return this.catalogModel(providerId, modelId);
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

  private assertProviderExists(providerId: string): void {
    if (!this.modelRuntime.getProvider(providerId)) {
      throw new ServiceError(404, 'provider_not_found', '未找到模型服务商');
    }
  }

  private getProviderSummaryOrThrow(providerId: string): ProviderSummary {
    const found = this.listProviders().find((p) => p.id === providerId);
    if (!found) {
      throw new ServiceError(404, 'provider_not_found', '未找到模型服务商');
    }
    return found;
  }
}
