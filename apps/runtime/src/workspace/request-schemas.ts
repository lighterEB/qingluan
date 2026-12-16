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

export const cloneGitWorkspaceBodySchema = {
  type: 'object',
  required: ['repoUrl', 'targetDir'],
  properties: {
    repoUrl: { type: 'string' },
    targetDir: { type: 'string' },
    name: nullableStringSchema,
    branch: nullableStringSchema,
    depth: { type: 'integer', minimum: 1, maximum: 100 },
  },
} as const;

export const createGitWorktreeBodySchema = {
  type: 'object',
  required: ['repoPath', 'targetDir', 'branch'],
  properties: {
    repoPath: { type: 'string' },
    targetDir: { type: 'string' },
    branch: { type: 'string' },
    createBranch: { type: 'boolean' },
    name: nullableStringSchema,
  },
} as const;
