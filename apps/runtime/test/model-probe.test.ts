import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  createTestRuntime,
  startFakeModelServer,
  streamFakeText,
} from './helpers.js';
import { registerProvider } from './policy-helpers.js';
import type { ModelCheckResult } from '../src/settings/model-probe.js';

void test('model probe uses saved Pi configuration, makes a bounded text request and never creates a session', async (t) => {
  const server = await startFakeModelServer(t, (res, n) => {
    if (n === 1) return streamFakeText(res, ['OK']);
    res
      .writeHead(403, { 'Content-Type': 'application/json' })
      .end(
        JSON.stringify({ error: { message: 'private gateway diagnostic' } }),
      );
  });
  const rt = await createTestRuntime(t);
  await registerProvider(rt, server.baseUrl);
  const before = await rt.api('/api/settings');
  const sessionsBefore = await rt.api('/api/sessions');
  const path = '/api/models/fake-provider/fake-text/check';
  const success = await rt.api<{ result: ModelCheckResult }>(path, {
    method: 'POST',
  });
  assert.equal(success.status, 200);
  assert.equal(success.body.result.ok, true);
  const request = JSON.parse(server.requests[0]) as Record<string, unknown>;
  assert.equal(request.model, 'fake-text');
  assert.equal(request.max_completion_tokens ?? request.max_tokens, 32);
  assert.equal(request.tools, undefined);
  const failure = await rt.api<{ result: ModelCheckResult }>(path, {
    method: 'POST',
  });
  assert.equal(failure.status, 200);
  assert.equal(failure.body.result.ok, false);
  assert.ok(
    !JSON.stringify(failure.body).includes('private gateway diagnostic'),
  );
  assert.deepEqual((await rt.api('/api/settings')).body, before.body);
  assert.deepEqual((await rt.api('/api/sessions')).body, sessionsBefore.body);
  await rt.api('/api/models/fake-provider/fake-text', {
    method: 'PATCH',
    body: JSON.stringify({ enabled: false }),
  });
  assert.equal((await rt.api(path, { method: 'POST' })).status, 400);
  assert.equal(server.requests.length, 2);
});
