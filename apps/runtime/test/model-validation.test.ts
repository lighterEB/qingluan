import assert from 'node:assert/strict';
import { once } from 'node:events';
import { createServer } from 'node:http';
import { test, type TestContext } from 'node:test';

import { createTestRuntime } from './helpers.js';

async function startModelDirectory(t: TestContext): Promise<string> {
  const server = createServer((request, response) => {
    if (request.method === 'GET' && request.url === '/v1/models') {
      response.writeHead(200, { 'content-type': 'application/json' });
      response.end(
        JSON.stringify({
          object: 'list',
          data: [
            { id: 'new-model', display_name: 'New Model' },
            { id: 'base-model', display_name: 'Base Model' },
          ],
        }),
      );
      return;
    }
    response.writeHead(404).end();
  });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(async () => {
    server.closeAllConnections();
    await new Promise<void>((resolve, reject) => {
      server.close((error) => (error ? reject(error) : resolve()));
    });
  });
  const address = server.address();
  assert.ok(address && typeof address !== 'string');
  return `http://127.0.0.1:${address.port}/v1`;
}

function modelInput(overrides: Record<string, unknown> = {}) {
  return {
    id: 'base-model',
    name: 'Base Model',
    reasoning: true,
    contextWindow: 4096,
    maxTokens: 1024,
    thinkingLevels: ['off', 'low', 'high'],
    ...overrides,
  };
}

type RequestResult = Promise<{ status: number; body: { error?: string } }>;

async function expectInvalid(
  pending: RequestResult,
  code: string,
): Promise<void> {
  const response = await pending;
  assert.equal(response.status, 400);
  assert.equal(response.body.error, code);
}

void test(
  'batch provider model creation rejects invalid limits and thinking levels',
  { timeout: 25_000 },
  async (t) => {
    const baseUrl = await startModelDirectory(t);
    const rt = await createTestRuntime(t);
    const request = (body: object): RequestResult =>
      rt.api('/api/providers', { method: 'POST', body: JSON.stringify(body) });
    const base = {
      name: 'Invalid Provider',
      api: 'openai-completions',
      baseUrl,
    };

    await expectInvalid(
      request({
        ...base,
        id: 'invalid-thinking-batch',
        models: [modelInput({ thinkingLevels: ['turbo'] })],
      }),
      'invalid_thinking_level',
    );
    await expectInvalid(
      request({
        ...base,
        id: 'invalid-limits-batch',
        models: [modelInput({ maxTokens: 8192 })],
      }),
      'invalid_model_limits',
    );
    await expectInvalid(
      request({
        ...base,
        id: 'zero-limit-batch',
        models: [modelInput({ contextWindow: 0 })],
      }),
      'invalid_model_limits',
    );
  },
);

void test(
  'single model create and update reuse the same validation rules',
  { timeout: 25_000 },
  async (t) => {
    const baseUrl = await startModelDirectory(t);
    const rt = await createTestRuntime(t);
    const request = (
      method: string,
      path: string,
      body: object,
    ): RequestResult => rt.api(path, { method, body: JSON.stringify(body) });
    const providerPath = '/api/providers/validation-provider';
    const createdProvider = await request('POST', '/api/providers', {
      id: 'validation-provider',
      name: 'Validation Provider',
      api: 'openai-completions',
      baseUrl,
      models: [modelInput()],
    });
    assert.equal(createdProvider.status, 201);

    const invalidCases: Array<[string, Record<string, unknown>, string]> = [
      ['limit-model', { maxTokens: 8192 }, 'invalid_model_limits'],
      ['zero-model', { contextWindow: 0 }, 'invalid_model_limits'],
      [
        'thinking-model',
        { thinkingLevels: ['turbo'] },
        'invalid_thinking_level',
      ],
      [
        'thinking-map-model',
        { thinkingLevelMap: { turbo: 'x' } },
        'invalid_thinking_level',
      ],
    ];
    for (const [id, overrides, code] of invalidCases) {
      await expectInvalid(
        request(
          'POST',
          `${providerPath}/models`,
          modelInput({ id, ...overrides }),
        ),
        code,
      );
    }

    const validModel = await request(
      'POST',
      `${providerPath}/models`,
      modelInput({
        id: 'valid-model',
        thinkingLevels: ['off', 'low'],
        thinkingLevelMap: { low: 'minimal' },
      }),
    );
    assert.equal(validModel.status, 201);

    const modelPath = '/api/models/validation-provider/base-model';
    await expectInvalid(
      request('PUT', modelPath, modelInput({ maxTokens: 8192 })),
      'invalid_model_limits',
    );
    await expectInvalid(
      request('PUT', modelPath, modelInput({ thinkingLevels: ['turbo'] })),
      'invalid_thinking_level',
    );
  },
);

void test(
  'directory model import and settings update share model validation errors',
  { timeout: 25_000 },
  async (t) => {
    const baseUrl = await startModelDirectory(t);
    const rt = await createTestRuntime(t);
    const request = (
      method: string,
      path: string,
      body?: object,
    ): RequestResult =>
      rt.api(path, {
        method,
        ...(body ? { body: JSON.stringify(body) } : {}),
      });
    const providerPath = '/api/providers/validation-provider';
    const createdProvider = await request('POST', '/api/providers', {
      id: 'validation-provider',
      name: 'Validation Provider',
      api: 'openai-completions',
      baseUrl,
      models: [modelInput()],
    });
    assert.equal(createdProvider.status, 201);
    const refreshed = await rt.api<{ refreshedAt: string }>(
      `${providerPath}/refresh`,
      { method: 'POST' },
    );
    assert.equal(refreshed.status, 200);
    const refreshedAt = refreshed.body.refreshedAt;

    const invalidImports: Array<[Record<string, unknown>, string]> = [
      [{ maxTokens: 8192 }, 'invalid_model_limits'],
      [{ contextWindow: 0 }, 'invalid_model_limits'],
      [{ thinkingLevels: ['turbo'] }, 'invalid_thinking_level'],
    ];
    for (const [overrides, code] of invalidImports) {
      await expectInvalid(
        request('POST', `${providerPath}/import-models`, {
          refreshedAt,
          models: [modelInput({ id: 'new-model', ...overrides })],
        }),
        code,
      );
    }

    await expectInvalid(
      request('PATCH', '/api/settings', {
        approvalPolicy: 'high_risk',
        defaultThinkingLevel: 'turbo',
      }),
      'invalid_thinking_level',
    );
    const unchanged = await rt.api<{
      settings: { approvalPolicy: string; defaultThinkingLevel: string };
    }>('/api/settings');
    assert.equal(unchanged.body.settings.approvalPolicy, 'always');
    assert.equal(unchanged.body.settings.defaultThinkingLevel, 'medium');

    const validSettings = await request('PATCH', '/api/settings', {
      defaultThinkingLevel: 'high',
    });
    assert.equal(validSettings.status, 200);
    const updated = await rt.api<{
      settings: { defaultThinkingLevel: string };
    }>('/api/settings');
    assert.equal(updated.body.settings.defaultThinkingLevel, 'high');
  },
);
