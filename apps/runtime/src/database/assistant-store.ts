import { randomUUID } from 'node:crypto';
import type { DatabaseSync } from 'node:sqlite';

import { BUILTIN_ROLE_SEEDS } from './builtin-roles.js';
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
  readonly allowedTools: readonly string[] | null;
  readonly mcpServers: readonly string[] | null;
  readonly canBePrimary: boolean;
  readonly canBeDelegated: boolean;
  readonly maxConcurrency: number;
  readonly maxCostUsd: number | null;
  readonly roleCategory: string;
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
  readonly allowedTools?: readonly string[] | null;
  readonly mcpServers?: readonly string[] | null;
  readonly canBePrimary?: boolean;
  readonly canBeDelegated?: boolean;
  readonly maxConcurrency?: number;
  readonly maxCostUsd?: number | null;
  readonly roleCategory?: string;
}

export const DEFAULT_ASSISTANT_ID = 'builtin-default';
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
  allowed_tools_json: string | null;
  mcp_servers_json: string | null;
  can_be_primary: number;
  can_be_delegated: number;
  max_concurrency: number;
  max_cost_usd: number | null;
  role_category: string;
  is_builtin: number;
  created_at: string;
  updated_at: string;
}

function parseOptionalStringList(raw: string | null): string[] | null {
  if (!raw) return null;
  try {
    const parsed: unknown = JSON.parse(raw);
    if (Array.isArray(parsed)) {
      return parsed.filter((item): item is string => typeof item === 'string');
    }
  } catch {
    return null;
  }
  return null;
}

