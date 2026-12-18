import assert from 'node:assert/strict';
import http from 'node:http';
import { test } from 'node:test';

import {
  applyProxyEnvironment,
  resetInheritedProxyBaselineForTest,
  sanitizeCredentialsInText,
} from '../src/settings/proxy-environment.js';
import { discoverProviderModels } from '../src/settings/provider-discovery.js';
import { probeProviderEndpoint } from '../src/settings/provider-probe.js';
import type { ProviderSummary } from '../src/settings/provider-types.js';
import { connectTestWs, createTestRuntime } from './helpers.js';
import { registerProvider } from './policy-helpers.js';

interface LocalProxyServer {
  readonly url: string;
  readonly requests: string[];
  close(): Promise<void>;
}

async function startLocalHttpProxy(
  modelId: string,
  replyText = 'proxied-inference-ok',
): Promise<LocalProxyServer> {
  const requests: string[] = [];
  const server = http.createServer((req, res) => {
    requests.push(req.url ?? '');
    if ((req.url ?? '').includes('/chat/completions')) {
      const sse = [
        `data: ${JSON.stringify({ id: 'c1', object: 'chat.completion.chunk', created: 1, model: modelId, choices: [{ index: 0, delta: { role: 'assistant', content: replyText }, finish_reason: null }] })}\n\n`,
        `data: ${JSON.stringify({ id: 'c1', object: 'chat.completion.chunk', created: 1, model: modelId, choices: [{ index: 0, delta: {}, finish_reason: 'stop' }], usage: { prompt_tokens: 5, completion_tokens: 3, total_tokens: 8 } })}\n\n`,
        'data: [DONE]\n\n',
      ].join('');
      res.writeHead(200, { 'content-type': 'text/event-stream' });
      res.end(sse);
      return;
    }
    res.writeHead(200, { 'content-type': 'application/json' });
    res.end(JSON.stringify({ data: [{ id: modelId, name: modelId }] }));
  });
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  const address = server.address();
  if (!address || typeof address === 'string') {
    throw new Error('Failed to bind test proxy server');
  }
  return {
    url: `http://127.0.0.1:${address.port}`,
    requests,
    close: () =>
      new Promise<void>((resolve, reject) =>
        server.close((error) => (error ? reject(error) : resolve())),
      ),
  };
}

function captureAndRestoreEnv(t: test.TestContext): void {
  const saved = {
    HTTP_PROXY: process.env.HTTP_PROXY,
    HTTPS_PROXY: process.env.HTTPS_PROXY,
    http_proxy: process.env.http_proxy,
    https_proxy: process.env.https_proxy,
    NO_PROXY: process.env.NO_PROXY,
    no_proxy: process.env.no_proxy,
  };
  t.after(() => {
    for (const [key, value] of Object.entries(saved)) {
      if (value === undefined) delete process.env[key];
      else process.env[key] = value;
    }
    resetInheritedProxyBaselineForTest();
    applyProxyEnvironment('');
  });
}

