import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import { ModelRuntime } from '@earendil-works/pi-coding-agent';

import { openLocalModel } from './local-model.js';

test(
  'SP-06: catalog, local provider authentication and credential lifecycle',
  { timeout: 20_000 },
  async (t) => {
    const local = await openLocalModel(t);
    const host = await local.openRuntime();
    const runtime = host.services.modelRuntime;
    const provider = 'qingluan-spike';
    const model = runtime.getModel(provider, 'spike-text');
    assert.ok(model);
    assert.ok(runtime.getModels().some((m) => m.provider !== provider));
    assert.ok(
      (await runtime.getAvailable(provider)).some((m) => m.id === model.id),
    );
    assert.deepEqual(runtime.getProviderAuthStatus(provider), {
      configured: true,
      source: 'models_json_key',
    });
    assert.ok(await runtime.checkAuth(provider));
    assert.equal(
      local.requests.length,
      0,
      'Auth status is not a model inference request',
    );

    const runtimeKey = 'fixture-runtime-key';
    await runtime.setRuntimeApiKey(provider, runtimeKey);
    assert.equal(runtime.getProviderAuthStatus(provider).source, 'runtime');
    assert.equal((await runtime.getAuth(model))?.auth.apiKey, runtimeKey);
    await runtime.removeRuntimeApiKey(provider);
    assert.equal(
      runtime.getProviderAuthStatus(provider).source,
      'models_json_key',
    );

    const storedKey = 'fixture-stored-key';
    await runtime.login(provider, 'api_key', {
      async prompt(prompt) {
        assert.equal(prompt.type, 'secret');
        return storedKey;
      },
      notify() {},
    });
    await runtime.settleCredentialWrites();
    assert.equal(runtime.getProviderAuthStatus(provider).source, 'stored');
    const authPath = join(host.services.agentDir, 'auth.json');
    const stored = JSON.parse(await readFile(authPath, 'utf8'));
    assert.equal(stored[provider].key, storedKey);
    const reopened = await ModelRuntime.create({
      authPath,
      modelsPath: join(host.services.agentDir, 'models.json'),
    });
    assert.equal((await reopened.getAuth(provider))?.auth.apiKey, storedKey);
    assert.deepEqual(
      (await reopened.listCredentials()).find((c) => c.providerId === provider),
      { providerId: provider, type: 'api_key' },
    );
    await host.session.prompt('SP-06 compatible model call');
    assert.equal(local.requests.length, 1);
    await runtime.logout(provider);
    await runtime.settleCredentialWrites();
    assert.equal(
      runtime.getProviderAuthStatus(provider).source,
      'models_json_key',
    );
    assert.equal(
      JSON.parse(await readFile(authPath, 'utf8'))[provider],
      undefined,
    );
    t.diagnostic(
      'Built-in and custom catalog; runtime override, API-key login/reopen/logout; auth checks made no model requests; credential metadata contains no key',
    );
  },
);

test(
  'SP-06: model thinking levels follow SDK capability and clamp on switch',
  { timeout: 20_000 },
  async (t) => {
    const local = await openLocalModel(t);
    const host = await local.openRuntime();
    const runtime = host.services.modelRuntime;
    const session = host.session;
    const textModel = session.model;
    assert.ok(textModel);
    assert.deepEqual(session.getAvailableThinkingLevels(), ['off']);
    runtime.registerProvider('spike-reasoning-provider', {
      api: 'openai-completions',
      baseUrl: textModel.baseUrl,
      apiKey: 'fixture-reasoning-key',
      models: [
        {
          id: 'spike-reasoning',
          name: 'Fixture reasoning model',
          reasoning: true,
          thinkingLevelMap: { minimal: null, medium: null, xhigh: 'xhigh' },
          input: ['text'],
          contextWindow: 8192,
          maxTokens: 256,
          cost: { input: 0, output: 0, cacheRead: 0, cacheWrite: 0 },
        },
      ],
    });
    const reasoning = runtime.getModel(
      'spike-reasoning-provider',
      'spike-reasoning',
    );
    assert.ok(reasoning);
    await session.setModel(reasoning);
    assert.deepEqual(session.getAvailableThinkingLevels(), [
      'off',
      'low',
      'high',
      'xhigh',
    ]);
    session.setThinkingLevel('max');
    assert.equal(session.thinkingLevel, 'xhigh');
    await session.prompt('SP-06 reasoning model call');
    assert.equal(JSON.parse(local.requests[0]).model, 'spike-reasoning');
    await session.setModel(textModel);
    assert.equal(session.thinkingLevel, 'off');
    assert.deepEqual(session.getAvailableThinkingLevels(), ['off']);
    t.diagnostic(
      'SDK exposed off/low/high/xhigh for fixture mapping; max clamped to xhigh; switching to text-only model clamps off',
    );
  },
);
