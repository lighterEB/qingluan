import {
  nullableStringSchema,
  nullableThinkingLevelSchema,
} from '../request-schemas.js';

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
    assistantId: nullableStringSchema,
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

export const queueMessageBodySchema = {
  type: 'object',
  required: ['text', 'mode'],
  additionalProperties: false,
  properties: {
    text: { type: 'string' },
    mode: { enum: ['steer', 'followUp'] },
  },
} as const;

export const resolveApprovalBodySchema = {
  type: 'object',
  required: ['decision'],
  properties: {
    decision: { enum: ['allow', 'deny'] },
    reason: { type: 'string' },
    addToWhitelist: { type: 'boolean' },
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