function mapRow(row: AssistantRow): AssistantRecord {
  return {
    id: row.id,
    name: row.name,
    description: row.description,
    icon: row.icon,
    systemPrompt: row.system_prompt,
    modelProvider: row.model_provider,
    modelId: row.model_id,
    thinkingLevel: row.thinking_level,
    skillIds: parseOptionalStringList(row.skill_ids_json),
    allowedTools: parseOptionalStringList(row.allowed_tools_json),
    mcpServers: parseOptionalStringList(row.mcp_servers_json),
    canBePrimary: row.can_be_primary !== 0,
    canBeDelegated: row.can_be_delegated !== 0,
    maxConcurrency: Math.max(1, Math.min(8, Number(row.max_concurrency) || 3)),
    maxCostUsd:
      typeof row.max_cost_usd === 'number' && Number.isFinite(row.max_cost_usd)
        ? row.max_cost_usd
        : null,
    roleCategory: row.role_category || 'general',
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

function normalizeOptionalList(
  value: readonly string[] | null | undefined,
): string[] | null {
  if (value == null) return null;
  return [...new Set(value.map((s) => s.trim()).filter(Boolean))];
}

function normalizeInput(input: AssistantInput): AssistantInput {
  const name = validateAssistantName(input.name);
  const rawMax = input.maxConcurrency ?? 3;
  return {
    ...input,
    name,
    description: (input.description ?? '').trim(),
    icon: input.icon?.trim() || 'general',
    systemPrompt: input.systemPrompt ?? '',
    skillIds: normalizeOptionalList(input.skillIds),
    allowedTools: normalizeOptionalList(input.allowedTools),
    mcpServers: normalizeOptionalList(input.mcpServers),
    canBePrimary: input.canBePrimary ?? true,
    canBeDelegated: input.canBeDelegated ?? true,
    maxConcurrency: Math.max(1, Math.min(8, Math.floor(rawMax))),
    maxCostUsd:
      typeof input.maxCostUsd === 'number' && input.maxCostUsd > 0
        ? input.maxCostUsd
        : null,
    roleCategory: input.roleCategory?.trim() || 'general',
  };
}

export class AssistantStore {
  constructor(private readonly db: DatabaseSync) {
    this.ensureBuiltins();
  }

  list(): AssistantRecord[] {
    const rows = this.db
      .prepare(
        `SELECT * FROM assistants
         ORDER BY CASE WHEN id = ? THEN 0 ELSE 1 END, is_builtin DESC, name ASC`,
      )
      .all(DEFAULT_ASSISTANT_ID) as unknown as AssistantRow[];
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
          thinking_level, skill_ids_json, allowed_tools_json, mcp_servers_json,
          can_be_primary, can_be_delegated, max_concurrency, max_cost_usd,
          role_category, is_builtin, created_at, updated_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?)`,
      )
      .run(
        id,
        normalized.name,
        normalized.description ?? '',
        normalized.icon ?? 'general',
        normalized.systemPrompt ?? '',
        normalized.modelProvider ?? null,
        normalized.modelId ?? null,
        normalized.thinkingLevel ?? null,
        JSON.stringify(normalized.skillIds ?? null),
        normalized.allowedTools
          ? JSON.stringify(normalized.allowedTools)
          : null,
        normalized.mcpServers ? JSON.stringify(normalized.mcpServers) : null,
        normalized.canBePrimary === false ? 0 : 1,
        normalized.canBeDelegated === false ? 0 : 1,
        normalized.maxConcurrency ?? 3,
        normalized.maxCostUsd ?? null,
        normalized.roleCategory ?? 'general',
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
    const nextAllowed =
      input.allowedTools === undefined
        ? current.allowedTools
        : normalizeOptionalList(input.allowedTools);
    const nextMcps =
      input.mcpServers === undefined
        ? current.mcpServers
        : normalizeOptionalList(input.mcpServers);
    const nextMaxConc =
      input.maxConcurrency !== undefined
        ? Math.max(1, Math.min(8, Math.floor(input.maxConcurrency)))
        : current.maxConcurrency;
    const nextMaxCost =
      input.maxCostUsd !== undefined
        ? input.maxCostUsd && input.maxCostUsd > 0
          ? input.maxCostUsd
          : null
        : current.maxCostUsd;
    this.db
      .prepare(
        `UPDATE assistants SET
          name = ?, description = ?, icon = ?, system_prompt = ?,
          model_provider = ?, model_id = ?, thinking_level = ?, skill_ids_json = ?,
          allowed_tools_json = ?, mcp_servers_json = ?,
          can_be_primary = ?, can_be_delegated = ?,
          max_concurrency = ?, max_cost_usd = ?, role_category = ?,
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
            : normalizeOptionalList(input.skillIds),
        ),
        nextAllowed ? JSON.stringify(nextAllowed) : null,
        nextMcps ? JSON.stringify(nextMcps) : null,
        (input.canBePrimary ?? current.canBePrimary) ? 1 : 0,
        (input.canBeDelegated ?? current.canBeDelegated) ? 1 : 0,
        nextMaxConc,
        nextMaxCost,
        input.roleCategory?.trim() || current.roleCategory,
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
      allowedTools: source.allowedTools,
      mcpServers: source.mcpServers,
      canBePrimary: source.canBePrimary,
      canBeDelegated: source.canBeDelegated,
      maxConcurrency: source.maxConcurrency,
      maxCostUsd: source.maxCostUsd,
      roleCategory: source.roleCategory,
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

  private ensureBuiltins(): void {
    const now = new Date().toISOString();
    const existsById = this.db.prepare(
      'SELECT id FROM assistants WHERE id = ?',
    );
    const existsByName = this.db.prepare(
      'SELECT id FROM assistants WHERE name = ?',
    );
    const stmt = this.db.prepare(
      `INSERT INTO assistants (
        id, name, description, icon, system_prompt, model_provider, model_id,
        thinking_level, skill_ids_json, allowed_tools_json, mcp_servers_json,
        can_be_primary, can_be_delegated, max_concurrency, max_cost_usd,
        role_category, is_builtin, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, NULL, NULL, NULL, 'null', ?, NULL, ?, ?, 3, NULL, ?, 1, ?, ?)`,
    );
    for (const seed of BUILTIN_ROLE_SEEDS) {
      if (existsById.get(seed.id)) continue;
      // 旧库可能已有同名自定义助手：保留用户记录与名称，为内置角色生成唯一名称。
      let name = seed.name.slice(0, MAX_ASSISTANT_NAME_LENGTH);
      let suffixIndex = 1;
      while (existsByName.get(name)) {
        const suffix =
          suffixIndex === 1 ? '（内置）' : `（内置 ${suffixIndex}）`;
        const head = seed.name
          .slice(0, Math.max(1, MAX_ASSISTANT_NAME_LENGTH - suffix.length))
          .trimEnd();
        name = `${head}${suffix}`;
        suffixIndex += 1;
      }
      stmt.run(
        seed.id,
        name,
        seed.description,
        seed.icon,
        seed.systemPrompt,
        seed.allowedTools ? JSON.stringify(seed.allowedTools) : null,
        seed.canBePrimary ? 1 : 0,
        seed.canBeDelegated ? 1 : 0,
        seed.roleCategory,
        now,
        now,
      );
    }
    const verifyBuiltin = this.db.prepare(
      'SELECT id FROM assistants WHERE id = ? AND is_builtin = 1',
    );
    const missing = BUILTIN_ROLE_SEEDS.filter(
      (seed) => !verifyBuiltin.get(seed.id),
    );
    if (missing.length > 0) {
      throw new Error(
        `内置角色初始化失败：${missing.map((seed) => seed.id).join(', ')}`,
      );
    }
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
