import type { DatabaseSync } from 'node:sqlite';

export type ApprovalPolicy =
  'always' | 'high_risk' | 'lead_auto' | 'full_access';
export type GlobalApprovalPolicy = Exclude<ApprovalPolicy, 'full_access'>;

export type ProjectResourcePolicy = 'ask' | 'deny';

export type DefaultModelSetting =
  | { readonly mode: 'auto' }
  | {
      readonly mode: 'fixed';
      readonly providerId: string;
      readonly modelId: string;
    };

export type ThinkingLevelSetting =
  'off' | 'minimal' | 'low' | 'medium' | 'high' | 'xhigh' | 'max';

export type ModelDirectoryProtocol = 'openai' | 'anthropic';

export interface DirectoryCapabilities {
  readonly contextWindow?: number;
  readonly maxTokens?: number;
  readonly reasoning?: boolean;
  readonly supportsImages?: boolean;
}

export interface DirectoryModel {
  readonly id: string;
  readonly name: string;
  readonly capabilities?: DirectoryCapabilities;
}

export interface ModelCompatibility {
  readonly supportsDeveloperRole?: boolean;
  readonly supportsStore?: boolean;
  readonly supportsReasoningEffort?: boolean;
  readonly supportsUsageInStreaming?: boolean;
  readonly maxTokensField?: 'max_tokens' | 'max_completion_tokens';
  readonly supportsMaxOutputTokens?: boolean;
}

export interface CustomModelInput {
  readonly id: string;
  readonly name: string;
  readonly reasoning: boolean;
  readonly supportsImages?: boolean;
  readonly thinkingLevels?: ThinkingLevelSetting[];
  readonly thinkingLevelMap?: Partial<Record<ThinkingLevelSetting, string>>;
  readonly compat?: ModelCompatibility;
  readonly capabilitiesConfirmed?: boolean;
  readonly contextWindow: number;
  readonly maxTokens: number;
  readonly discovered?: boolean;
  readonly directoryMissing?: boolean;
  /** 导入时由模型目录响应解析出能力字段，供界面标注来源。 */
  readonly capabilitiesFromDirectory?: boolean;
}

export interface CustomProviderInput {
  readonly id: string;
  readonly name: string;
  readonly api: string;
  readonly baseUrl: string;
  readonly directoryProtocol?: ModelDirectoryProtocol;
  readonly directoryModels?: DirectoryModel[];
  readonly directoryRefreshedAt?: string;
  readonly models: CustomModelInput[];
}

export interface AppSettingsSnapshot {
  readonly defaultModel: DefaultModelSetting;
  readonly defaultThinkingLevel: ThinkingLevelSetting;
  readonly approvalPolicy: GlobalApprovalPolicy;
  readonly projectResourcePolicy: ProjectResourcePolicy;
  readonly disabledProviders: string[];
  readonly disabledModels: string[];
}

const DEFAULT_SETTINGS: AppSettingsSnapshot = {
  defaultModel: { mode: 'auto' },
  defaultThinkingLevel: 'medium',
  approvalPolicy: 'always',
  projectResourcePolicy: 'ask',
  disabledProviders: [],
  disabledModels: [],
};

export const SETTINGS_KEYS = {
  defaultModel: 'default_model',
  defaultThinking: 'default_thinking',
  approvalPolicy: 'approval_policy',
  projectResourcePolicy: 'project_resource_policy',
  disabledProviders: 'disabled_providers',
  disabledModels: 'disabled_models',
  managedBuiltinModels: 'managed_builtin_models',
  customProviders: 'custom_providers',
  codemodeSettings: 'codemode_settings',
  advancedSettings: 'advanced_settings',
} as const;

export type CacheWarmingProfile = 'off' | 'streaming' | 'idle';
export type TransportMode = 'auto' | 'sse' | 'websocket' | 'websocket-cached';

