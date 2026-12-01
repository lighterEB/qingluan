import { nullableStringSchema } from '../request-schemas.js';

export const createWorkspaceBodySchema = {
  type: 'object',
  properties: {
    // Missing, null, or blank paths retain the route's invalid_path response.
    path: nullableStringSchema,
    name: nullableStringSchema,
  },
} as const;

export const workspaceTrustBodySchema = {
  type: 'object',
  properties: { decision: nullableStringSchema },
} as const;
