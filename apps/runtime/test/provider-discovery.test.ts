import assert from 'node:assert/strict';
import { once } from 'node:events';
import { createServer } from 'node:http';
import { test, type TestContext } from 'node:test';

import { createTestRuntime } from './helpers.js';

async function startDirectoryServer(
  t: TestContext,
  key: string,
): Promise<string> {
  const server = createServer((request, response) => {
    const url = new URL(request.url ?? '/', 'http://localhost');
    if (url.pathname !== '/v1/models') {
      response.writeHead(404).end();
      return;
    }
    if (request.headers.authorization === `Bearer ${key}`) {
      response.end(
        JSON.stringify({
          data: [
            { id: 'vendor/model' },
            { id: 'vendor/model' },
            { id: 'second', name: 'Second' },
          ],
        }),
      );
      return;
    }
    if (
      request.headers['x-api-key'] === key &&
      request.headers['anthropic-version'] === '2023-06-01'
    ) {
      response.end(
        JSON.stringify(
          url.searchParams.has('after_id')
            ? {
                data: [{ id: 'second', display_name: 'Second' }],
                has_more: false,
              }
            : {
                data: [{ id: 'vendor/model' }],
                has_more: true,
                last_id: 'vendor/model',
              },
        ),
      );
      return;
    }
    response.writeHead(401).end(key);
  });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(() => {
    server.closeAllConnections();
    server.close();
  });
  const address = server.address();
  assert.ok(address && typeof address !== 'string');
  return `http://127.0.0.1:${address.port}/v1`;
}

void test('Gemini directory pages preserve per-model limits and omit invalid fields', async (t) => {
  const server = createServer((request, response) => {
    const page = new URL(
      request.url ?? '/',
      'http://localhost',
    ).searchParams.get('pageToken');
    response.end(
      JSON.stringify(
        page === 'next'
          ? {
              models: [
                {
                  name: 'models/b',
                  inputTokenLimit: 1000,
                  outputTokenLimit: 2000,
                },
              ],
            }
          : {
              models: [
                {
                  name: 'models/a',
                  displayName: 'Alpha',
                  inputTokenLimit: 64000,
                  outputTokenLimit: 4000,
                },
              ],
              nextPageToken: 'next',
            },
      ),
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
  const rt = await createTestRuntime(t);
  const result = await rt.api('/api/providers/discover', {
    method: 'POST',
    body: JSON.stringify({
      baseUrl: `http://127.0.0.1:${address.port}/v1beta`,
      directoryProtocol: 'openai',
    }),
  });
  assert.deepEqual(result.body, {
    models: [
      {
        id: 'a',
        name: 'Alpha',
        capabilities: { contextWindow: 64000, maxTokens: 4000 },
      },
      { id: 'b', name: 'b', capabilities: { contextWindow: 1000 } },
    ],
  });
});

void test('directory discovery is independent of generation protocol and does not save credentials', async (t) => {
  const key = 'synthetic-directory-key';
  const baseUrl = await startDirectoryServer(t, key);
  const rt = await createTestRuntime(t);
  const before = await rt.api('/api/providers');
  const discover = (directoryProtocol: string, apiKey: string) =>
    rt.api<{ models: { id: string; name: string }[] }>(
      '/api/providers/discover',
      {
        method: 'POST',
        body: JSON.stringify({ baseUrl, apiKey, directoryProtocol }),
      },
    );
  const openai = await discover('openai', key);
  assert.equal(openai.status, 200);
  assert.deepEqual(openai.body.models, [
    { id: 'vendor/model', name: 'vendor/model' },
    { id: 'second', name: 'Second' },
  ]);
  const anthropic = await discover('anthropic', key);
  assert.equal(anthropic.status, 200);
  assert.deepEqual(anthropic.body.models, openai.body.models);
  const denied = await discover('openai', 'wrong-key');
  assert.equal(denied.status, 502);
  assert.equal(JSON.stringify(denied.body).includes(key), false);
  assert.deepEqual((await rt.api('/api/providers')).body, before.body);
  const created = await rt.api('/api/providers', {
    method: 'POST',
    body: JSON.stringify({
      id: 'custom-gateway',
      name: 'Custom Gateway',
      baseUrl,
      api: 'openai-completions',
      apiKey: key,
      models: openai.body.models.map((model) => ({
        ...model,
        reasoning: false,
        supportsImages: false,
        contextWindow: 32000,
        maxTokens: 4096,
      })),
    }),
  });
  assert.equal(created.status, 201);
  const catalog = await rt.api<{
    models: {
      providerId: string;
      modelId: string;
      contextWindow: number;
      available: boolean;
    }[];
  }>('/api/models');
  const imported = catalog.body.models.filter(
    (model) => model.providerId === 'custom-gateway',
  );
  assert.deepEqual(imported.map((model) => model.modelId).sort(), [
    'second',
    'vendor/model',
  ]);
  assert.ok(
    imported.every((model) => model.contextWindow === 32000 && model.available),
  );
});