export interface RuntimeAdvancedSettings {
  readonly compactionEnabled: boolean;
  readonly compactionReserveTokens: number;
  readonly compactionKeepRecentTokens: number;
  readonly cacheWarming: CacheWarmingProfile;
  readonly transport: TransportMode;
  readonly retryEnabled: boolean;
  readonly retryMaxRetries: number;
  readonly httpProxy: string;
}

export const DEFAULT_ADVANCED_SETTINGS: RuntimeAdvancedSettings = {
  compactionEnabled: true,
  compactionReserveTokens: 16384,
  compactionKeepRecentTokens: 20000,
  cacheWarming: 'off',
  transport: 'auto',
  retryEnabled: true,
  retryMaxRetries: 3,
  httpProxy: '',
};

export function normalizeAdvancedSettings(
  raw: Partial<RuntimeAdvancedSettings> | null | undefined,
): RuntimeAdvancedSettings {
  const warming = raw?.cacheWarming;
  const transport = raw?.transport;
  return {
    compactionEnabled:
      typeof raw?.compactionEnabled === 'boolean'
        ? raw.compactionEnabled
        : DEFAULT_ADVANCED_SETTINGS.compactionEnabled,
    compactionReserveTokens:
      typeof raw?.compactionReserveTokens === 'number' &&
      Number.isFinite(raw.compactionReserveTokens)
        ? Math.max(0, Math.min(200000, Math.floor(raw.compactionReserveTokens)))
        : DEFAULT_ADVANCED_SETTINGS.compactionReserveTokens,
    compactionKeepRecentTokens:
      typeof raw?.compactionKeepRecentTokens === 'number' &&
      Number.isFinite(raw.compactionKeepRecentTokens)
        ? Math.max(
            0,
            Math.min(200000, Math.floor(raw.compactionKeepRecentTokens)),
          )
        : DEFAULT_ADVANCED_SETTINGS.compactionKeepRecentTokens,
    cacheWarming:
      warming === 'off' || warming === 'streaming' || warming === 'idle'
        ? warming
        : DEFAULT_ADVANCED_SETTINGS.cacheWarming,
    transport:
      transport === 'auto' ||
      transport === 'sse' ||
      transport === 'websocket' ||
      transport === 'websocket-cached'
        ? transport
        : DEFAULT_ADVANCED_SETTINGS.transport,
    retryEnabled:
      typeof raw?.retryEnabled === 'boolean'
        ? raw.retryEnabled
        : DEFAULT_ADVANCED_SETTINGS.retryEnabled,
    retryMaxRetries:
      typeof raw?.retryMaxRetries === 'number' &&
      Number.isFinite(raw.retryMaxRetries)
        ? Math.max(0, Math.min(10, Math.floor(raw.retryMaxRetries)))
        : DEFAULT_ADVANCED_SETTINGS.retryMaxRetries,
    httpProxy: typeof raw?.httpProxy === 'string' ? raw.httpProxy.trim() : '',
  };
}

export function modelKey(providerId: string, modelId: string): string {
  return `${providerId}::${modelId}`;
}

function modelKeyBelongsToProvider(key: string, providerId: string): boolean {
  return key.startsWith(`${providerId}::`);
}

export class SettingsStore {
  constructor(private readonly db: DatabaseSync) {}

  getJson<T>(key: string, fallback: T): T {
    const row = this.db
      .prepare('SELECT value_json FROM app_settings WHERE key = ?')
      .get(key) as { value_json: string } | undefined;
    if (!row) return fallback;
    return JSON.parse(row.value_json) as T;
  }

  setJson<T>(key: string, value: T): void {
    const now = new Date().toISOString();
    this.db
      .prepare(
        `INSERT INTO app_settings (key, value_json, updated_at)
         VALUES (?, ?, ?)
         ON CONFLICT(key) DO UPDATE SET value_json = excluded.value_json, updated_at = excluded.updated_at`,
      )
      .run(key, JSON.stringify(value), now);
  }

