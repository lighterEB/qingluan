import type { ApprovalPolicy } from '../database/settings-store.js';
import { ServiceError } from './provider-service.js';

export function parseApprovalPolicy(value: unknown): ApprovalPolicy {
  if (value === 'always' || value === 'high_risk' || value === 'disabled') {
    return value;
  }
  throw new ServiceError(400, 'invalid_policy', '无效的权限策略');
}
