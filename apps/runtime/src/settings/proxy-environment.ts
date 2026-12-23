import { ServiceError } from './provider-types.js';

const proxyKeys = [
  'HTTP_PROXY',
  'HTTPS_PROXY',
  'http_proxy',
  'https_proxy',
] as const;
const bypassKeys = ['NO_PROXY', 'no_proxy'] as const;
const loopback = ['127.0.0.1', 'localhost', '::1'];

function captureProxyEnv() {
  return Object.fromEntries(
    [...proxyKeys, ...bypassKeys].map((key) => [key, process.env[key]]),
  );
}

let inherited = captureProxyEnv();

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

function setEnv(key: string, value: string | undefined): void {
  if (value === undefined) delete process.env[key];
  else process.env[key] = value;
}

// Bun fetch 每次请求都读取代理变量，优先使用小写 no_proxy。
export function applyProxyEnvironment(httpProxy: string): void {
  const proxy = validateHttpProxyUrl(httpProxy);
  for (const key of proxyKeys) setEnv(key, proxy || inherited[key]);
  const active =
    proxyKeys.some((key) => process.env[key]) ||
    process.env.all_proxy ||
    process.env.ALL_PROXY;
  const previous = inherited.no_proxy || inherited.NO_PROXY || '';
  const hosts = new Set(previous.split(/[,\s]+/).filter(Boolean));
  for (const host of loopback) hosts.add(host);
  for (const key of bypassKeys)
    setEnv(key, active ? [...hosts].join(',') : inherited[key]);
}

export function resetInheritedProxyBaselineForTest(): void {
  inherited = captureProxyEnv();
}
