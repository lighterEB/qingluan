import { sanitizeCredentialsInText } from './proxy-environment.js';
import {
  ServiceError,
  type ModelSummary,
  type ProviderCheckResult,
  type ProviderSummary,
} from './provider-types.js';
import type { DefaultModelSetting } from '../database/settings-store.js';

const PROBE_TIMEOUT_MS = 8_000;
const ANTHROPIC_API_VERSION = '2023-06-01';

export async function probeProviderEndpoint(
  summary: ProviderSummary,
  apiKey: string | undefined,
): Promise<ProviderCheckResult> {
  if (!apiKey || !summary.baseUrl) {
    return {
      ok: false,
      statusCode: null,
      latencyMs: 0,
      message: !apiKey ? '尚未配置有效凭据' : '缺少可用的服务地址',
      checkedAt: new Date().toISOString(),
    };
  }

  const started = Date.now();
  const probeUrl = `${summary.baseUrl.replace(/\/+$/, '')}/models`;
  const headers: Record<string, string> =
    (summary.directoryProtocol ??
      (summary.api === 'anthropic-messages' ? 'anthropic' : 'openai')) ===
    'anthropic'
      ? { 'x-api-key': apiKey, 'anthropic-version': ANTHROPIC_API_VERSION }
      : { authorization: `Bearer ${apiKey}` };

  try {
    const response = await fetch(probeUrl, {
      method: 'GET',
      headers,
      signal: AbortSignal.timeout(PROBE_TIMEOUT_MS),
      redirect: 'error',
    });
    return {
      ok: response.ok,
      statusCode: response.status,
      latencyMs: Date.now() - started,
      message: response.ok
        ? `连接正常（HTTP ${response.status}）`
        : `端点返回 HTTP ${response.status}`,
      checkedAt: new Date().toISOString(),
    };
  } catch (error) {
    const rawMsg = error instanceof Error ? error.message : String(error);
    const msg = sanitizeCredentialsInText(rawMsg);
    return {
      ok: false,
      statusCode: null,
      latencyMs: Date.now() - started,
      message: `连接失败：${msg}`,
      checkedAt: new Date().toISOString(),
    };
  }
}

export function selectEffectiveModel(
  available: ModelSummary[],
  defaultSetting: DefaultModelSetting,
  override?: { providerId?: string | null; modelId?: string | null },
): ModelSummary {
  if (override?.providerId && override?.modelId) {
    const match = available.find(
      (m) =>
        m.providerId === override.providerId && m.modelId === override.modelId,
    );
    if (!match) {
      throw new ServiceError(
        400,
        'model_unavailable',
        `模型 ${override.providerId}/${override.modelId} 当前不可用，请检查服务商启用状态与凭据`,
      );
    }
    return match;
  }

  if (defaultSetting.mode === 'fixed') {
    const match = available.find(
      (m) =>
        m.providerId === defaultSetting.providerId &&
        m.modelId === defaultSetting.modelId,
    );
    if (!match) {
      throw new ServiceError(
        400,
        'default_model_unavailable',
        `默认模型 ${defaultSetting.providerId}/${defaultSetting.modelId} 当前不可用`,
      );
    }
    return match;
  }

  const first = available[0];
  if (!first) {
    throw new ServiceError(
      400,
      'no_available_model',
      '暂无可用模型，请先在设置中配置模型服务商',
    );
  }
  return first;
}
