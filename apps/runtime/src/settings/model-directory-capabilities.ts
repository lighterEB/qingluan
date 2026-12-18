import type {
  DirectoryCapabilities,
  DirectoryModel,
} from '../database/settings-store.js';

export type DirectoryEntry = DirectoryModel;

const REASONING_PARAMETERS = new Set(['reasoning', 'include_reasoning']);

function positiveInt(value: unknown): number | undefined {
  return typeof value === 'number' && Number.isSafeInteger(value) && value > 0
    ? value
    : undefined;
}

function record(value: unknown): Record<string, unknown> | undefined {
  return typeof value === 'object' && value !== null && !Array.isArray(value)
    ? (value as Record<string, unknown>)
    : undefined;
}

/**
 * 解析模型目录响应中的能力字段。
 *
 * 仅覆盖已核实的三种响应结构：
 * - OpenRouter `/api/v1/models`（`data[].context_length`、`top_provider.max_completion_tokens`、
 *   `supported_parameters`、`architecture.input_modalities`）
 * - Google Gemini `/v1beta/models`（`models[].inputTokenLimit`、`outputTokenLimit`）
 * - Ollama `/api/show`（`model_info` 中的 `*.context_length`）
 *
 * 其他端点只返回 ID 与名称，不按推测写死字段名。
 */
export function parseDirectoryCapabilities(
  directory: unknown,
): Map<string, DirectoryCapabilities> {
  const result = new Map<string, DirectoryCapabilities>();
  const root = record(directory);
  if (!root) return result;

  const entries = Array.isArray(root.data)
    ? root.data
    : Array.isArray(root.models)
      ? root.models
      : undefined;
  if (!entries) return result;

  for (const raw of entries) {
    const entry = record(raw);
    if (!entry) continue;
    // Gemini 返回 name = "models/gemini-2.5-pro"，模型 ID 为末段。
    const id =
      typeof entry.id === 'string' && entry.id.length > 0
        ? entry.id
        : typeof entry.name === 'string' && entry.name.includes('/')
          ? entry.name.slice(entry.name.lastIndexOf('/') + 1)
          : undefined;
    if (!id) continue;
    const capabilities = readEntryCapabilities(entry);
    if (capabilities) result.set(id, capabilities);
  }
  return result;
}

function readEntryCapabilities(
  entry: Record<string, unknown>,
): DirectoryCapabilities | undefined {
  const contextWindow =
    positiveInt(entry.context_length) ?? positiveInt(entry.inputTokenLimit);
  const topProvider = record(entry.top_provider);
  const maxTokens =
    positiveInt(topProvider?.max_completion_tokens) ??
    positiveInt(entry.outputTokenLimit);

  const supported = Array.isArray(entry.supported_parameters)
    ? entry.supported_parameters.filter(
        (value): value is string => typeof value === 'string',
      )
    : undefined;
  const reasoning = supported
    ? supported.some((parameter) => REASONING_PARAMETERS.has(parameter))
    : undefined;

  const architecture = record(entry.architecture);
  const modalities = Array.isArray(architecture?.input_modalities)
    ? architecture.input_modalities
    : undefined;
  const supportsImages = modalities
    ? modalities.includes('image')
    : undefined;

  if (
    contextWindow === undefined &&
    maxTokens === undefined &&
    reasoning === undefined &&
    supportsImages === undefined
  ) {
    return undefined;
  }
  return {
    contextWindow,
    maxTokens,
    reasoning,
    supportsImages,
  };
}
