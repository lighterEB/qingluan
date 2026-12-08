import { randomUUID } from 'node:crypto';
import type { DatabaseSync } from 'node:sqlite';

import type { ThinkingLevelSetting } from './settings-store.js';
import { ServiceError } from '../settings/provider-service.js';

export interface AssistantRecord {
  readonly id: string;
  readonly name: string;
  readonly description: string;
  readonly icon: string;
  readonly systemPrompt: string;
  readonly modelProvider: string | null;
  readonly modelId: string | null;
  readonly thinkingLevel: ThinkingLevelSetting | null;
  readonly skillIds: readonly string[] | null;
  readonly isBuiltin: boolean;
  readonly createdAt: string;
  readonly updatedAt: string;
}

export interface AssistantInput {
  readonly name: string;
  readonly description?: string;
  readonly icon?: string;
  readonly systemPrompt?: string;
  readonly modelProvider?: string | null;
  readonly modelId?: string | null;
  readonly thinkingLevel?: ThinkingLevelSetting | null;
  readonly skillIds?: readonly string[] | null;
}

export const DEFAULT_ASSISTANT_ID = 'builtin-default';
const DEFAULT_ASSISTANT_NAME = '默认助手';
const MAX_ASSISTANT_NAME_LENGTH = 40;

interface AssistantRow {
  id: string;
  name: string;
  description: string;
  icon: string;
  system_prompt: string;
  model_provider: string | null;
  model_id: string | null;
  thinking_level: ThinkingLevelSetting | null;
  skill_ids_json: string;
  is_builtin: number;
  created_at: string;
  updated_at: string;
}

