import {
  EnvHttpProxyAgent,
  getGlobalDispatcher,
  setGlobalDispatcher,
  type Dispatcher,
} from 'undici';

import { ServiceError } from './provider-types.js';

interface InheritedProxyEnv {
  readonly HTTP_PROXY: string | undefined;
  readonly HTTPS_PROXY: string | undefined;
  readonly http_proxy: string | undefined;
  readonly https_proxy: string | undefined;
  readonly NO_PROXY: string | undefined;
  readonly no_proxy: string | undefined;
}

function captureProxyEnv(): InheritedProxyEnv {
  return {
    HTTP_PROXY: process.env.HTTP_PROXY,
    HTTPS_PROXY: process.env.HTTPS_PROXY,
    http_proxy: process.env.http_proxy,
    https_proxy: process.env.https_proxy,
    NO_PROXY: process.env.NO_PROXY,
    no_proxy: process.env.no_proxy,
  };
}

let inheritedEnv: InheritedProxyEnv = captureProxyEnv();
const baselineDispatcher: Dispatcher = getGlobalDispatcher();
let managedProxyDispatcher: EnvHttpProxyAgent | null = null;

function restoreEnvKey(
  key: keyof InheritedProxyEnv,
  value: string | undefined,
): void {
  if (value === undefined) {
    delete process.env[key];
  } else {
    process.env[key] = value;
  }
}

export function sanitizeCredentialsInText(text: string): string {
  return text.replace(/\b(https?:\/\/)([^/\s:@]+(?::[^/\s@]*)?)@/gi, '$1***@');
}

export function validateHttpProxyUrl(raw: string): string {
  const trimmed = raw.trim();
  if (!trimmed) return '';
  let parsed: URL;
  try {
    parsed = new URL(trimmed);
  } catch {
    throw new ServiceError(
      400,
      'invalid_proxy_url',
      '代理地址格式无效，请使用 http:// 或 https:// 开头的完整地址',
    );
  }
  if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
    throw new ServiceError(
      400,
      'invalid_proxy_url',
      '仅支持 http:// 或 https:// 代理协议',
    );
  }
  if (!parsed.hostname) {
    throw new ServiceError(400, 'invalid_proxy_url', '代理地址缺少主机名');
  }
  return trimmed;
}

function replaceManagedDispatcher(next: EnvHttpProxyAgent | null): void {
  const previous = managedProxyDispatcher;
  managedProxyDispatcher = next;
  setGlobalDispatcher(next ?? baselineDispatcher);
  if (previous) {
    void previous.close().catch(() => {});
  }
}

const LOOPBACK_NO_PROXY = ['127.0.0.1', 'localhost', '::1'] as const;

function mergeLoopbackNoProxy(existing: string): string {
  const items = existing
    .split(/[,\s]+/)
    .map((entry) => entry.trim())
    .filter((entry) => entry.length > 0);
  const lower = new Set(items.map((entry) => entry.toLowerCase()));
  for (const host of LOOPBACK_NO_PROXY) {
    if (!lower.has(host)) items.push(host);
  }
  return items.join(',');
}

/** Applies app proxy override or restores the process's inherited system proxy,
 * updating both process.env (for Pi/child processes) and undici's global
 * dispatcher (so native fetch in inference, discovery, and probes uses it). */
export function applyProxyEnvironment(httpProxy: string): void {
  const normalized = validateHttpProxyUrl(httpProxy);
  if (normalized) {
    process.env.HTTP_PROXY = normalized;
    process.env.HTTPS_PROXY = normalized;
    process.env.http_proxy = normalized;
    process.env.https_proxy = normalized;
    const noProxy = mergeLoopbackNoProxy(
      process.env.NO_PROXY ?? process.env.no_proxy ?? '',
    );
    replaceManagedDispatcher(
      new EnvHttpProxyAgent({
        httpProxy: normalized,
        httpsProxy: normalized,
        noProxy,
      }),
    );
    return;
  }

  restoreEnvKey('HTTP_PROXY', inheritedEnv.HTTP_PROXY);
  restoreEnvKey('HTTPS_PROXY', inheritedEnv.HTTPS_PROXY);
  restoreEnvKey('http_proxy', inheritedEnv.http_proxy);
  restoreEnvKey('https_proxy', inheritedEnv.https_proxy);

  const effectiveHttp =
    inheritedEnv.HTTP_PROXY?.trim() || inheritedEnv.http_proxy?.trim() || '';
  const effectiveHttps =
    inheritedEnv.HTTPS_PROXY?.trim() || inheritedEnv.https_proxy?.trim() || '';
  const effectiveNoProxy = mergeLoopbackNoProxy(
    process.env.NO_PROXY ??
      process.env.no_proxy ??
      inheritedEnv.NO_PROXY ??
      inheritedEnv.no_proxy ??
      '',
  );

  if (effectiveHttp || effectiveHttps) {
    try {
      replaceManagedDispatcher(
        new EnvHttpProxyAgent({
          httpProxy: effectiveHttp || undefined,
          httpsProxy: effectiveHttps || undefined,
          noProxy: effectiveNoProxy,
        }),
      );
      return;
    } catch {
      // Fall back to baseline dispatcher if ambient env contains an unparseable value.
    }
  }
  replaceManagedDispatcher(null);
}

export function resetInheritedProxyBaselineForTest(): void {
  inheritedEnv = captureProxyEnv();
}
