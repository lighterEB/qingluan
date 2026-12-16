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

export interface DirectoryModel {
  readonly id: string;
  readonly name: string;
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
  customProviders: 'custom_providers',
  codemodeSettings: 'codemode_settings',
} as const;

export function modelKey(providerId: string, modelId: string): string {
  return `${providerId}::${modelId}`;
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
