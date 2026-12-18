import type { Skill } from '@earendil-works/pi-coding-agent';

import {
  DEFAULT_ASSISTANT_ID,
  type AssistantRecord,
  type AssistantStore,
} from '../database/assistant-store.js';
import type { ThinkingLevelSetting } from '../database/settings-store.js';
import { stableSkillId } from '../resources/skill-identity.js';
import { ServiceError } from '../settings/provider-service.js';

export interface AssistantDefaults {
  readonly assistantId: string;
  readonly name: string;
  readonly systemPrompt: string;
  readonly skillIds: readonly string[] | null;
  readonly allowedTools: readonly string[] | null;
  readonly canBePrimary: boolean;
  readonly modelProvider: string | null;
  readonly modelId: string | null;
  readonly thinkingLevel: ThinkingLevelSetting | null;
}

export function assertPrimaryAssistant(assistant: AssistantDefaults): void {
  if (!assistant.canBePrimary) {
    throw new ServiceError(
      400,
      'assistant_not_primary',
      '该角色未开启主对话资格，请先开启或通过主助手委派使用',
    );
  }
}

export function resolveAssistantDefaults(
  assistantId: string | null | undefined,
  assistantStore: AssistantStore,
): AssistantDefaults {
  const id = assistantId ?? DEFAULT_ASSISTANT_ID;
  const assistant: AssistantRecord | undefined = assistantStore.getById(id);
  if (!assistant) {
    throw new ServiceError(400, 'assistant_not_found', '指定的助手不可用');
  }
  return {
    assistantId: assistant.id,
    name: assistant.name,
    systemPrompt: assistant.systemPrompt,
    skillIds: assistant.skillIds,
    allowedTools: assistant.allowedTools,
    canBePrimary: assistant.canBePrimary,
    modelProvider: assistant.modelProvider,
    modelId: assistant.modelId,
    thinkingLevel: assistant.thinkingLevel,
  };
}

export function selectAssistantSkills(
  skills: Skill[],
  ids: readonly string[] | null,
): Skill[] {
  if (ids === null) return skills;
  const allowed = new Set(ids);
  return skills.filter((skill) => allowed.has(stableSkillId(skill)));
}