void test(
  'CR-055 routes discovery and provider probe through app proxy and restores inherited system proxy on clear',
  { timeout: 25_000 },
  async (t) => {
    captureAndRestoreEnv(t);
    const inheritedProxy = await startLocalHttpProxy('inherited-model');
    t.after(() => inheritedProxy.close());
    const appProxy = await startLocalHttpProxy('proxied-model');
    t.after(() => appProxy.close());

    process.env.HTTP_PROXY = inheritedProxy.url;
    process.env.HTTPS_PROXY = inheritedProxy.url;
    delete process.env.NO_PROXY;
    delete process.env.no_proxy;
    resetInheritedProxyBaselineForTest();

    const rt = await createTestRuntime(t);
    await rt.api('/api/settings/advanced', {
      method: 'PATCH',
      body: JSON.stringify({ httpProxy: appProxy.url }),
    });
    assert.equal(process.env.HTTP_PROXY, appProxy.url);

    const discovered = await discoverProviderModels({
      baseUrl: 'http://upstream-proxy-check.invalid/v1',
      apiKey: 'test-key',
      directoryProtocol: 'openai',
    });
    assert.deepEqual(
      discovered.map((m) => m.id),
      ['proxied-model'],
    );

    const summary: ProviderSummary = {
      id: 'proxy-provider',
      name: 'Proxy Provider',
      isCustom: true,
      enabled: true,
      api: 'openai-completions',
      baseUrl: 'http://upstream-probe-check.invalid/v1',
      directoryProtocol: 'openai',
      configured: true,
      authSource: 'api_key',
      modelCount: 1,
      lastCheck: null,
    };
    const probe = await probeProviderEndpoint(summary, 'test-key');
    assert.equal(probe.ok, true);
    assert.ok(
      appProxy.requests.some((u) =>
        u.includes('upstream-probe-check.invalid/v1/models'),
      ),
    );

    await rt.api('/api/settings/advanced', {
      method: 'PATCH',
      body: JSON.stringify({ httpProxy: '' }),
    });
    assert.equal(process.env.HTTP_PROXY, inheritedProxy.url);
    const restored = await discoverProviderModels({
      baseUrl: 'http://upstream-inherited-check.invalid/v1',
      apiKey: 'test-key',
      directoryProtocol: 'openai',
    });
    assert.deepEqual(
      restored.map((m) => m.id),
      ['inherited-model'],
    );
  },
);

void test(
  'CR-055 routes Pi SDK model inference through configured app proxy',
  { timeout: 25_000 },
  async (t) => {
    captureAndRestoreEnv(t);
    const appProxy = await startLocalHttpProxy('proxied-model');
    t.after(() => appProxy.close());
    delete process.env.NO_PROXY;
    delete process.env.no_proxy;
    resetInheritedProxyBaselineForTest();

    const rt = await createTestRuntime(t);
    await rt.api('/api/settings/advanced', {
      method: 'PATCH',
      body: JSON.stringify({ httpProxy: appProxy.url }),
    });
    await registerProvider(rt, 'http://upstream-infer-check.invalid/v1', {
      id: 'proxy-infer',
      name: 'Proxy Infer',
      modelId: 'proxied-model',
      modelName: 'Proxied Model',
    });
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const submitted = await rt.api<{ session: { id: string } }>(
      '/api/sessions/submit',
      {
        method: 'POST',
        body: JSON.stringify({
          text: 'hello via proxy',
          modelProvider: 'proxy-infer',
          modelId: 'proxied-model',
        }),
      },
    );
    await ws.waitFor(
      (ev) =>
        ev.type === 'session.status' &&
        ev.sessionId === submitted.body.session.id &&
        ev.status === 'completed',
    );
    assert.ok(
      appProxy.requests.some((u) =>
        u.includes('upstream-infer-check.invalid/v1/chat/completions'),
      ),
    );
  },
);

void test(
  'CR-055 rejects unsupported proxy protocols without mutating stored settings and redacts credentials',
  { timeout: 25_000 },
  async (t) => {
    captureAndRestoreEnv(t);
    const rt = await createTestRuntime(t);

    const res = await fetch(`${rt.baseUrl}/api/settings/advanced`, {
      method: 'PATCH',
      headers: {
        authorization: `Bearer ${rt.token}`,
        'content-type': 'application/json',
      },
      body: JSON.stringify({
        httpProxy: 'socks5://user:secret@127.0.0.1:1080',
      }),
    });
    assert.equal(res.status, 400);
    const bodyText = await res.text();
    assert.ok(!bodyText.includes('secret'));
    const parsed = JSON.parse(bodyText) as { error: string };
    assert.equal(parsed.error, 'invalid_proxy_url');

    const saved = await rt.api<{ advanced: { httpProxy: string } }>(
      '/api/settings/advanced',
    );
    assert.equal(saved.body.advanced.httpProxy, '');
    assert.equal(
      sanitizeCredentialsInText(
        'connect failed via http://alice:topsecret@proxy.local:8080/path',
      ),
      'connect failed via http://***@proxy.local:8080/path',
    );
  },
);
