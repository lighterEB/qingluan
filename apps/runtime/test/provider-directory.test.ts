import assert from 'node:assert/strict';
import { once } from 'node:events';
import { createServer } from 'node:http';
import { test, type TestContext } from 'node:test';
import type { ModelSummary } from '../src/settings/provider-types.js';
import { createTestRuntime } from './helpers.js';

async function startDirectory(
  t: TestContext,
  metadata: Record<string, unknown> = {},
) {
  let ids = ['kept', 'gone'];
  let status = 200;
  const server = createServer((req, res) => {
    if (req.headers['x-api-key'] !== 'directory-test-key') {
      res.writeHead(401).end();
      return;
    }
    res.writeHead(status).end(
      JSON.stringify({
        data: ids.map((id) => ({
          id,
          display_name: 'remote ' + id,
          ...metadata,
        })),
        has_more: false,
      }),
    );
  });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(() => {
    server.closeAllConnections();
    server.close();
  });
  const address = server.address();
  assert.ok(address && typeof address !== 'string');
  return {
    url: `http://127.0.0.1:${address.port}/v1`,
    setIds(value: string[]) {
      ids = value;
    },
    setStatus(value: number) {
      status = value;
    },
  };
}

function gateway(baseUrl: string) {
  return {
    id: 'directory-gateway',
    name: 'Gateway',
    api: 'openai-completions',
    directoryProtocol: 'anthropic',
    baseUrl,
    apiKey: 'directory-test-key',
  };
}

void test('refresh and import use the selected directory snapshot for model capabilities', async (t) => {
  const directory = await startDirectory(t, {
    context_length: 64000,
    top_provider: { max_completion_tokens: 4096 },
    supported_parameters: ['reasoning'],
    architecture: { input_modalities: ['text', 'image'] },
  });
  const rt = await createTestRuntime(t);
  const provider = '/api/providers/directory-gateway';
  const created = await rt.api('/api/providers', {
    method: 'POST',
    body: JSON.stringify(gateway(directory.url)),
  });
  assert.equal(created.status, 201);
  const { body } = await rt.api<{
    models: { capabilities: unknown }[];
    refreshedAt: string;
  }>(provider + '/refresh', { method: 'POST' });
  assert.deepEqual(body.models[0].capabilities, {
    contextWindow: 64000,
    maxTokens: 4096,
    reasoning: true,
    supportsImages: true,
  });
  const imported = await rt.api(provider + '/import-models', {
    method: 'POST',
    body: JSON.stringify({
      refreshedAt: body.refreshedAt,
      models: [{ ...model('kept'), reasoning: false, supportsImages: false }],
    }),
  });
  assert.equal(imported.status, 204);
  const catalog = await rt.api<{ models: ModelSummary[] }>('/api/models');
  const saved = catalog.body.models.find(
    (entry) =>
      entry.providerId === 'directory-gateway' && entry.modelId === 'kept',
  );
  assert.equal(saved?.reasoning, true);
  assert.equal(saved?.supportsImages, true);
  assert.equal(saved?.capabilitySource, 'directory');
  assert.deepEqual(saved?.thinkingLevels, ['off']);
});

function model(id: string, discovered = true) {
  return {
    id,
    name: 'local ' + id,
    reasoning: true,
    supportsImages: true,
    thinkingLevels: ['off', 'high'],
    contextWindow: 64000,
    maxTokens: 4096,
    discovered,
  };
}

void test('refresh preserves custom fields, manual models, disabled state and fixed default; imports only selected new models', async (t) => {
  const directory = await startDirectory(t);
  const rt = await createTestRuntime(t);
  const request = (method: string, path: string, body?: object) =>
    rt.api(path, { method, ...(body ? { body: JSON.stringify(body) } : {}) });
  const provider = '/api/providers/directory-gateway';
  assert.equal(
    (
      await request('POST', '/api/providers', {
        ...gateway(directory.url),
        models: [model('kept'), model('gone'), model('manual', false)],
      })
    ).status,
    201,
  );
  assert.equal(
    (
      await request('PATCH', '/api/models/directory-gateway/kept', {
        enabled: false,
      })
    ).status,
    200,
  );
  const fixed = {
    mode: 'fixed',
    providerId: 'directory-gateway',
    modelId: 'gone',
  };
  assert.equal(
    (await request('PATCH', '/api/settings', { defaultModel: fixed })).status,
    200,
  );
  const catalog = async () =>
    (
      await rt.api<{ models: ModelSummary[] }>('/api/models')
    ).body.models.filter((m) => m.providerId === 'directory-gateway');
  directory.setIds(['kept', 'new-one', 'new-two']);
  const refreshed = await rt.api<{
    models: { id: string; name: string }[];
    refreshedAt: string;
    missingCount: number;
  }>(provider + '/refresh', { method: 'POST' });
  assert.equal(refreshed.status, 200);
  assert.deepEqual(
    refreshed.body.models.map((m) => m.id),
    ['new-one', 'new-two'],
  );
  assert.equal(refreshed.body.missingCount, 1);
  const before = await catalog();
  const kept = before.find((m) => m.modelId === 'kept')!;
  const gone = before.find((m) => m.modelId === 'gone')!;
  assert.equal(kept.name, 'local kept');
  assert.equal(kept.contextWindow, 64000);
  assert.equal(kept.supportsImages, true);
  assert.equal(kept.enabled, false);
  assert.equal(gone.directoryMissing, true);
  assert.equal(gone.available, false);
  assert.equal(before.find((m) => m.modelId === 'manual')?.available, true);
  assert.deepEqual(
    (await rt.api<{ settings: { defaultModel: unknown } }>('/api/settings'))
      .body.settings.defaultModel,
    fixed,
  );
  const selected = {
    refreshedAt: refreshed.body.refreshedAt,
    models: [model('new-one')],
  };
  assert.equal(
    (await request('POST', provider + '/import-models', selected)).status,
    204,
  );
  assert.equal(
    (await request('POST', provider + '/import-models', selected)).status,
    409,
  );
  const imported = await catalog();
  const added = imported.find((m) => m.modelId === 'new-one');
  assert.equal(added?.reasoning, false);
  assert.equal(added?.supportsImages, false);
  assert.equal(added?.capabilitySource, 'unconfirmed');
  assert.equal(
    imported.some((m) => m.modelId === 'new-two'),
    false,
  );
  directory.setStatus(503);
  assert.equal((await request('POST', provider + '/refresh')).status, 502);
  assert.deepEqual(await catalog(), imported);
  directory.setStatus(200);
  directory.setIds(['kept', 'gone', 'new-one']);
  assert.equal((await request('POST', provider + '/refresh')).status, 200);
  assert.equal(
    (await catalog()).find((m) => m.modelId === 'gone')?.available,
    true,
  );
});
