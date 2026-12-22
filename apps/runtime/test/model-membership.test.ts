import assert from 'node:assert/strict';
import { DatabaseSync } from 'node:sqlite';
import { join } from 'node:path';
import { test } from 'node:test';

import { loadRuntimeConfig } from '../src/config.js';
import {
  SETTINGS_KEYS,
  SettingsStore,
  modelKey,
} from '../src/database/settings-store.js';
import {
  ProviderService,
  type ModelSummary,
} from '../src/settings/provider-service.js';
import { createTestRuntime } from './helpers.js';

void test('内置目录只有手动添加后才能使用，停用、移除及恢复凭据相互独立', async (t) => {
  const rt = await createTestRuntime(t);
  const list = async () =>
    (
      await rt.api<{ models: ModelSummary[] }>('/api/models')
    ).body.models.filter((m) => m.providerId === 'openai');
  const [first, second] = await list();
  assert.ok(first && second);
  const path = `/api/models/openai/${encodeURIComponent(first.modelId)}`;
  const membership = async (managed: boolean) =>
    rt.api(`${path}/membership`, {
      method: 'PUT',
      body: JSON.stringify({ managed }),
    });
  const toggle = async (enabled: boolean) =>
    rt.api(path, { method: 'PATCH', body: JSON.stringify({ enabled }) });
  const configure = async () =>
    rt.api('/api/providers/openai/api-key', {
      method: 'PUT',
      body: JSON.stringify({ apiKey: 'local-fixture' }),
    });
  assert.equal((await configure()).status, 200);
  assert.ok(
    (await list()).every((m) => !m.managed && !m.enabled && !m.available),
  );
  const count = async () =>
    (
      await rt.api<{ providers: { id: string; modelCount: number }[] }>(
        '/api/providers',
      )
    ).body.providers.find((p) => p.id === 'openai')?.modelCount;
  assert.equal(await count(), 0);
  assert.equal((await toggle(true)).status, 400);
  const setDefault = async () =>
    rt.api('/api/settings', {
      method: 'PATCH',
      body: JSON.stringify({
        defaultModel: {
          mode: 'fixed',
          providerId: first.providerId,
          modelId: first.modelId,
        },
      }),
    });
  assert.equal((await setDefault()).status, 400);
  assert.equal((await membership(true)).status, 204);
  assert.equal(await count(), 1);
  assert.equal((await setDefault()).status, 200);
  assert.deepEqual(
    (await list()).filter((m) => m.available).map((m) => m.modelId),
    [first.modelId],
  );
  assert.equal((await toggle(false)).status, 200);
  await membership(true);
  const disabled = (await list())[0];
  assert.ok(disabled.managed && !disabled.enabled && !disabled.available);
  assert.equal((await membership(false)).status, 204);
  assert.equal((await list())[0].managed, false);
  await membership(true);
  assert.equal((await list())[0].available, true);
  await rt.api('/api/providers/openai/api-key', { method: 'DELETE' });
  const removed = (await list())[0];
  assert.ok(removed.managed && !removed.available);
  await configure();
  assert.equal((await list())[0].available, true);
});

void test('旧库仅首次迁入配置和引用，移除后重启不会自动添加', async (t) => {
  const rt = await createTestRuntime(t);
  const config = loadRuntimeConfig({
    QINGLUAN_DATA_DIR: rt.dataDir,
    QINGLUAN_RUNTIME_TOKEN: 'test',
  });
  // 先释放第二个 SQLite 连接，再由 createTestRuntime 的清理钩子删除目录。
  using db = new DatabaseSync(join(rt.dataDir, 'qingluan.sqlite'));
  const store = new SettingsStore(db);
  await rt.api('/api/providers/openai/api-key', {
    method: 'PUT',
    body: JSON.stringify({ apiKey: 'local-fixture' }),
  });
  const all = (await rt.api<{ models: ModelSummary[] }>('/api/models')).body
    .models;
  const first = all.find((m) => m.providerId === 'openai');
  const other = all.find((m) => m.providerId === 'anthropic');
  assert.ok(first && other);
  store.setJson(SETTINGS_KEYS.disabledModels, [
    modelKey(first.providerId, first.modelId),
  ]);
  store.setJson(SETTINGS_KEYS.defaultModel, {
    mode: 'fixed',
    providerId: other.providerId,
    modelId: other.modelId,
  });
  db.prepare('DELETE FROM app_settings WHERE key=?').run(
    SETTINGS_KEYS.managedBuiltinModels,
  );
  const legacy = await ProviderService.create(config, store);
  const models = legacy.listModels();
  assert.ok(models.some((m) => m.providerId === 'openai' && m.available));
  assert.ok(
    models.some(
      (m) =>
        m.providerId === 'openai' &&
        m.modelId === first.modelId &&
        m.managed &&
        !m.enabled,
    ),
  );
  assert.ok(
    models.some(
      (m) =>
        m.providerId === 'anthropic' &&
        m.modelId === other.modelId &&
        m.managed,
    ),
  );
  legacy.setModelManaged(first.providerId, first.modelId, false);
  const restarted = await ProviderService.create(config, store);
  assert.throws(() => restarted.resolveEffectiveModel(first), {
    code: 'model_unavailable',
  });
  assert.ok(
    !restarted
      .listModels()
      .find((m) => m.providerId === 'openai' && m.modelId === first.modelId)
      ?.managed,
  );
});
