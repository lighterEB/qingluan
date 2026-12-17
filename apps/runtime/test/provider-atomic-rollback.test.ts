import assert from 'node:assert/strict';
import { readdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import {
  addCustomProvider,
  updateCustomProviderConfig,
  type CustomProviderDeps,
} from '../src/settings/custom-providers.js';
import { ensureModelsJson } from '../src/settings/provider-types.js';
import { createTestRuntime } from './helpers.js';

void test(
  'CR-051 rolls back SQLite and models.json when setApiKey fails during addCustomProvider',
  { timeout: 25_000 },
  async (t) => {
    const rt = await createTestRuntime(t);
    const modelsPath = join(rt.dataDir, 'agent', 'models.json');
    const providerService = rt.server.providerService;
    const settingsStore = (
      providerService as unknown as {
        settingsStore: CustomProviderDeps['settingsStore'];
      }
    ).settingsStore;

    const getSummary = (id: string) => {
      const found = providerService.listProviders().find((p) => p.id === id);
      if (!found) throw new Error(`provider ${id} not found`);
      return found;
    };

    await assert.rejects(
      addCustomProvider(
        {
          modelsPath,
          modelRuntime: providerService.modelRuntime,
          settingsStore,
          checkResults: new Map(),
          getProviderSummaryOrThrow: getSummary,
          listModels: () => providerService.listModels(),
          setApiKey: async () => {
            throw new Error('simulated auth.json write failure');
          },
        },
        {
          id: 'rollback-provider',
          name: 'Rollback Provider',
          api: 'openai-completions',
          baseUrl: 'https://example.invalid/v1',
          apiKey: 'secret-key',
          models: [
            {
              id: 'm1',
              name: 'M1',
              reasoning: false,
              contextWindow: 128000,
              maxTokens: 4096,
            },
          ],
        },
      ),
      /simulated auth\.json write failure/,
    );

    assert.equal(
      settingsStore.getCustomProviders()['rollback-provider'],
      undefined,
    );
    const modelsDoc = JSON.parse(await readFile(modelsPath, 'utf8')) as {
      providers: Record<string, unknown>;
    };
    assert.equal(modelsDoc.providers['rollback-provider'], undefined);
    const files = await readdir(join(rt.dataDir, 'agent'));
    assert.equal(files.filter((f) => f.endsWith('.tmp')).length, 0);
  },
);

void test(
  'CR-051 rolls back updateCustomProviderConfig on refresh failure and repairs corrupted models.json on startup',
  { timeout: 25_000 },
  async (t) => {
    const rt = await createTestRuntime(t);
    const modelsPath = join(rt.dataDir, 'agent', 'models.json');
    const providerService = rt.server.providerService;
    const settingsStore = (
      providerService as unknown as {
        settingsStore: CustomProviderDeps['settingsStore'];
      }
    ).settingsStore;

    const added = await rt.api('/api/providers', {
      method: 'POST',
      body: JSON.stringify({
        id: 'tx-provider',
        name: 'Original Name',
        api: 'openai-completions',
        baseUrl: 'https://original.example.invalid/v1',
        models: [
          {
            id: 'm1',
            name: 'M1',
            reasoning: false,
            contextWindow: 128000,
            maxTokens: 4096,
          },
        ],
      }),
    });
    assert.equal(added.status, 201);

    // Simulate failure during refresh on update -> must roll back SQLite & models.json
    const realRefresh = providerService.modelRuntime.refresh.bind(
      providerService.modelRuntime,
    );
    let failOnce = true;
    const fakeRuntime = Object.create(
      providerService.modelRuntime,
    ) as typeof providerService.modelRuntime;
    fakeRuntime.refresh = async (opts) => {
      if (failOnce) {
        failOnce = false;
        throw new Error('simulated runtime refresh failure');
      }
      return realRefresh(opts);
    };

    await assert.rejects(
      updateCustomProviderConfig(
        {
          modelsPath,
          modelRuntime: fakeRuntime,
          settingsStore,
          checkResults: new Map(),
          getProviderSummaryOrThrow: (id) => {
            const found = providerService
              .listProviders()
              .find((p) => p.id === id);
            if (!found) throw new Error(`provider ${id} not found`);
            return found;
          },
          listModels: () => providerService.listModels(),
          setApiKey: (id, key) => providerService.setApiKey(id, key),
        },
        'tx-provider',
        { name: 'Broken Update', baseUrl: 'https://broken.example.invalid/v1' },
      ),
      /simulated runtime refresh failure/,
    );

    assert.equal(
      settingsStore.getCustomProviders()['tx-provider']?.name,
      'Original Name',
    );
    const afterRollback = JSON.parse(await readFile(modelsPath, 'utf8')) as {
      providers: Record<string, { baseUrl: string }>;
    };
    assert.equal(
      afterRollback.providers['tx-provider']?.baseUrl,
      'https://original.example.invalid/v1',
    );

    // Corrupted models.json is repaired atomically from SQLite snapshot
    await writeFile(modelsPath, '{broken json', 'utf8');
    await ensureModelsJson(modelsPath, settingsStore.getCustomProviders());
    const repaired = JSON.parse(await readFile(modelsPath, 'utf8')) as {
      providers: Record<string, { baseUrl: string }>;
    };
    assert.equal(
      repaired.providers['tx-provider']?.baseUrl,
      'https://original.example.invalid/v1',
    );
  },
);
