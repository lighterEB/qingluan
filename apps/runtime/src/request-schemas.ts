export const nullableStringSchema = {
  anyOf: [{ type: 'string' }, { type: 'null' }],
} as const;

export const nullableThinkingLevelSchema = nullableStringSchema;
