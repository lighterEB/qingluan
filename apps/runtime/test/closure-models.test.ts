import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createTestRuntime, startFakeModelServer } from './helpers.js';
import { registerProvider } from './policy-helpers.js';

void test(
  'custom model edit preserves identity and enabled state, rejects renaming',
  { timeout: 20000 },
  async (t) => {
    const model = await startFakeModelServer(t);
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const path = '/api/models/fake-provider/fake-text';
    const disabled = await rt.api(path, {
      method: 'PATCH',
      body: JSON.stringify({ enabled: false }),
    });
    assert.equal(disabled.status, 200);
    const input = {
      id: 'fake-text',
      name: 'Edited model',
      reasoning: true,
      thinkingLevels: ['off', 'low'],
      supportsImages: true,
      contextWindow: 16384,
      maxTokens: 512,
    };
    const changed = await rt.api<{
      model: {
        modelId: string;
        name: string;
        enabled: boolean;
        thinkingLevels: string[];
        contextWindow: number;
        supportsImages: boolean;
      };
    }>(path, { method: 'PUT', body: JSON.stringify(input) });
    assert.equal(changed.status, 200);
    assert.equal(changed.body.model.modelId, 'fake-text');
    assert.equal(changed.body.model.name, input.name);
    assert.equal(changed.body.model.enabled, false);
    assert.equal(changed.body.model.contextWindow, input.contextWindow);
    assert.equal(changed.body.model.supportsImages, true);
    assert.deepEqual(changed.body.model.thinkingLevels, ['off', 'low']);
    const rejected = await rt.api(path, {
      method: 'PUT',
      body: JSON.stringify({ ...input, id: 'other-id' }),
    });
    assert.equal(rejected.status, 400);
    const listed = await rt.api<{
      models: Array<{ providerId: string; modelId: string; name: string }>;
    }>('/api/models');
    const models = listed.body.models.filter(
      (m) => m.providerId === 'fake-provider',
    );
    assert.equal(models.length, 1);
    assert.equal(models[0]?.name, input.name);
  },
);
