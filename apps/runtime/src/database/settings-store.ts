import type { DatabaseSync } from 'node:sqlite';

export type ApprovalPolicy = 'always' | 'high_risk' | 'full_access';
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
  'off' | 'minimal' | 'low' | 'medium' | 'high' | 'xhigh';

export interface CustomModelInput {
  readonly id: string;
  readonly name: string;
  readonly reasoning: boolean;
  readonly supportsImages?: boolean;
  readonly thinkingLevels?: ThinkingLevelSetting[];
  readonly contextWindow: number;
  readonly maxTokens: number;
}

export interface CustomProviderInput {
  readonly id: string;
  readonly name: string;
  readonly api: string;
  readonly baseUrl: string;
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
        'default_model',
        DEFAULT_SETTINGS.defaultModel,
      ),
      defaultThinkingLevel: this.getJson<ThinkingLevelSetting>(
        'default_thinking',
        DEFAULT_SETTINGS.defaultThinkingLevel,
      ),
      approvalPolicy: this.getJson<GlobalApprovalPolicy>(
        'approval_policy',
        DEFAULT_SETTINGS.approvalPolicy,
      ),
      projectResourcePolicy: this.getJson<ProjectResourcePolicy>(
        'project_resource_policy',
        DEFAULT_SETTINGS.projectResourcePolicy,
      ),
      disabledProviders: this.getJson<string[]>(
        'disabled_providers',
        DEFAULT_SETTINGS.disabledProviders,
      ),
      disabledModels: this.getJson<string[]>(
        'disabled_models',
        DEFAULT_SETTINGS.disabledModels,
      ),
    };
  }

  getCustomProviders(): Record<string, CustomProviderInput> {
    return this.getJson<Record<string, CustomProviderInput>>(
      'custom_providers',
      {},
    );
  }

  setCustomProviders(providers: Record<string, CustomProviderInput>): void {
    this.setJson('custom_providers', providers);
  }
}
