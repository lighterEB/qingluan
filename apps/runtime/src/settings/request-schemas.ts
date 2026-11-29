const customModelSchema = {
  type: 'object',
  required: ['id', 'name', 'contextWindow', 'maxTokens'],
  properties: {
    id: { type: 'string' },
    name: { type: 'string' },
    reasoning: { type: 'boolean' },
    supportsImages: { type: 'boolean' },
    thinkingLevels: {
      type: 'array',
      items: { type: 'string' },
    },
    contextWindow: { type: 'number' },
    maxTokens: { type: 'number' },
  },
} as const;

const nullableStringSchema = {
  anyOf: [{ type: 'string' }, { type: 'null' }],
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
    models: { type: 'array', items: customModelSchema },
  },
} as const;

export const updateProviderBodySchema = {
  type: 'object',
  properties: {
    name: { type: 'string' },
    api: { type: 'string' },
    baseUrl: { type: 'string' },
    enabled: { type: 'boolean' },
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
