import assert from 'node:assert/strict';
import { access, mkdir, readFile, writeFile } from 'node:fs/promises';
import { dirname, join } from 'node:path';
import { test } from 'node:test';

import { createTestRuntime } from './helpers.js';

const timeout = { timeout: 25_000 };

void test(
  'creating a skill rejects an existing same-name skill without overwriting it',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    const original = await rt.api<{ name: string; path: string }>(
      '/api/skills/custom',
      {
        method: 'POST',
        body: JSON.stringify({
          name: 'release-check',
          description: '原始说明',
          content: '# 原始正文\n不得覆盖',
        }),
      },
    );
    assert.equal(original.status, 201);
    const before = await readFile(original.body.path);

    const duplicate = await rt.api<{ error: string; message: string }>(
      '/api/skills/custom',
      {
        method: 'POST',
        body: JSON.stringify({
          name: 'release-check',
          description: '覆盖说明',
          content: '# 覆盖正文',
        }),
      },
    );
    assert.equal(duplicate.status, 409);
    assert.equal(duplicate.body.error, 'skill_exists');
    assert.deepEqual(await readFile(original.body.path), before);
  },
);

void test(
  'concurrent creation of the same skill lets exactly one request succeed',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    const request = (description: string, content: string) =>
      rt.api<{ error?: string }>('/api/skills/custom', {
        method: 'POST',
        body: JSON.stringify({
          name: 'race-check',
          description,
          content,
        }),
      });

    const results = await Promise.all([
      request('并发说明 A', '# 并发正文 A'),
      request('并发说明 B', '# 并发正文 B'),
    ]);
    assert.deepEqual(results.map((item) => item.status).sort(), [201, 409]);
    const rejected = results.find((item) => item.status === 409);
    assert.equal(rejected?.body.error, 'skill_exists');

    const filePath = join(
      rt.dataDir,
      'agent',
      'skills',
      'race-check',
      'SKILL.md',
    );
    const content = await readFile(filePath, 'utf8');
    const winner = results.findIndex((item) => item.status === 201);
    assert.match(content, winner === 0 ? /并发正文 A/ : /并发正文 B/);
  },
);

void test(
  'updating a missing skill returns not found and does not create it',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    const updated = await rt.api<{ error: string }>(
      '/api/skills/custom/missing-skill',
      {
        method: 'PUT',
        body: JSON.stringify({
          description: '不存在',
          content: '# 不应写入',
        }),
      },
    );
    assert.equal(updated.status, 404);
    assert.equal(updated.body.error, 'skill_not_found');
    const skillFile = join(
      rt.dataDir,
      'agent',
      'skills',
      'missing-skill',
      'SKILL.md',
    );
    await assert.rejects(access(skillFile), { code: 'ENOENT' });
  },
);

void test(
  'deleting a custom skill removes only SKILL.md and preserves auxiliary files',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    const created = await rt.api<{ path: string }>('/api/skills/custom', {
      method: 'POST',
      body: JSON.stringify({
        name: 'release-check',
        description: '发布前检查清单',
        content: '# 发布检查',
      }),
    });
    assert.equal(created.status, 201);
    const skillDir = dirname(created.body.path);
    const scriptPath = join(skillDir, 'scripts', 'check.sh');
    const referencePath = join(skillDir, 'references', 'guide.md');
    await mkdir(dirname(scriptPath), { recursive: true });
    await mkdir(dirname(referencePath), { recursive: true });
    await writeFile(scriptPath, '#!/bin/sh\necho check\n', 'utf8');
    await writeFile(referencePath, '# 参考资料\n', 'utf8');

    const removed = await rt.api('/api/skills/custom/release-check', {
      method: 'DELETE',
    });
    assert.equal(removed.status, 204);
    await assert.rejects(access(created.body.path), { code: 'ENOENT' });
    assert.equal(await readFile(scriptPath, 'utf8'), '#!/bin/sh\necho check\n');
    assert.equal(await readFile(referencePath, 'utf8'), '# 参考资料\n');
    await access(skillDir);
  },
);

void test(
  'deleting a custom skill removes its directory once it is empty',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    const created = await rt.api<{ path: string }>('/api/skills/custom', {
      method: 'POST',
      body: JSON.stringify({
        name: 'solo-skill',
        description: '独立技能',
        content: '# 独立技能',
      }),
    });
    assert.equal(created.status, 201);
    const skillDir = dirname(created.body.path);

    const removed = await rt.api('/api/skills/custom/solo-skill', {
      method: 'DELETE',
    });
    assert.equal(removed.status, 204);
    await assert.rejects(access(skillDir), { code: 'ENOENT' });
  },
);
