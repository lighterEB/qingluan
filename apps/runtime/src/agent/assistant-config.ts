import {
  DEFAULT_ASSISTANT_ID,
  type AssistantRecord,
  type AssistantStore,
} from '../database/assistant-store.js';
import type { ThinkingLevelSetting } from '../database/settings-store.js';
import { ServiceError } from '../settings/provider-service.js';

export interface AssistantDefaults {
  readonly assistantId: string;
  readonly systemPrompt: string;
  readonly skillIds: readonly string[];
  readonly modelProvider: string | null;
  readonly modelId: string | null;
  readonly thinkingLevel: ThinkingLevelSetting | null;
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
    systemPrompt: assistant.systemPrompt,
    skillIds: assistant.skillIds,
    modelProvider: assistant.modelProvider,
    modelId: assistant.modelId,
    thinkingLevel: assistant.thinkingLevel,
  };
}
