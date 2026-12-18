import { ServiceError, validateProviderBaseUrl } from './provider-types.js';

import type { ModelDirectoryProtocol } from '../database/settings-store.js';
import {
  parseDirectoryCapabilities,
  type DirectoryEntry,
} from './model-directory-capabilities.js';

export interface DiscoverModelsInput {
  readonly baseUrl: string;
  readonly apiKey?: string;
  readonly directoryProtocol: ModelDirectoryProtocol;
}

const DISCOVERY_TIMEOUT_MS = 8_000;
const MAX_MODELS = 5_000;
const MAX_RESPONSE_BYTES = 4 * 1024 * 1024;

function invalidDirectory(): ServiceError {
  return new ServiceError(
    502,
    'invalid_model_directory',
    '服务返回了无效的模型目录',
  );
}

async function readDirectory(response: Response): Promise<unknown> {
  if (!response.ok) {
    await response.body?.cancel();
    throw new ServiceError(
      502,
      'model_discovery_failed',
      `模型目录返回 HTTP ${response.status}`,
    );
  }
  if (!response.body) throw invalidDirectory();
  const reader = response.body.getReader();
  const chunks: Uint8Array[] = [];
  let size = 0;
  try {
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      size += value.byteLength;
      if (size > MAX_RESPONSE_BYTES) {
        await reader.cancel();
        throw new ServiceError(
          502,
          'model_directory_too_large',
          '模型目录响应过大',
        );
      }
      chunks.push(value);
    }
  } finally {
    reader.releaseLock();
  }
  try {
    return JSON.parse(Buffer.concat(chunks, size).toString('utf8')) as unknown;
  } catch {
    throw invalidDirectory();
  }
}

function readModels(directory: unknown): DirectoryEntry[] {
  const rawEntries =
    typeof directory === 'object' &&
    directory !== null &&
    'data' in directory &&
    Array.isArray(directory.data)
      ? directory.data
      : typeof directory === 'object' &&
          directory !== null &&
          'models' in directory &&
          Array.isArray(directory.models)
        ? directory.models
        : null;
  if (rawEntries === null) throw invalidDirectory();
  const capabilities = parseDirectoryCapabilities(directory);
  return (rawEntries as unknown[]).map((entry) => {
    if (typeof entry !== 'object' || entry === null) {
      throw invalidDirectory();
    }
    const raw = entry as Record<string, unknown>;
    const id =
      typeof raw.id === 'string' && raw.id.trim().length > 0
        ? raw.id
        : typeof raw.name === 'string' && raw.name.includes('/')
          ? raw.name.slice(raw.name.lastIndexOf('/') + 1)
          : undefined;
    if (!id) throw invalidDirectory();
    const name =
      typeof raw.display_name === 'string'
        ? raw.display_name
        : typeof raw.displayName === 'string'
          ? raw.displayName
          : typeof raw.name === 'string'
            ? raw.name
            : id;
    return {
      id,
      name: name.trim() || id,
      capabilities: capabilities.get(id),
    };
  });
}

export async function discoverProviderModels(
  input: DiscoverModelsInput,
): Promise<DirectoryEntry[]> {
  const url = new URL(`${validateProviderBaseUrl(input.baseUrl)}/models`);
  const anthropic = input.directoryProtocol === 'anthropic';
  const headers: Record<string, string> = {};
  const key = input.apiKey?.trim();
  if (anthropic) {
    headers['anthropic-version'] = '2023-06-01';
    if (key) headers['x-api-key'] = key;
    url.searchParams.set('limit', '1000');
  } else if (key) {
    headers.authorization = `Bearer ${key}`;
  }

  const models = new Map<string, DirectoryEntry>();
  const signal = AbortSignal.timeout(DISCOVERY_TIMEOUT_MS);
  try {
    for (;;) {
      const response = await fetch(url, { headers, signal, redirect: 'error' });
      const directory = await readDirectory(response);
      for (const model of readModels(directory)) models.set(model.id, model);
      if (models.size > MAX_MODELS) {
        throw new ServiceError(
          502,
          'model_directory_too_large',
          '模型目录数量过多',
        );
      }
      if (
        !anthropic ||
        typeof directory !== 'object' ||
        directory === null ||
        !('has_more' in directory) ||
        directory.has_more !== true
      ) {
        break;
      }
      if (
        !('last_id' in directory) ||
        typeof directory.last_id !== 'string' ||
        !directory.last_id ||
        url.searchParams.get('after_id') === directory.last_id
      ) {
        throw invalidDirectory();
      }
      url.searchParams.set('after_id', directory.last_id);
    }
  } catch (error) {
    if (error instanceof ServiceError) throw error;
    throw new ServiceError(
      502,
      'model_discovery_failed',
      signal.aborted
        ? '获取模型目录超时'
        : '无法连接模型目录，请检查服务地址与认证配置',
    );
  }
  return [...models.values()];
}
