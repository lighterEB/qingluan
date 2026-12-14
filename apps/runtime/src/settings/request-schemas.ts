import { nullableStringSchema } from '../request-schemas.js';

const thinkingLevels = [
  'off',
  'minimal',
  'low',
  'medium',
  'high',
  'xhigh',
  'max',
] as const;
const compatibilitySchema = {
  type: 'object',
  additionalProperties: false,
  properties: {
    supportsDeveloperRole: { type: 'boolean' },
    supportsStore: { type: 'boolean' },
    supportsReasoningEffort: { type: 'boolean' },
    supportsUsageInStreaming: { type: 'boolean' },
    maxTokensField: { enum: ['max_tokens', 'max_completion_tokens'] },
    supportsMaxOutputTokens: { type: 'boolean' },
  },
} as const;

const customModelSchema = {
  type: 'object',
  required: ['id', 'name', 'contextWindow', 'maxTokens'],
  properties: {
    id: { type: 'string' },
    name: { type: 'string' },
    reasoning: { type: 'boolean' },
    discovered: { type: 'boolean' },
    supportsImages: { type: 'boolean' },
    thinkingLevels: {
      type: 'array',
      items: { enum: thinkingLevels },
    },
    thinkingLevelMap: {
      type: 'object',
      additionalProperties: false,
      properties: Object.fromEntries(
        thinkingLevels.map((level) => [
          level,
          { type: 'string', minLength: 1, maxLength: 128 },
        ]),
      ),
    },
    compat: compatibilitySchema,
    contextWindow: { type: 'integer', minimum: 1 },
    maxTokens: { type: 'integer', minimum: 1 },
  },
} as const;

export const createProviderBodySchema = {
  type: 'object',
  required: ['id', 'name', 'api', 'baseUrl'],
  properties: {
    id: { type: 'string' },
    name: { type: 'string' },
    api: { type: 'string' },
    baseUrl: { type: 'string' },
    apiKey: { type: 'string' },
    directoryProtocol: { enum: ['openai', 'anthropic'] },
    models: { type: 'array', items: customModelSchema },
  },
} as const;

export const discoverModelsBodySchema = {
  type: 'object',
  required: ['baseUrl', 'directoryProtocol'],
  properties: {
    baseUrl: { type: 'string' },
    apiKey: { type: 'string' },
    directoryProtocol: { enum: ['openai', 'anthropic'] },
  },
} as const;

export const updateProviderBodySchema = {
  type: 'object',
  properties: {
    name: { type: 'string' },
    api: { type: 'string' },
    baseUrl: { type: 'string' },
    enabled: { type: 'boolean' },
    directoryProtocol: { enum: ['openai', 'anthropic'] },
  },
} as const;

export const importDirectoryModelsBodySchema = {
  type: 'object',
  required: ['models', 'refreshedAt'],
  properties: {
    models: { type: 'array', minItems: 1, items: customModelSchema },
    refreshedAt: { type: 'string' },
  },
} as const;

export const setProviderApiKeyBodySchema = {
  type: 'object',
  required: ['apiKey'],
  properties: { apiKey: { type: 'string' } },
} as const;

export const addCustomModelBodySchema = customModelSchema;

export const setModelEnabledBodySchema = {
  type: 'object',
  required: ['enabled'],
  properties: { enabled: { type: 'boolean' } },
} as const;

export const updateAppSettingsBodySchema = {
  type: 'object',
  properties: {
    defaultModel: {
      anyOf: [
        {
          type: 'object',
          required: ['mode'],
          properties: { mode: { const: 'auto' } },
        },
        {
          type: 'object',
          required: ['mode', 'providerId', 'modelId'],
          properties: {
            mode: { const: 'fixed' },
            providerId: { type: 'string' },
            modelId: { type: 'string' },
          },
        },
      ],
    },
    defaultThinkingLevel: { type: 'string' },
    approvalPolicy: nullableStringSchema,
    projectResourcePolicy: nullableStringSchema,
  },
} as const;
