import { randomUUID } from 'node:crypto';
import type { DatabaseSync } from 'node:sqlite';

export type AutoApprovalRuleKind = 'command_prefix' | 'tool_name';

export interface AutoApprovalRuleRecord {
  readonly id: string;
  readonly pattern: string;
  readonly kind: AutoApprovalRuleKind;
  readonly enabled: boolean;
  readonly builtin: boolean;
  readonly createdAt: string;
  readonly updatedAt: string;
}

interface RuleRow {
  readonly id: string;
  readonly pattern: string;
  readonly kind: string;
  readonly enabled: number;
  readonly builtin: number;
  readonly created_at: string;
  readonly updated_at: string;
}

const BUILTIN_COMMAND_PREFIX_RULES: readonly string[] = [
  'git status',
  'git diff',
  'git log',
  'git branch',
  'npm test',
  'npm run lint',
  'npm run typecheck',
  'npm run build',
  'flutter analyze',
  'flutter test',
  'dart format',
  'pytest',
  'cargo test',
  'go test',
];

function mapRow(row: RuleRow): AutoApprovalRuleRecord {
  return {
    id: row.id,
    pattern: row.pattern,
    kind: row.kind === 'tool_name' ? 'tool_name' : 'command_prefix',
    enabled: row.enabled === 1,
    builtin: row.builtin === 1,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

export class AutoApprovalRuleStore {
  constructor(private readonly db: DatabaseSync) {
    this.ensureDefaults();
  }

  private ensureDefaults(): void {
    const countRow = this.db
      .prepare('SELECT COUNT(*) AS cnt FROM auto_approval_rules')
      .get() as { cnt: number };
    if (countRow.cnt > 0) return;

    const now = new Date().toISOString();
    const stmt = this.db.prepare(
      `INSERT OR IGNORE INTO auto_approval_rules
        (id, pattern, kind, enabled, builtin, created_at, updated_at)
       VALUES (?, ?, 'command_prefix', 1, 1, ?, ?)`,
    );
    for (const pattern of BUILTIN_COMMAND_PREFIX_RULES) {
      stmt.run(
        `builtin-${pattern.replace(/[^a-z0-9]+/gi, '-')}`,
        pattern,
        now,
        now,
      );
    }
  }

  listAll(): AutoApprovalRuleRecord[] {
    const rows = this.db
      .prepare(
        `SELECT id, pattern, kind, enabled, builtin, created_at, updated_at
         FROM auto_approval_rules
         ORDER BY builtin DESC, created_at ASC`,
      )
      .all() as unknown as RuleRow[];
    return rows.map(mapRow);
  }

  listEnabled(): AutoApprovalRuleRecord[] {
    const rows = this.db
      .prepare(
        `SELECT id, pattern, kind, enabled, builtin, created_at, updated_at
         FROM auto_approval_rules
         WHERE enabled = 1
         ORDER BY builtin DESC, created_at ASC`,
      )
      .all() as unknown as RuleRow[];
    return rows.map(mapRow);
  }

  getById(id: string): AutoApprovalRuleRecord | null {
    const row = this.db
      .prepare(
        `SELECT id, pattern, kind, enabled, builtin, created_at, updated_at
         FROM auto_approval_rules
         WHERE id = ?`,
      )
      .get(id) as RuleRow | undefined;
    return row ? mapRow(row) : null;
  }

  findByPattern(pattern: string): AutoApprovalRuleRecord | null {
    const row = this.db
      .prepare(
        `SELECT id, pattern, kind, enabled, builtin, created_at, updated_at
         FROM auto_approval_rules
         WHERE pattern = ?`,
      )
      .get(pattern) as RuleRow | undefined;
    return row ? mapRow(row) : null;
  }

  upsertEnabled(
    pattern: string,
    kind: AutoApprovalRuleKind,
  ): AutoApprovalRuleRecord {
    const normalized = pattern.trim().replace(/\s+/g, ' ');
    const existing = this.findByPattern(normalized);
    const now = new Date().toISOString();
    if (existing) {
      if (!existing.enabled) {
        this.db
          .prepare(
            'UPDATE auto_approval_rules SET enabled = 1, updated_at = ? WHERE id = ?',
          )
          .run(now, existing.id);
      }
      return this.getById(existing.id)!;
    }
    const id = randomUUID();
    this.db
      .prepare(
        `INSERT INTO auto_approval_rules
          (id, pattern, kind, enabled, builtin, created_at, updated_at)
         VALUES (?, ?, ?, 1, 0, ?, ?)`,
      )
      .run(id, normalized, kind, now, now);
    return this.getById(id)!;
  }

  update(
    id: string,
    patch: { enabled?: boolean; pattern?: string },
  ): AutoApprovalRuleRecord | null {
    const current = this.getById(id);
    if (!current) return null;
    const now = new Date().toISOString();
    const nextEnabled = patch.enabled ?? current.enabled;
    const nextPattern =
      patch.pattern !== undefined
        ? patch.pattern.trim().replace(/\s+/g, ' ')
        : current.pattern;
    this.db
      .prepare(
        `UPDATE auto_approval_rules
         SET pattern = ?, enabled = ?, updated_at = ?
         WHERE id = ?`,
      )
      .run(nextPattern, nextEnabled ? 1 : 0, now, id);
    return this.getById(id);
  }

  delete(id: string): boolean {
    const res = this.db
      .prepare('DELETE FROM auto_approval_rules WHERE id = ?')
      .run(id);
    return Number(res.changes) > 0;
  }
}
