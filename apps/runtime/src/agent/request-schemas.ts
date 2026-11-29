const nullableStringSchema = {
  anyOf: [{ type: 'string' }, { type: 'null' }],
} as const;

const nullableThinkingLevelSchema = {
  anyOf: [{ type: 'string' }, { type: 'null' }],
} as const;

const messageBodyProperties = {
  text: { type: 'string' },
  workspaceId: nullableStringSchema,
  assistantId: nullableStringSchema,
  modelProvider: nullableStringSchema,
  modelId: nullableStringSchema,
  thinkingLevel: nullableThinkingLevelSchema,
  // Domain validation preserves attachment-specific errors and limits.
  attachments: {},
  fileRefs: {},
} as const;

export const submitSessionBodySchema = {
  type: 'object',
  required: ['text'],
  properties: {
    ...messageBodyProperties,
    approvalPolicy: nullableStringSchema,
  },
} as const;

export const updateSessionBodySchema = {
  type: 'object',
  properties: {
    title: { type: 'string' },
    archived: { type: 'boolean' },
    approvalPolicy: nullableStringSchema,
  },
} as const;

export const sendMessageBodySchema = {
  type: 'object',
  required: ['text'],
  properties: {
    text: { type: 'string' },
    modelProvider: nullableStringSchema,
    modelId: nullableStringSchema,
    thinkingLevel: nullableThinkingLevelSchema,
    approvalPolicy: nullableStringSchema,
    attachments: {},
    fileRefs: {},
  },
} as const;

export const resolveApprovalBodySchema = {
  type: 'object',
  required: ['decision'],
  properties: {
    decision: { enum: ['allow', 'deny'] },
    reason: { type: 'string' },
  },
} as const;

export const forkSessionBodySchema = {
  anyOf: [
    { type: 'object', properties: { entryId: { type: 'string' } } },
    { type: 'null' },
  ],
} as const;

export const continueInWorkspaceBodySchema = {
  type: 'object',
  required: ['workspaceId'],
  properties: {
    workspaceId: { type: 'string' },
    archiveSource: { type: 'boolean' },
  },
} as const;

export const compactSessionBodySchema = {
  anyOf: [
    { type: 'object', properties: { instructions: { type: 'string' } } },
    { type: 'null' },
  ],
} as const;
