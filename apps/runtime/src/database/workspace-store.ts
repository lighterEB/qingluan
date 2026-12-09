import type { DatabaseSync } from 'node:sqlite';

export interface WorkspaceRecord {
  readonly id: string;
  readonly name: string;
  readonly path: string;
  readonly createdAt: string;
  readonly updatedAt: string;
}

interface WorkspaceRow {
  id: string;
  name: string;
  path: string;
  created_at: string;
  updated_at: string;
}

function mapWorkspaceRow(row: WorkspaceRow): WorkspaceRecord {
  return {
    id: row.id,
    name: row.name,
    path: row.path,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

export class WorkspaceStore {
  constructor(private readonly db: DatabaseSync) {}

  list(): WorkspaceRecord[] {
    const stmt = this.db.prepare(
      'SELECT id, name, path, created_at, updated_at FROM workspaces ORDER BY created_at ASC',
    );
    const rows = stmt.all() as unknown as WorkspaceRow[];
    return rows.map(mapWorkspaceRow);
  }

  getById(id: string): WorkspaceRecord | undefined {
    const stmt = this.db.prepare(
      'SELECT id, name, path, created_at, updated_at FROM workspaces WHERE id = ?',
    );
    const row = stmt.get(id) as unknown as WorkspaceRow | undefined;
    return row ? mapWorkspaceRow(row) : undefined;
  }

  getByPath(path: string): WorkspaceRecord | undefined {
    const stmt = this.db.prepare(
      'SELECT id, name, path, created_at, updated_at FROM workspaces WHERE path = ?',
    );
    const row = stmt.get(path) as unknown as WorkspaceRow | undefined;
    return row ? mapWorkspaceRow(row) : undefined;
  }

  create(record: WorkspaceRecord): WorkspaceRecord {
    const stmt = this.db.prepare(
      'INSERT INTO workspaces (id, name, path, created_at, updated_at) VALUES (?, ?, ?, ?, ?)',
    );
    stmt.run(
      record.id,
      record.name,
      record.path,
      record.createdAt,
      record.updatedAt,
    );
    return record;
  }

  delete(id: string): boolean {
    const stmt = this.db.prepare(
      'DELETE FROM workspaces WHERE id = ? AND NOT EXISTS (SELECT 1 FROM sessions WHERE workspace_id = workspaces.id)',
    );
    const result = stmt.run(id);
    return Number(result.changes) > 0;
  }
}
