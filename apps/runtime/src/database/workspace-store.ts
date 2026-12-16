import type { DatabaseSync } from 'node:sqlite';

export type WorkspaceSourceType = 'local' | 'git_clone' | 'git_worktree';

export interface WorkspaceRecord {
  readonly id: string;
  readonly name: string;
  readonly path: string;
  readonly sourceType: WorkspaceSourceType;
  readonly gitUrl?: string | null;
  readonly gitBranch?: string | null;
  readonly gitParentPath?: string | null;
  readonly createdAt: string;
  readonly updatedAt: string;
}

interface WorkspaceRow {
  id: string;
  name: string;
  path: string;
  source_type?: string | null;
  git_url?: string | null;
  git_branch?: string | null;
  git_parent_path?: string | null;
  created_at: string;
  updated_at: string;
}

function normalizeSourceType(raw?: string | null): WorkspaceSourceType {
  if (raw === 'git_clone' || raw === 'git_worktree') return raw;
  return 'local';
}

function mapWorkspaceRow(row: WorkspaceRow): WorkspaceRecord {
  return {
    id: row.id,
    name: row.name,
    path: row.path,
    sourceType: normalizeSourceType(row.source_type),
    gitUrl: row.git_url ?? null,
    gitBranch: row.git_branch ?? null,
    gitParentPath: row.git_parent_path ?? null,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

const SELECT_COLS =
  'id, name, path, source_type, git_url, git_branch, git_parent_path, created_at, updated_at';

export class WorkspaceStore {
  constructor(private readonly db: DatabaseSync) {}

  list(): WorkspaceRecord[] {
    const stmt = this.db.prepare(
      `SELECT ${SELECT_COLS} FROM workspaces ORDER BY created_at ASC`,
    );
    const rows = stmt.all() as unknown as WorkspaceRow[];
    return rows.map(mapWorkspaceRow);
  }

  getById(id: string): WorkspaceRecord | undefined {
    const stmt = this.db.prepare(
      `SELECT ${SELECT_COLS} FROM workspaces WHERE id = ?`,
    );
    const row = stmt.get(id) as unknown as WorkspaceRow | undefined;
    return row ? mapWorkspaceRow(row) : undefined;
  }

  getByPath(path: string): WorkspaceRecord | undefined {
    const stmt = this.db.prepare(
      `SELECT ${SELECT_COLS} FROM workspaces WHERE path = ?`,
    );
    const row = stmt.get(path) as unknown as WorkspaceRow | undefined;
    return row ? mapWorkspaceRow(row) : undefined;
  }

  create(
    record: Omit<WorkspaceRecord, 'sourceType'> & {
      sourceType?: WorkspaceSourceType;
    },
  ): WorkspaceRecord {
    const sourceType = record.sourceType ?? 'local';
    const stmt = this.db.prepare(
      `INSERT INTO workspaces (
        id, name, path, source_type, git_url, git_branch, git_parent_path,
        created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    );
    stmt.run(
      record.id,
      record.name,
      record.path,
      sourceType,
      record.gitUrl ?? null,
      record.gitBranch ?? null,
      record.gitParentPath ?? null,
      record.createdAt,
      record.updatedAt,
    );
    return { ...record, sourceType };
  }

  delete(id: string): boolean {
    const stmt = this.db.prepare(
      'DELETE FROM workspaces WHERE id = ? AND NOT EXISTS (SELECT 1 FROM sessions WHERE workspace_id = workspaces.id)',
    );
    const result = stmt.run(id);
    return Number(result.changes) > 0;
  }
}
