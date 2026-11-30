import assert from 'node:assert/strict';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { test } from 'node:test';

import { openRuntimeDatabase } from '../src/database/db.js';
import { MIGRATIONS } from '../src/database/migrations.js';
import { SessionStore } from '../src/database/session-store.js';
import { SettingsStore } from '../src/database/settings-store.js';

void test('startup migrates legacy global and session disabled snapshots to always', async (t) => {
  const root = await mkdtemp(join(tmpdir(), 'qingluan-policy-migration-'));
  t.after(() => rm(root, { recursive: true, force: true }));
  const path = join(root, 'legacy.sqlite');
  const legacy = new DatabaseSync(path);
  legacy.exec(
    'CREATE TABLE schema_migrations (version INTEGER PRIMARY KEY, name TEXT, applied_at TEXT)',
  );
  for (const migration of MIGRATIONS.filter((entry) => entry.version <= 3)) {
    legacy.exec(migration.upSql);
    legacy
      .prepare('INSERT INTO schema_migrations VALUES (?, ?, ?)')
      .run(migration.version, migration.name, 'before');
  }
  new SettingsStore(legacy).setJson('approval_policy', 'disabled');
  const insertSession = legacy.prepare(`
    INSERT INTO sessions (id, title, cwd, session_file, approval_policy, created_at, updated_at)
    VALUES (?, 'preserved title', ?, ?, ?, 'created', 'updated')
  `);
  for (const policy of ['disabled', 'always', 'high_risk', null]) {
    insertSession.run(
      String(policy),
      root,
      join(root, `${policy}.jsonl`),
      policy,
    );
  }
  legacy.close();

  const migrated = openRuntimeDatabase(path);
  assert.equal(
    new SettingsStore(migrated).getSnapshot().approvalPolicy,
    'always',
  );
  const store = new SessionStore(migrated);
  for (const policy of ['disabled', 'always', 'high_risk', null]) {
    const record = store.getById(String(policy));
    assert.equal(
      record?.approvalPolicy,
      policy === 'disabled' ? 'always' : policy,
    );
    assert.equal(record?.title, 'preserved title');
    assert.equal(record?.createdAt, 'created');
    assert.equal(record?.updatedAt, 'updated');
  }
  migrated.close();
  const reopened = openRuntimeDatabase(path);
  assert.equal(
    new SettingsStore(reopened).getJson('approval_policy', null),
    'always',
  );
  assert.equal(
    new SessionStore(reopened).getById('disabled')?.approvalPolicy,
    'always',
  );
  assert.equal(
    reopened
      .prepare(
        'SELECT count(*) AS count FROM schema_migrations WHERE version = 4',
      )
      .get()?.count,
    1,
  );
  reopened.close();
});
