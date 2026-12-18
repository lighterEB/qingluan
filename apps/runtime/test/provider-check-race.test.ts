import assert from 'node:assert/strict';
import { once } from 'node:events';
import { createServer } from 'node:http';
import { test, type TestContext } from 'node:test';

import { createTestRuntime } from './helpers.js';

async function startDelayedProbeServer(t: TestContext) {
  let resolveStarted!: () => void;
  let resolveRelease!: () => void;
  const started = new Promise<void>((resolve) => {
    resolveStarted = resolve;
  });
  const release = new Promise<void>((resolve) => {
    resolveRelease = resolve;
  });
  const server = createServer(async (request, response) => {
    if (request.method === 'GET' && request.url === '/slow/models') {
      resolveStarted();
      await release;
      response.writeHead(200, { 'content-type': 'application/json' });
      response.end(JSON.stringify({ object: 'list', data: [] }));
      return;
    }
    if (request.method === 'GET' && request.url === '/fast/models') {
      response.writeHead(503, { 'content-type': 'application/json' });
      response.end(JSON.stringify({ error: 'unavailable' }));
      return;
    }
    response.writeHead(404).end();
  });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(async () => {
    resolveRelease();
    server.closeAllConnections();
    await new Promise<void>((resolve, reject) => {
      server.close((error) => (error ? reject(error) : resolve()));
    });
  });
  const address = server.address();
  assert.ok(address && typeof address !== 'string');
  return {
    baseUrl: `http://127.0.0.1:${address.port}`,
    started,
    release: () => resolveRelease(),
  };
}

function lastCheckOf<T>(
  providers: Array<{ id: string; lastCheck: T | null }>,
  id: string,
): T | null {
  return providers.find((provider) => provider.id === id)?.lastCheck ?? null;
}

void test(
  'stale connection check does not overwrite a newer provider address',
  { timeout: 20_000 },
  async (t) => {
    const probe = await startDelayedProbeServer(t);
    const rt = await createTestRuntime(t);
    const created = await rt.api('/api/providers', {
      method: 'POST',
      body: JSON.stringify({
        id: 'stale-check',
        name: 'Stale Check',
        api: 'openai-completions',
        baseUrl: `${probe.baseUrl}/slow`,
        apiKey: 'fixture-key',
      }),
    });
    assert.equal(created.status, 201);

    const pendingCheck = rt.api<{ result: { ok: boolean } }>(
      '/api/providers/stale-check/check',
      { method: 'POST' },
    );
    await probe.started;
    const patched = await rt.api('/api/providers/stale-check', {
      method: 'PATCH',
      body: JSON.stringify({ baseUrl: `${probe.baseUrl}/fast` }),
    });
    assert.equal(patched.status, 200);
    probe.release();
    const staleResult = await pendingCheck;
    assert.equal(staleResult.status, 200);
    assert.equal(staleResult.body.result.ok, true);

    const listed = await rt.api<{
      providers: Array<{ id: string; lastCheck: unknown }>;
    }>('/api/providers');
    assert.equal(lastCheckOf(listed.body.providers, 'stale-check'), null);

    const freshCheck = await rt.api<{
      result: { ok: boolean; statusCode: number };
    }>('/api/providers/stale-check/check', { method: 'POST' });
    assert.equal(freshCheck.status, 200);
    assert.equal(freshCheck.body.result.ok, false);
    assert.equal(freshCheck.body.result.statusCode, 503);
    const afterFresh = await rt.api<{
      providers: Array<{ id: string; lastCheck: { statusCode: number } }>;
    }>('/api/providers');
    assert.equal(
      lastCheckOf(afterFresh.body.providers, 'stale-check')?.statusCode,
      503,
    );
  },
);

void test(
  'stale connection check does not overwrite changed credential state',
  { timeout: 20_000 },
  async (t) => {
    const probe = await startDelayedProbeServer(t);
    const rt = await createTestRuntime(t);
    const created = await rt.api('/api/providers', {
      method: 'POST',
      body: JSON.stringify({
        id: 'credential-check',
        name: 'Credential Check',
        api: 'openai-completions',
        baseUrl: `${probe.baseUrl}/slow`,
        apiKey: 'fixture-key',
      }),
    });
    assert.equal(created.status, 201);

    const pendingCheck = rt.api<{ result: { ok: boolean } }>(
      '/api/providers/credential-check/check',
      { method: 'POST' },
    );
    await probe.started;
    const removed = await rt.api('/api/providers/credential-check/api-key', {
      method: 'DELETE',
    });
    assert.equal(removed.status, 200);
    probe.release();
    const staleResult = await pendingCheck;
    assert.equal(staleResult.status, 200);
    assert.equal(staleResult.body.result.ok, true);

    const listed = await rt.api<{
      providers: Array<{ id: string; lastCheck: unknown }>;
    }>('/api/providers');
    assert.equal(lastCheckOf(listed.body.providers, 'credential-check'), null);

    const freshCheck = await rt.api<{
      result: { ok: boolean; statusCode: number | null; message: string };
    }>('/api/providers/credential-check/check', { method: 'POST' });
    assert.equal(freshCheck.status, 200);
    assert.equal(freshCheck.body.result.ok, false);
    assert.equal(freshCheck.body.result.statusCode, null);
    assert.match(freshCheck.body.result.message, /凭据/);
  },
);