  getSnapshot(): AppSettingsSnapshot {
    return {
      defaultModel: this.getJson<DefaultModelSetting>(
        SETTINGS_KEYS.defaultModel,
        DEFAULT_SETTINGS.defaultModel,
      ),
      defaultThinkingLevel: this.getJson<ThinkingLevelSetting>(
        SETTINGS_KEYS.defaultThinking,
        DEFAULT_SETTINGS.defaultThinkingLevel,
      ),
      approvalPolicy: this.getJson<GlobalApprovalPolicy>(
        SETTINGS_KEYS.approvalPolicy,
        DEFAULT_SETTINGS.approvalPolicy,
      ),
      projectResourcePolicy: this.getJson<ProjectResourcePolicy>(
        SETTINGS_KEYS.projectResourcePolicy,
        DEFAULT_SETTINGS.projectResourcePolicy,
      ),
      disabledProviders: this.getJson<string[]>(
        SETTINGS_KEYS.disabledProviders,
        DEFAULT_SETTINGS.disabledProviders,
      ),
      disabledModels: this.getJson<string[]>(
        SETTINGS_KEYS.disabledModels,
        DEFAULT_SETTINGS.disabledModels,
      ),
    };
  }

  referencedModelKeys(): Set<string> {
    const rows = this.db
      .prepare(
        `
      SELECT model_provider AS provider, model_id AS id FROM assistants
      UNION SELECT model_provider, model_id FROM sessions
      UNION SELECT model_override_provider, model_override_id FROM sessions
    `,
      )
      .all();
    const { defaultModel, disabledModels } = this.getSnapshot();
    const keys = new Set(disabledModels);
    if (defaultModel.mode === 'fixed')
      keys.add(modelKey(defaultModel.providerId, defaultModel.modelId));
    for (const { provider, id } of rows) {
      if (typeof provider === 'string' && typeof id === 'string')
        keys.add(modelKey(provider, id));
    }
    return keys;
  }

  setBuiltinMembership(
    providerId: string,
    modelId: string,
    managed: boolean,
  ): void {
    this.db.exec('BEGIN IMMEDIATE');
    try {
      const keys = new Set(
        this.getJson<string[]>(SETTINGS_KEYS.managedBuiltinModels, []),
      );
      const key = modelKey(providerId, modelId);
      if (managed) keys.add(key);
      else {
        keys.delete(key);
        this.clearDisabledModelState(providerId, modelId);
      }
      this.setJson(SETTINGS_KEYS.managedBuiltinModels, [...keys]);
      this.db.exec('COMMIT');
    } catch (error) {
      this.db.exec('ROLLBACK');
      throw error;
    }
  }

  clearDisabledProviderState(providerId: string): void {
    const snapshot = this.getSnapshot();
    const disabledProviders = snapshot.disabledProviders.filter(
      (id) => id !== providerId,
    );
    const disabledModels = snapshot.disabledModels.filter(
      (key) => !modelKeyBelongsToProvider(key, providerId),
    );
    if (disabledProviders.length !== snapshot.disabledProviders.length) {
      this.setJson(SETTINGS_KEYS.disabledProviders, disabledProviders);
    }
    if (disabledModels.length !== snapshot.disabledModels.length) {
      this.setJson(SETTINGS_KEYS.disabledModels, disabledModels);
    }
  }

  clearDisabledModelState(providerId: string, modelId: string): void {
    const disabledModels = this.getJson<string[]>(
      SETTINGS_KEYS.disabledModels,
      [],
    );
    const key = modelKey(providerId, modelId);
    if (!disabledModels.includes(key)) return;
    this.setJson(
      SETTINGS_KEYS.disabledModels,
      disabledModels.filter((item) => item !== key),
    );
  }

  getCustomProviders(): Record<string, CustomProviderInput> {
    return this.getJson<Record<string, CustomProviderInput>>(
      SETTINGS_KEYS.customProviders,
      {},
    );
  }

  setCustomProviders(providers: Record<string, CustomProviderInput>): void {
    this.setJson(SETTINGS_KEYS.customProviders, providers);
  }
}
