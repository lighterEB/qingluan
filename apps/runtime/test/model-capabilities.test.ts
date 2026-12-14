import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';
import { ModelRuntime } from '@earendil-works/pi-coding-agent';
import type { ModelSummary } from '../src/settings/provider-types.js';
import { createTestRuntime } from './helpers.js';

void test('manual capability edits project actual Pi thinking maps and protocol compatibility', async (t) => {
  const rt = await createTestRuntime(t);
  const provider = 'capability-gateway';
  const input = {
    id: 'test-reasoning-model',
    name: 'Test reasoning model',
    reasoning: false,
    contextWindow: 32000,
    maxTokens: 4096,
    discovered: true,
  };
  const created = await rt.api('/api/providers', {
    method: 'POST',
    body: JSON.stringify({
      id: provider,
      name: 'Gateway',
      api: 'openai-completions',
      baseUrl: 'http://127.0.0.1:12345/v1',
      apiKey: 'fixture',
      models: [input],
    }),
  });
  assert.equal(created.status, 201);
  const list = async () =>
    (await rt.api<{ models: ModelSummary[] }>('/api/models')).body.models.find(
      (m) => m.providerId === provider,
    )!;
  assert.equal((await list()).capabilitySource, 'unconfirmed');
  const updated = await rt.api<{ model: ModelSummary }>(
    `/api/models/${provider}/${input.id}`,
    {
      method: 'PUT',
      body: JSON.stringify({
        ...input,
        reasoning: true,
        supportsImages: true,
        thinkingLevels: ['off', 'high', 'max'],
        thinkingLevelMap: { high: 'medium', max: 'high' },
        compat: { supportsStore: false, maxTokensField: 'max_tokens' },
      }),
    },
  );
  assert.equal(updated.status, 200);
  assert.equal(updated.body.model.capabilitySource, 'manual');
  assert.deepEqual(updated.body.model.thinkingLevels, ['off', 'high', 'max']);
  assert.deepEqual(updated.body.model.thinkingLevelMap, {
    high: 'medium',
    max: 'high',
  });
  const modelsPath = join(rt.dataDir, 'agent', 'models.json');
  const runtime = await ModelRuntime.create({
    modelsPath,
    authPath: join(rt.dataDir, 'agent', 'auth.json'),
    allowModelNetwork: false,
    refreshOnCreate: false,
  });
  await runtime.refresh({ allowNetwork: false });
  const model = runtime.getModel(provider, input.id);
  assert.equal(model?.thinkingLevelMap?.high, 'medium');
  assert.equal(model?.thinkingLevelMap?.max, 'high');
  assert.equal(model?.thinkingLevelMap?.off, undefined);
  assert.ok(model?.input.includes('image'));
  const file = await readFile(modelsPath, 'utf8');
  assert.match(file, /"supportsStore": false/);
  assert.match(file, /"maxTokensField": "max_tokens"/);
});
