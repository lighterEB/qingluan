import assert from 'node:assert/strict';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { test } from 'node:test';

import { AssistantStore } from '../src/database/assistant-store.js';
import { BUILTIN_ROLE_SEEDS } from '../src/database/builtin-roles.js';
import { openRuntimeDatabase } from '../src/database/db.js';
import { MIGRATIONS } from '../src/database/migrations.js';
import { PipelineStore } from '../src/database/pipeline-store.js';

void test('legacy same-name custom assistants keep user data while builtin roles and pipelines initialize', async (t) => {
  const root = await mkdtemp(join(tmpdir(), 'qingluan-legacy-assistants-'));
  t.after(() => rm(root, { recursive: true, force: true }));
  const path = join(root, 'legacy.sqlite');
  const legacy = new DatabaseSync(path);
  legacy.exec(
    'CREATE TABLE schema_migrations (version INTEGER PRIMARY KEY, name TEXT, applied_at TEXT)',
  );
  for (const migration of MIGRATIONS.filter((entry) => entry.version <= 7)) {
    legacy.exec(migration.upSql);
    legacy
      .prepare('INSERT INTO schema_migrations VALUES (?, ?, ?)')
      .run(migration.version, migration.name, 'before');
  }
  const insert = legacy.prepare(`
      INSERT INTO assistants (
        id, name, description, icon, system_prompt, model_provider, model_id,
        thinking_level, skill_ids_json, is_builtin, created_at, updated_at
      ) VALUES (?, ?, ?, 'bot', ?, NULL, NULL, NULL, '[]', ?, 'old', 'old')
    `);
  insert.run('builtin-default', '默认助手', '', '', 1);
  insert.run(
    'legacy-custom-reviewer',
    '代码评审',
    '用户自建评审助手',
    'KEEP_USER_REVIEW_PROMPT',
    0,
  );
  insert.run(
    'legacy-custom-architect',
    '架构设计',
    '用户自建架构助手',
    'KEEP_USER_ARCHITECT_PROMPT',
    0,
  );
  legacy.close();

  const migrated = openRuntimeDatabase(path);
  const assistants = new AssistantStore(migrated);
  const pipelines = new PipelineStore(migrated);

  const records = assistants.list();
  for (const seed of BUILTIN_ROLE_SEEDS) {
    const builtin = records.find((item) => item.id === seed.id);
    assert.ok(builtin, `missing builtin role ${seed.id}`);
    assert.equal(builtin.isBuiltin, true);
  }
  const names = records.map((item) => item.name);
  assert.equal(new Set(names).size, names.length);

  const preservedReviewer = assistants.getById('legacy-custom-reviewer');
  assert.equal(preservedReviewer?.name, '代码评审');
  assert.equal(preservedReviewer?.description, '用户自建评审助手');
  assert.equal(preservedReviewer?.systemPrompt, 'KEEP_USER_REVIEW_PROMPT');
  const preservedArchitect = assistants.getById('legacy-custom-architect');
  assert.equal(preservedArchitect?.name, '架构设计');
  assert.equal(preservedArchitect?.systemPrompt, 'KEEP_USER_ARCHITECT_PROMPT');

  const builtinPipelines = pipelines.list();
  assert.equal(builtinPipelines.length, 2);
  for (const pipeline of builtinPipelines) {
    for (const step of pipeline.steps) {
      const role = assistants.getById(step.roleId);
      assert.ok(
        role,
        `pipeline ${pipeline.id} references missing role ${step.roleId}`,
      );
      assert.equal(role.canBeDelegated, true);
    }
  }

  const countBefore = records.length;
  const namesBefore = records.map((item) => [item.id, item.name]);
  migrated.close();

  const reopened = openRuntimeDatabase(path);
  const reopenedAssistants = new AssistantStore(reopened);
  const reopenedPipelines = new PipelineStore(reopened);
  const reopenedRecords = reopenedAssistants.list();
  assert.equal(reopenedRecords.length, countBefore);
  assert.deepEqual(
    reopenedRecords.map((item) => [item.id, item.name]),
    namesBefore,
  );
  assert.equal(reopenedPipelines.list().length, 2);
  reopened.close();
});
