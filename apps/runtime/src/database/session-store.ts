import type { DatabaseSync } from 'node:sqlite';

import type { ApprovalPolicy } from './settings-store.js';

export interface SessionRecord {
  readonly id: string;
  readonly title: string;
  readonly workspaceId: string | null;
  readonly cwd: string;
  readonly sessionFile: string;
  readonly archived: boolean;
  readonly modelProvider: string | null;
  readonly modelId: string | null;
  readonly thinkingLevel: string | null;
  readonly modelOverrideProvider: string | null;
  readonly modelOverrideId: string | null;
  readonly thinkingOverride: string | null;
  readonly approvalPolicy: ApprovalPolicy | null;
  readonly assistantId: string | null;
  readonly parentSessionId: string | null;
  readonly createdAt: string;
  readonly updatedAt: string;
}

interface SessionRow {
  id: string;
  title: string;
  workspace_id: string | null;
  cwd: string;
  session_file: string;
  archived: number;
  model_provider: string | null;
  model_id: string | null;
  thinking_level: string | null;
  model_override_provider: string | null;
  model_override_id: string | null;
  thinking_override: string | null;
  approval_policy: ApprovalPolicy | null;
  assistant_id: string | null;
  parent_session_id: string | null;
  created_at: string;
  updated_at: string;
}

function mapSessionRow(row: SessionRow): SessionRecord {
  return {
    id: row.id,
    title: row.title,
    workspaceId: row.workspace_id,
    cwd: row.cwd,
    sessionFile: row.session_file,
    archived: row.archived === 1,
    modelProvider: row.model_provider,
    modelId: row.model_id,
    thinkingLevel: row.thinking_level,
    modelOverrideProvider: row.model_override_provider,
    modelOverrideId: row.model_override_id,
    thinkingOverride: row.thinking_override,
    approvalPolicy: row.approval_policy,
    assistantId: row.assistant_id,
    parentSessionId: row.parent_session_id,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

export class SessionStore {
  constructor(private readonly db: DatabaseSync) {}

  transaction<T>(operation: () => T): T {
    this.db.exec('BEGIN IMMEDIATE;');
    try {
      const result = operation();
      this.db.exec('COMMIT;');
      return result;
    } catch (error) {
      this.db.exec('ROLLBACK;');
      throw error;
    }
  }

  list(options?: { includeArchived?: boolean }): SessionRecord[] {
    const includeArchived = options?.includeArchived ?? true;
    const sql = includeArchived
      ? 'SELECT * FROM sessions ORDER BY updated_at DESC'
      : 'SELECT * FROM sessions WHERE archived = 0 ORDER BY updated_at DESC';
    const rows = this.db.prepare(sql).all() as unknown as SessionRow[];
    return rows.map(mapSessionRow);
  }

  listByWorkspace(workspaceId: string): SessionRecord[] {
    const rows = this.db
      .prepare(
        'SELECT * FROM sessions WHERE workspace_id = ? ORDER BY updated_at DESC',
      )
      .all(workspaceId) as unknown as SessionRow[];
    return rows.map(mapSessionRow);
  }

  getById(id: string): SessionRecord | undefined {
    const row = this.db
      .prepare('SELECT * FROM sessions WHERE id = ?')
      .get(id) as unknown as SessionRow | undefined;
    return row ? mapSessionRow(row) : undefined;
  }

  create(record: SessionRecord): SessionRecord {
    const stmt = this.db.prepare(`
      INSERT INTO sessions (
        id, title, workspace_id, cwd, session_file, archived,
        model_provider, model_id, thinking_level, parent_session_id,
        approval_policy, assistant_id, created_at, updated_at,
        model_override_provider, model_override_id, thinking_override
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    `);
    stmt.run(
      record.id,
      record.title,
      record.workspaceId,
      record.cwd,
      record.sessionFile,
      record.archived ? 1 : 0,
      record.modelProvider,
      record.modelId,
      record.thinkingLevel,
      record.parentSessionId,
      record.approvalPolicy,
      record.assistantId,
      record.createdAt,
      record.updatedAt,
      record.modelOverrideProvider,
      record.modelOverrideId,
      record.thinkingOverride,
    );
    return record;
  }

  updateApprovalPolicy(
    id: string,
    approvalPolicy: ApprovalPolicy | null,
    updatedAt: string,
  ): boolean {
    const result = this.db
      .prepare(
        'UPDATE sessions SET approval_policy = ?, updated_at = ? WHERE id = ?',
      )
      .run(approvalPolicy, updatedAt, id);
    return Number(result.changes) > 0;
  }

  updateAssistant(
    id: string,
    assistantId: string | null,
    updatedAt: string,
  ): boolean {
    const result = this.db
      .prepare(
        'UPDATE sessions SET assistant_id = ?, updated_at = ? WHERE id = ?',
      )
      .run(assistantId, updatedAt, id);
    return Number(result.changes) > 0;
  }

  updateTitle(id: string, title: string, updatedAt: string): boolean {
    const result = this.db
      .prepare('UPDATE sessions SET title = ?, updated_at = ? WHERE id = ?')
      .run(title, updatedAt, id);
    return Number(result.changes) > 0;
  }

  updateArchived(id: string, archived: boolean, updatedAt: string): boolean {
    const result = this.db
      .prepare('UPDATE sessions SET archived = ?, updated_at = ? WHERE id = ?')
      .run(archived ? 1 : 0, updatedAt, id);
    return Number(result.changes) > 0;
  }

  updateModelSelection(
    id: string,
    modelProvider: string | null,
    modelId: string | null,
    thinkingLevel: string | null,
    overrides: Pick<
      SessionRecord,
      'modelOverrideProvider' | 'modelOverrideId' | 'thinkingOverride'
    >,
    updatedAt: string,
  ): boolean {
    const result = this.db
      .prepare(
        `UPDATE sessions SET model_provider = ?, model_id = ?, thinking_level = ?,
          model_override_provider = ?, model_override_id = ?, thinking_override = ?,
          updated_at = ? WHERE id = ?`,
      )
      .run(
        modelProvider,
        modelId,
        thinkingLevel,
        overrides.modelOverrideProvider,
        overrides.modelOverrideId,
        overrides.thinkingOverride,
        updatedAt,
        id,
      );
    return Number(result.changes) > 0;
  }

  touch(id: string, updatedAt: string): boolean {
    const result = this.db
      .prepare('UPDATE sessions SET updated_at = ? WHERE id = ?')
      .run(updatedAt, id);
    return Number(result.changes) > 0;
  }

  delete(id: string): boolean {
    const result = this.db.prepare('DELETE FROM sessions WHERE id = ?').run(id);
    return Number(result.changes) > 0;
  }
}
