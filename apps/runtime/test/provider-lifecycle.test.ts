import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
  connectTestWs,
  createTestRuntime,
  startFakeModelServer,
  streamFakeText,
} from './helpers.js';
import { waitCompleted } from './policy-helpers.js';

const timeout = { timeout: 25_000 };

type Runtime = Awaited<ReturnType<typeof createTestRuntime>>;

interface SettingsResponse {
  settings: { disabledProviders: string[]; disabledModels: string[] };
}

const modelInput = {
  id: 'reuse-model',
  name: 'Reuse Model',
  reasoning: false,
  contextWindow: 8192,
  maxTokens: 512,
};

function createReuseProvider(rt: Runtime, baseUrl: string) {
  return rt.api<{ provider: { id: string; enabled: boolean } }>(
    '/api/providers',
    {
      method: 'POST',
      body: JSON.stringify({
        id: 'reuse-provider',
        name: 'Reuse Provider',
        api: 'openai-completions',
        baseUrl,
        apiKey: 'fixture-key',
        models: [modelInput],
      }),
    },
  );
}

async function createHistoryBindings(
  rt: Runtime,
  ws: Awaited<ReturnType<typeof connectTestWs>>,
) {
  const assistant = await rt.api<{ assistant: { id: string } }>(
    '/api/assistants',
    {
      method: 'POST',
      body: JSON.stringify({
        name: '历史绑定助手',
        modelProvider: 'reuse-provider',
        modelId: 'reuse-model',
      }),
    },
  );
  assert.equal(assistant.status, 201);
  const submitted = await rt.api<{ session: { id: string } }>(
    '/api/sessions/submit',
    {
      method: 'POST',
      body: JSON.stringify({
        text: '你好',
        modelProvider: 'reuse-provider',
        modelId: 'reuse-model',
      }),
    },
  );
  assert.equal(submitted.status, 201);
  await waitCompleted(ws, submitted.body.session.id);
  return {
    assistantId: assistant.body.assistant.id,
    sessionId: submitted.body.session.id,
  };
}

async function assertHistoryBindings(
  rt: Runtime,
  assistantId: string,
  sessionId: string,
): Promise<void> {
  const assistants = await rt.api<{
    assistants: Array<{
      id: string;
      modelProvider: string | null;
      modelId: string | null;
    }>;
  }>('/api/assistants');
  const preserved = assistants.body.assistants.find(
    (item) => item.id === assistantId,
  );
  assert.equal(preserved?.modelProvider, 'reuse-provider');
  assert.equal(preserved?.modelId, 'reuse-model');
  const detail = await rt.api<{
    session: {
      modelProvider: string | null;
      modelId: string | null;
      modelOverrideProvider: string | null;
      modelOverrideId: string | null;
    };
  }>(`/api/sessions/${sessionId}`);
  assert.equal(detail.status, 200);
  assert.equal(detail.body.session.modelProvider, 'reuse-provider');
  assert.equal(detail.body.session.modelId, 'reuse-model');
  assert.equal(detail.body.session.modelOverrideProvider, 'reuse-provider');
  assert.equal(detail.body.session.modelOverrideId, 'reuse-model');
}

void test(
  'deleting and recreating a model clears its disabled flag',
  timeout,
  async (t) => {
    const model = await startFakeModelServer(t);
    const rt = await createTestRuntime(t);
    const created = await createReuseProvider(rt, model.baseUrl);
    assert.equal(created.status, 201);
    assert.equal(created.body.provider.enabled, true);

    const disabled = await rt.api('/api/models/reuse-provider/reuse-model', {
      method: 'PATCH',
      body: JSON.stringify({ enabled: false }),
    });
    assert.equal(disabled.status, 200);
    const before = await rt.api<SettingsResponse>('/api/settings');
    assert.ok(
      before.body.settings.disabledModels.includes(
        'reuse-provider::reuse-model',
      ),
    );
    const deleted = await rt.api('/api/models/reuse-provider/reuse-model', {
      method: 'DELETE',
    });
    assert.equal(deleted.status, 204);
    const after = await rt.api<SettingsResponse>('/api/settings');
    assert.equal(
      after.body.settings.disabledModels.includes(
        'reuse-provider::reuse-model',
      ),
      false,
    );
    const recreated = await rt.api<{
      model: { enabled: boolean; available: boolean };
    }>('/api/providers/reuse-provider/models', {
      method: 'POST',
      body: JSON.stringify(modelInput),
    });
    assert.equal(recreated.status, 201);
    assert.equal(recreated.body.model.enabled, true);
    assert.equal(recreated.body.model.available, true);
  },
);

void test(
  'deleting and recreating a provider clears disabled flags and preserves history bindings',
  timeout,
  async (t) => {
    const model = await startFakeModelServer(t, (res) => streamFakeText(res));
    const rt = await createTestRuntime(t);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());
    const created = await createReuseProvider(rt, model.baseUrl);
    assert.equal(created.status, 201);
    const history = await createHistoryBindings(rt, ws);

    const disabledProvider = await rt.api('/api/providers/reuse-provider', {
      method: 'PATCH',
      body: JSON.stringify({ enabled: false }),
    });
    assert.equal(disabledProvider.status, 200);
    const disabledModel = await rt.api(
      '/api/models/reuse-provider/reuse-model',
      { method: 'PATCH', body: JSON.stringify({ enabled: false }) },
    );
    assert.equal(disabledModel.status, 200);
    const deleted = await rt.api('/api/providers/reuse-provider', {
      method: 'DELETE',
    });
    assert.equal(deleted.status, 204);
    const afterDelete = await rt.api<SettingsResponse>('/api/settings');
    assert.equal(
      afterDelete.body.settings.disabledProviders.includes('reuse-provider'),
      false,
    );
    assert.equal(
      afterDelete.body.settings.disabledModels.some((key) =>
        key.startsWith('reuse-provider::'),
      ),
      false,
    );
    await assertHistoryBindings(rt, history.assistantId, history.sessionId);

    const recreated = await createReuseProvider(rt, model.baseUrl);
    assert.equal(recreated.status, 201);
    assert.equal(recreated.body.provider.enabled, true);
    const models = await rt.api<{
      models: Array<{
        providerId: string;
        modelId: string;
        enabled: boolean;
        available: boolean;
      }>;
    }>('/api/models');
    const found = models.body.models.find(
      (item) =>
        item.providerId === 'reuse-provider' && item.modelId === 'reuse-model',
    );
    assert.equal(found?.enabled, true);
    assert.equal(found?.available, true);
  },
);