function mapRow(row: AssistantRow): AssistantRecord {
  let skillIds: string[] | null = null;
  try {
    const parsed: unknown = JSON.parse(row.skill_ids_json);
    if (Array.isArray(parsed)) {
      skillIds = parsed.filter(
        (item): item is string => typeof item === 'string',
      );
    }
  } catch {
    skillIds = null;
  }
  return {
    id: row.id,
    name: row.name,
    description: row.description,
    icon: row.icon,
    systemPrompt: row.system_prompt,
    modelProvider: row.model_provider,
    modelId: row.model_id,
    thinkingLevel: row.thinking_level,
    skillIds,
    isBuiltin: row.is_builtin === 1,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

function validateAssistantName(rawName: string): string {
  const name = rawName.trim();
  if (!name) {
    throw new ServiceError(400, 'invalid_assistant_name', '助手名称不能为空');
  }
  if (name.length > MAX_ASSISTANT_NAME_LENGTH) {
    throw new ServiceError(
      400,
      'invalid_assistant_name',
      `助手名称不能超过 ${MAX_ASSISTANT_NAME_LENGTH} 个字符`,
    );
  }
  return name;
}

function normalizeInput(input: AssistantInput): AssistantInput {
  const name = validateAssistantName(input.name);
  return {
    ...input,
    name,
    description: (input.description ?? '').trim(),
    icon: input.icon?.trim() || 'bot',
    systemPrompt: input.systemPrompt ?? '',
    skillIds: input.skillIds == null ? null : [...new Set(input.skillIds)],
  };
}

export class AssistantStore {
  constructor(private readonly db: DatabaseSync) {
    this.ensureDefault();
  }

  list(): AssistantRecord[] {
    const rows = this.db
      .prepare('SELECT * FROM assistants ORDER BY is_builtin DESC, name ASC')
      .all() as unknown as AssistantRow[];
    return rows.map(mapRow);
  }

  getById(id: string): AssistantRecord | undefined {
    const row = this.db
      .prepare('SELECT * FROM assistants WHERE id = ?')
      .get(id) as unknown as AssistantRow | undefined;
    return row ? mapRow(row) : undefined;
  }

  getOrThrow(id: string): AssistantRecord {
    const record = this.getById(id);
    if (!record)
      throw new ServiceError(404, 'assistant_not_found', '未找到指定助手');
    return record;
  }

  create(input: AssistantInput): AssistantRecord {
    const normalized = normalizeInput(input);
    this.assertNameAvailable(normalized.name);
    const id = randomUUID();
    const now = new Date().toISOString();
    this.db
      .prepare(
        `INSERT INTO assistants (
          id, name, description, icon, system_prompt, model_provider, model_id,
          thinking_level, skill_ids_json, is_builtin, created_at, updated_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?)`,
      )
      .run(
        id,
        normalized.name,
        normalized.description ?? '',
        normalized.icon ?? 'bot',
        normalized.systemPrompt ?? '',
        normalized.modelProvider ?? null,
        normalized.modelId ?? null,
        normalized.thinkingLevel ?? null,
        JSON.stringify(normalized.skillIds ?? null),
        now,
        now,
      );
    return this.getOrThrow(id);
  }

  update(id: string, input: Partial<AssistantInput>): AssistantRecord {
    const current = this.getOrThrow(id);
    if (current.isBuiltin && input.name !== undefined) {
      throw new ServiceError(
        400,
        'builtin_assistant_immutable',
        '内置助手不能重命名',
      );
    }
    const name =
      input.name === undefined
        ? current.name
        : validateAssistantName(input.name);
    if (name !== current.name) this.assertNameAvailable(name, id);
    const now = new Date().toISOString();
    this.db
      .prepare(
        `UPDATE assistants SET
          name = ?, description = ?, icon = ?, system_prompt = ?,
          model_provider = ?, model_id = ?, thinking_level = ?, skill_ids_json = ?,
          updated_at = ? WHERE id = ?`,
      )
      .run(
        name,
        input.description ?? current.description,
        input.icon ?? current.icon,
        input.systemPrompt ?? current.systemPrompt,
        input.modelProvider !== undefined
          ? input.modelProvider
          : current.modelProvider,
        input.modelId !== undefined ? input.modelId : current.modelId,
        input.thinkingLevel !== undefined
          ? input.thinkingLevel
          : current.thinkingLevel,
        JSON.stringify(
          input.skillIds === undefined
            ? current.skillIds
            : input.skillIds === null
              ? null
              : [...new Set(input.skillIds)],
        ),
        now,
        id,
      );
    return this.getOrThrow(id);
  }

  duplicate(id: string): AssistantRecord {
    const source = this.getOrThrow(id);
    const formatName = (suffix?: number): string => {
      const tag = suffix === undefined ? ' 副本' : ` 副本 ${suffix}`;
      const head = source.name
        .slice(0, Math.max(1, MAX_ASSISTANT_NAME_LENGTH - tag.length))
        .trimEnd();
      return `${head}${tag}`;
    };
    let name = formatName();
    let suffix = 2;
    while (
      this.db.prepare('SELECT 1 FROM assistants WHERE name = ?').get(name)
    ) {
      name = formatName(suffix++);
    }
    return this.create({
      name,
      description: source.description,
      icon: source.icon,
      systemPrompt: source.systemPrompt,
      modelProvider: source.modelProvider,
      modelId: source.modelId,
      thinkingLevel: source.thinkingLevel,
      skillIds: source.skillIds,
    });
  }

  delete(id: string): void {
    const record = this.getOrThrow(id);
    if (record.isBuiltin) {
      throw new ServiceError(
        400,
        'builtin_assistant_immutable',
        '内置助手不能删除',
      );
    }
    const bound = this.db
      .prepare('SELECT COUNT(*) AS count FROM sessions WHERE assistant_id = ?')
      .get(id) as { count: number };
    if (Number(bound.count) > 0) {
      this.db
        .prepare(
          'UPDATE sessions SET assistant_id = ?, updated_at = ? WHERE assistant_id = ?',
        )
        .run(DEFAULT_ASSISTANT_ID, new Date().toISOString(), id);
    }
    this.db.prepare('DELETE FROM assistants WHERE id = ?').run(id);
  }

  removeSkillReferences(matches: (id: string) => boolean): string[] {
    const affected: string[] = [];
    for (const assistant of this.list()) {
      if (assistant.skillIds === null) continue;
      const remaining = assistant.skillIds.filter((id) => !matches(id));
      if (remaining.length === assistant.skillIds.length) continue;
      this.update(assistant.id, { skillIds: remaining });
      affected.push(assistant.id);
    }
    return affected;
  }

  private ensureDefault(): void {
    const existing = this.getById(DEFAULT_ASSISTANT_ID);
    if (existing) return;
    const now = new Date().toISOString();
    this.db
      .prepare(
        `INSERT OR IGNORE INTO assistants (
          id, name, description, icon, system_prompt, model_provider, model_id,
          thinking_level, skill_ids_json, is_builtin, created_at, updated_at
        ) VALUES (?, ?, '', 'bot', '', NULL, NULL, NULL, 'null', 1, ?, ?)`,
      )
      .run(DEFAULT_ASSISTANT_ID, DEFAULT_ASSISTANT_NAME, now, now);
  }

  private assertNameAvailable(name: string, excludeId?: string): void {
    const row = excludeId
      ? this.db
          .prepare('SELECT id FROM assistants WHERE name = ? AND id != ?')
          .get(name, excludeId)
      : this.db.prepare('SELECT id FROM assistants WHERE name = ?').get(name);
    if (row) {
      throw new ServiceError(409, 'assistant_name_taken', '助手名称已存在');
    }
  }
}
