import assert from 'node:assert/strict';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import type { ResourceCatalogDto } from '../src/resources/resource-catalog.js';
import { createTestRuntime } from './helpers.js';

void test(
  'individual resource import is idempotent, reports actual loading and removes references only',
  { timeout: 30000 },
  async (t) => {
    const rt = await createTestRuntime(t);
    const source = join(rt.root, 'imported-skill');
    await mkdir(source);
    const skill = join(source, 'SKILL.md');
    const markdown =
      '---\nname: imported-skill\ndescription: Isolated import fixture\n---\nSkill content.';
    await writeFile(skill, markdown);
    const post = (route: string, body: object) =>
      rt.api(route, { method: 'POST', body: JSON.stringify(body) });
    const catalog = async (workspaceId?: string) =>
      (
        await rt.api<{ resources: ResourceCatalogDto }>(
          '/api/resources' + (workspaceId ? '?workspaceId=' + workspaceId : ''),
        )
      ).body.resources;
    const skillInput = { kind: 'skill', path: skill, scope: 'user' };
    assert.equal(
      (await post('/api/resources/import-file', skillInput)).status,
      200,
    );
    assert.equal(
      (await post('/api/resources/import-file', skillInput)).status,
      200,
    );
    const skills = (await catalog()).skills.filter(
      (item) => item.path === skill,
    );
    assert.equal(skills.length, 1);
    assert.equal(skills[0]?.loaded, true);
    assert.equal(skills[0]?.removable, true);
    const assistant = await rt.api<{ assistant: { id: string } }>(
      '/api/assistants',
      {
        method: 'POST',
        body: JSON.stringify({
          name: 'Import fixture',
          skillIds: [skills[0]!.id],
        }),
      },
    );
    assert.equal(assistant.status, 201);
    assert.deepEqual(
      (await catalog()).skills.find((item) => item.path === skill)
        ?.referencingAssistants,
      ['Import fixture'],
    );
    assert.equal(
      (
        await post('/api/resources/toggle', {
          ...skillInput,
          source: 'local',
          enabled: false,
        })
      ).status,
      200,
    );
    const disabled = (await catalog()).skills.find(
      (item) => item.path === skill,
    );
    assert.equal(disabled?.enabled, false);
    assert.equal(disabled?.loaded, false);
    assert.equal(disabled?.removable, true);
    assert.equal(
      (await post('/api/resources/remove-file', skillInput)).status,
      200,
    );
    assert.equal(await readFile(skill, 'utf8'), markdown);
    assert.equal(
      (await catalog()).skills.some((item) => item.path === skill),
      false,
    );
    const current = await rt.api<{
      assistants: Array<{ id: string; skillIds: string[] }>;
    }>('/api/assistants');
    assert.deepEqual(
      current.body.assistants.find(
        (item) => item.id === assistant.body.assistant.id,
      )?.skillIds,
      [],
    );
  },
);

void test(
  'extension load status distinguishes configured and failed, scope checks preserve trust',
  { timeout: 30000 },
  async (t) => {
    const rt = await createTestRuntime(t);
    const source = join(rt.root, 'imported-skill');
    await mkdir(source);
    const skill = join(source, 'SKILL.md');
    await writeFile(
      skill,
      '---\nname: imported-skill\ndescription: Isolated import fixture\n---\nSkill content.',
    );
    const extension = join(rt.root, 'fixture-extension.js');
    await writeFile(extension, 'export default function () {}');
    const broken = join(rt.root, 'broken-extension.js');
    await writeFile(
      broken,
      'export default function () { throw new Error("fixture load failure"); }',
    );
    const post = (route: string, body: object) =>
      rt.api(route, { method: 'POST', body: JSON.stringify(body) });
    const catalog = async (workspaceId?: string) =>
      (
        await rt.api<{ resources: ResourceCatalogDto }>(
          '/api/resources' + (workspaceId ? '?workspaceId=' + workspaceId : ''),
        )
      ).body.resources;
    const extensionInput = {
      kind: 'extension',
      path: extension,
      scope: 'user',
    };
    assert.equal(
      (await post('/api/resources/import-file', extensionInput)).status,
      200,
    );
    assert.equal(
      (
        await post('/api/resources/import-file', {
          ...extensionInput,
          path: broken,
        })
      ).status,
      200,
    );
    const extensions = await catalog();
    assert.equal(
      extensions.extensions.find((item) => item.path === extension)?.loaded,
      true,
    );
    const failed = extensions.extensions.find((item) => item.path === broken);
    assert.equal(failed?.enabled, true);
    assert.equal(failed?.loaded, false);
    assert.ok(extensions.diagnostics.some((item) => item.path === broken));
    assert.equal(
      (await post('/api/resources/remove-file', extensionInput)).status,
      200,
    );
    assert.equal(
      await readFile(extension, 'utf8'),
      'export default function () {}',
    );
    const skillInput = { kind: 'skill', path: skill, scope: 'user' };
    const workspace = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      {
        method: 'POST',
        body: JSON.stringify({ path: rt.workspaceDir }),
      },
    );
    const workspaceId = workspace.body.workspace.id;
    const scopedInput = { ...skillInput, scope: 'workspace', workspaceId };
    assert.equal(
      (await post('/api/resources/import-file', scopedInput)).status,
      409,
    );
    assert.equal(
      (
        await rt.api('/api/workspaces/' + workspaceId + '/trust', {
          method: 'PUT',
          body: JSON.stringify({ decision: 'trust' }),
        })
      ).status,
      200,
    );
    assert.equal(
      (await post('/api/resources/import-file', scopedInput)).status,
      200,
    );
    assert.equal(
      (await catalog()).skills.some((item) => item.path === skill),
      false,
    );
    assert.equal(
      (await catalog(workspaceId)).skills.find((item) => item.path === skill)
        ?.scope,
      'workspace',
    );
  },
);
