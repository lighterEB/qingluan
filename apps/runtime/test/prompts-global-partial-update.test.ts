import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';

import { createTestRuntime } from './helpers.js';

const timeout = { timeout: 25_000 };

void test(
  'global prompts partial update keeps omitted files and explicit empty clears only that file',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    const initial = await rt.api<{
      global: {
        appendSystem: string;
        appendSystemPath: string;
        personalRules: string;
        personalRulesPath: string;
        systemOverride: string;
        systemOverridePath: string;
      };
    }>('/api/prompts/global', {
      method: 'PUT',
      body: JSON.stringify({
        appendSystem: 'APPEND-RULE',
        personalRules: 'PERSONAL-RULE',
        systemOverride: 'SYSTEM-RULE',
      }),
    });
    assert.equal(initial.status, 200);
    const paths = initial.body.global;

    const partial = await rt.api<{
      global: { appendSystem: string; personalRules: string };
    }>('/api/prompts/global', {
      method: 'PUT',
      body: JSON.stringify({ appendSystem: 'APPEND-UPDATED' }),
    });
    assert.equal(partial.status, 200);
    assert.equal(partial.body.global.appendSystem, 'APPEND-UPDATED');
    assert.equal(partial.body.global.personalRules, 'PERSONAL-RULE');
    assert.equal(
      await readFile(paths.personalRulesPath, 'utf8'),
      'PERSONAL-RULE',
    );
    assert.equal(
      await readFile(paths.systemOverridePath, 'utf8'),
      'SYSTEM-RULE',
    );

    const cleared = await rt.api<{ global: { personalRules: string } }>(
      '/api/prompts/global',
      {
        method: 'PUT',
        body: JSON.stringify({ personalRules: '' }),
      },
    );
    assert.equal(cleared.status, 200);
    assert.equal(cleared.body.global.personalRules, '');
    await assert.rejects(readFile(paths.personalRulesPath, 'utf8'), {
      code: 'ENOENT',
    });
    assert.equal(
      await readFile(paths.appendSystemPath, 'utf8'),
      'APPEND-UPDATED',
    );
    assert.equal(
      await readFile(paths.systemOverridePath, 'utf8'),
      'SYSTEM-RULE',
    );
  },
);
