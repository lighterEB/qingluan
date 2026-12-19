import type { DirectoryCapabilities } from '../database/settings-store.js';

function positiveInt(value: unknown): number | undefined {
  return typeof value === 'number' && Number.isSafeInteger(value) && value > 0
    ? value
    : undefined;
}

function stringList(value: unknown): string[] | undefined {
  if (Array.isArray(value) && value.every((item) => typeof item === 'string')) {
    return value;
  }
  return undefined;
}

/** 只读取当前条目明确提供的字段，不从同名模型或协议名称推断能力。 */
export function readDirectoryCapabilities(
  entry: Record<string, unknown>,
  gemini: boolean,
): DirectoryCapabilities | undefined {
  const top = entry.top_provider;
  const architecture = entry.architecture;
  const contextWindow = positiveInt(
    gemini ? entry.inputTokenLimit : entry.context_length,
  );
  const output = positiveInt(
    gemini
      ? entry.outputTokenLimit
      : top && typeof top === 'object' && 'max_completion_tokens' in top
        ? top.max_completion_tokens
        : undefined,
  );
  // 不相容的上限不能作为有效配置，交给用户补充输出上限。
  const maxTokens =
    output && contextWindow && output > contextWindow ? undefined : output;
  const parameters = gemini
    ? undefined
    : stringList(entry.supported_parameters);
  const modalities =
    !gemini &&
    architecture &&
    typeof architecture === 'object' &&
    'input_modalities' in architecture
      ? stringList(architecture.input_modalities)
      : undefined;
  if (!contextWindow && !maxTokens && !parameters && !modalities)
    return undefined;
  return {
    contextWindow,
    maxTokens,
    reasoning: parameters?.some(
      (parameter) =>
        parameter === 'reasoning' || parameter === 'include_reasoning',
    ),
    supportsImages: modalities?.includes('image'),
  };
}
