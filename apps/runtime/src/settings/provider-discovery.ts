import type {
  DirectoryModel,
  ModelDirectoryProtocol,
} from '../database/settings-store.js';
import { readDirectoryCapabilities } from './model-directory-capabilities.js';
import { ServiceError, validateProviderBaseUrl } from './provider-types.js';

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

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function readModels(directory: Record<string, unknown>): DirectoryModel[] {
  const gemini = !('data' in directory);
  const entries = gemini ? directory.models : directory.data;
  if (!Array.isArray(entries)) throw invalidDirectory();
  return entries.map((entry: unknown) => {
    if (!isRecord(entry)) throw invalidDirectory();
    const id =
      gemini &&
      typeof entry.name === 'string' &&
      entry.name.startsWith('models/')
        ? entry.name.slice('models/'.length)
        : entry.id;
    if (typeof id !== 'string' || !id.trim()) throw invalidDirectory();
    const name = gemini
      ? entry.displayName
      : (entry.display_name ?? entry.name);
    return {
      id,
      name: typeof name === 'string' && name.trim() ? name.trim() : id,
      capabilities: readDirectoryCapabilities(entry, gemini),
    };
  });
}

export async function discoverProviderModels(
  input: DiscoverModelsInput,
): Promise<DirectoryModel[]> {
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

  const models = new Map<string, DirectoryModel>();
  const signal = AbortSignal.timeout(DISCOVERY_TIMEOUT_MS);
  try {
    for (;;) {
      const response = await fetch(url, { headers, signal, redirect: 'error' });
      const directory = await readDirectory(response);
      if (!isRecord(directory)) throw invalidDirectory();
      for (const model of readModels(directory)) models.set(model.id, model);
      if (models.size > MAX_MODELS) {
        throw new ServiceError(
          502,
          'model_directory_too_large',
          '模型目录数量过多',
        );
      }
      const gemini = !('data' in directory);
      if (
        gemini
          ? !directory.nextPageToken
          : !anthropic || directory.has_more !== true
      )
        break;
      const parameter = gemini ? 'pageToken' : 'after_id';
      const cursor = gemini ? directory.nextPageToken : directory.last_id;
      if (
        typeof cursor !== 'string' ||
        !cursor ||
        url.searchParams.get(parameter) === cursor
      ) {
        throw invalidDirectory();
      }
      url.searchParams.set(parameter, cursor);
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
