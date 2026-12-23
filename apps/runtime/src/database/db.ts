import { DatabaseSync } from 'node:sqlite';

import { MIGRATIONS } from './migrations.js';
import { SETTINGS_KEYS, SettingsStore } from './settings-store.js';

export function openRuntimeDatabase(dbPath: string): DatabaseSync {
  const db = new DatabaseSync(dbPath);
  db.exec('PRAGMA journal_mode = WAL;');
  db.exec('PRAGMA foreign_keys = ON;');
  db.exec('PRAGMA busy_timeout = 5000;');

  db.exec(`
    CREATE TABLE IF NOT EXISTS schema_migrations (
      version INTEGER PRIMARY KEY,
      name TEXT NOT NULL,
      applied_at TEXT NOT NULL
    );
  `);

  const selectApplied = db.prepare(
    'SELECT version FROM schema_migrations WHERE version = ?',
  );
  const insertApplied = db.prepare(
    'INSERT INTO schema_migrations (version, name, applied_at) VALUES (?, ?, ?)',
  );

  for (const migration of MIGRATIONS) {
    const existing = selectApplied.get(migration.version);
    if (existing) continue;

    db.exec('BEGIN IMMEDIATE;');
    try {
      db.exec(migration.upSql);
      // 仅新建库从空列表开始；旧库在 Pi 目录就绪后迁入原有选择。
      if (migration.version === 1) {
        new SettingsStore(db).setJson(SETTINGS_KEYS.managedBuiltinModels, []);
      }
      insertApplied.run(
        migration.version,
        migration.name,
        new Date().toISOString(),
      );
      db.exec('COMMIT;');
    } catch (error) {
      db.exec('ROLLBACK;');
      throw error;
    }
  }

  return db;
}
