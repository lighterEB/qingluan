import type {
  AssistantRecord,
  AssistantStore,
} from '../database/assistant-store.js';
import type { PipelineStep } from '../database/pipeline-store.js';
import { ServiceError } from '../settings/provider-service.js';

export function resolveDelegatedRole(
  assistantStore: AssistantStore,
  roleRef: string,
): AssistantRecord {
  const trimmed = roleRef.trim();
  const role =
    assistantStore.getById(trimmed) ??
    assistantStore
      .list()
      .find((item) => item.name === trimmed || item.icon === trimmed);
  if (!role) {
    throw new ServiceError(
      404,
      'subagent_role_not_found',
      `未找到角色：${roleRef}`,
    );
  }
  if (!role.canBeDelegated) {
    throw new ServiceError(
      400,
      'subagent_role_not_delegable',
      `角色「${role.name}」未开启被委派权限`,
    );
  }
  return role;
}

export function assertPipelineRoles(
  assistantStore: AssistantStore,
  steps: readonly PipelineStep[],
): void {
  for (const step of steps) resolveDelegatedRole(assistantStore, step.roleId);
}
