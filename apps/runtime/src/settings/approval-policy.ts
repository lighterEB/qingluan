import type {
  ApprovalPolicy,
  GlobalApprovalPolicy,
} from '../database/settings-store.js';
import { ServiceError } from './provider-service.js';

export function parseApprovalPolicy(value: unknown): ApprovalPolicy {
  if (
    value === 'always' ||
    value === 'high_risk' ||
    value === 'lead_auto' ||
    value === 'full_access'
  ) {
    return value;
  }
  throw new ServiceError(400, 'invalid_policy', '无效的权限策略');
}

export function parseGlobalApprovalPolicy(
  value: unknown,
): GlobalApprovalPolicy {
  if (value === 'always' || value === 'high_risk' || value === 'lead_auto') {
    return value;
  }
  throw new ServiceError(400, 'invalid_policy', '无效的默认权限策略');
}
