import { randomUUID } from 'node:crypto';
import type { DatabaseSync } from 'node:sqlite';

import { ServiceError } from '../settings/provider-service.js';

export interface PipelineStep {
  readonly roleId: string;
  readonly label: string;
  readonly promptTemplate: string;
  readonly parallelGroup?: string;
}

export interface PipelineRecord {
  readonly id: string;
  readonly name: string;
  readonly description: string;
  readonly steps: readonly PipelineStep[];
  readonly isBuiltin: boolean;
  readonly createdAt: string;
  readonly updatedAt: string;
}

export interface PipelineInput {
  readonly name: string;
  readonly description?: string;
  readonly steps: readonly PipelineStep[];
}

interface PipelineRow {
  id: string;
  name: string;
  description: string;
  steps_json: string;
  is_builtin: number;
  created_at: string;
  updated_at: string;
}

const BUILTIN_PIPELINES: readonly (PipelineInput & { id: string })[] = [
  {
    id: 'builtin-plan-implement-review',
    name: '规划 → 实现 → 评审',
    description: '架构师梳理方案，主助手落地修改，代码评审把关风险',
    steps: [
      {
        roleId: 'builtin-architect',
        label: '方案规划',
        promptTemplate: '针对以下目标梳理改动范围与最小实施方案：\n{{input}}',
      },
      {
        roleId: 'builtin-default',
        label: '落地实现',
        promptTemplate:
          '基于上一步规划实现改动并运行相关检查：\n目标：{{input}}\n\n规划结果：\n{{previous}}',
      },
      {
        roleId: 'builtin-reviewer',
        label: '代码评审',
        promptTemplate:
          '审查上述实现的风险、边界条件与遗漏：\n目标：{{input}}\n\n实现说明：\n{{previous}}',
      },
    ],
  },
  {
    id: 'builtin-debug-fix-verify',
    name: '定位 → 修复 → 核验',
    description: '排障定位根因，实施修复后由评审复核回归',
    steps: [
      {
        roleId: 'builtin-debugger',
        label: '根因定位',
        promptTemplate: '排查以下问题的根因与最小复现路径：\n{{input}}',
      },
      {
        roleId: 'builtin-default',
        label: '实施修复',
        promptTemplate:
          '按根因分析实施最小修复并补充测试：\n问题：{{input}}\n\n根因报告：\n{{previous}}',
      },
      {
        roleId: 'builtin-reviewer',
        label: '回归核验',
        promptTemplate:
          '核对修复是否覆盖根因且无回归风险：\n问题：{{input}}\n\n修复摘要：\n{{previous}}',
      },
    ],
  },
];

function mapRow(row: PipelineRow): PipelineRecord {
  let steps: PipelineStep[] = [];
  try {
    const parsed = JSON.parse(row.steps_json) as unknown;
    if (Array.isArray(parsed)) {
      steps = parsed.filter(
        (s): s is PipelineStep =>
          typeof s === 'object' &&
          s !== null &&
          typeof (s as PipelineStep).roleId === 'string' &&
          typeof (s as PipelineStep).promptTemplate === 'string',
      );
    }
  } catch {
    steps = [];
  }
  return {
    id: row.id,
    name: row.name,
    description: row.description,
    steps,
    isBuiltin: row.is_builtin === 1,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

function validateSteps(steps: readonly PipelineStep[]): PipelineStep[] {
  if (!Array.isArray(steps) || steps.length === 0) {
    throw new ServiceError(
      400,
      'invalid_pipeline_steps',
      '流水线至少需要 1 个步骤',
    );
  }
  if (steps.length > 8) {
    throw new ServiceError(
      400,
      'invalid_pipeline_steps',
      '流水线最多支持 8 个步骤',
    );
  }
  return steps.map((step, index) => {
    const roleId = step.roleId?.trim();
    const promptTemplate = step.promptTemplate?.trim();
    if (!roleId || !promptTemplate) {
      throw new ServiceError(
        400,
        'invalid_pipeline_steps',
        `第 ${index + 1} 步缺少角色或任务提示`,
      );
    }
    return {
      roleId,
      label: step.label?.trim() || `步骤 ${index + 1}`,
      promptTemplate,
      ...(step.parallelGroup?.trim()
        ? { parallelGroup: step.parallelGroup.trim() }
        : {}),
    };
  });
}

export class PipelineStore {
  constructor(private readonly db: DatabaseSync) {
    this.ensureBuiltins();
  }

  list(): PipelineRecord[] {
    const rows = this.db
      .prepare(
        'SELECT * FROM agent_pipelines ORDER BY is_builtin DESC, name ASC',
      )
      .all() as unknown as PipelineRow[];
    return rows.map(mapRow);
  }

  getById(id: string): PipelineRecord | undefined {
    const row = this.db
      .prepare('SELECT * FROM agent_pipelines WHERE id = ?')
      .get(id) as unknown as PipelineRow | undefined;
    return row ? mapRow(row) : undefined;
  }

  isRoleReferenced(roleId: string): boolean {
    return this.list().some((pipeline) =>
      pipeline.steps.some((step) => step.roleId === roleId),
    );
  }

  getOrThrow(id: string): PipelineRecord {
    const found = this.getById(id);
    if (!found) {
      throw new ServiceError(404, 'pipeline_not_found', '未找到指定协作流水线');
    }
    return found;
  }

  create(input: PipelineInput): PipelineRecord {
    const name = input.name.trim();
    if (!name) {
      throw new ServiceError(
        400,
        'invalid_pipeline_name',
        '流水线名称不能为空',
      );
    }
    const existing = this.db
      .prepare('SELECT 1 FROM agent_pipelines WHERE name = ?')
      .get(name);
    if (existing) {
      throw new ServiceError(409, 'pipeline_name_taken', '流水线名称已存在');
    }
    const steps = validateSteps(input.steps);
    const id = randomUUID();
    const now = new Date().toISOString();
    this.db
      .prepare(
        `INSERT INTO agent_pipelines (
          id, name, description, steps_json, is_builtin, created_at, updated_at
        ) VALUES (?, ?, ?, ?, 0, ?, ?)`,
      )
      .run(
        id,
        name,
        (input.description ?? '').trim(),
        JSON.stringify(steps),
        now,
        now,
      );
    return this.getOrThrow(id);
  }

  update(id: string, input: Partial<PipelineInput>): PipelineRecord {
    const current = this.getOrThrow(id);
    const name = input.name !== undefined ? input.name.trim() : current.name;
    if (!name) {
      throw new ServiceError(
        400,
        'invalid_pipeline_name',
        '流水线名称不能为空',
      );
    }
    if (name !== current.name) {
      const taken = this.db
        .prepare('SELECT 1 FROM agent_pipelines WHERE name = ? AND id != ?')
        .get(name, id);
      if (taken) {
        throw new ServiceError(409, 'pipeline_name_taken', '流水线名称已存在');
      }
    }
    const steps =
      input.steps !== undefined ? validateSteps(input.steps) : current.steps;
    const now = new Date().toISOString();
    this.db
      .prepare(
        `UPDATE agent_pipelines SET name = ?, description = ?, steps_json = ?, updated_at = ? WHERE id = ?`,
      )
      .run(
        name,
        input.description !== undefined
          ? input.description.trim()
          : current.description,
        JSON.stringify(steps),
        now,
        id,
      );
    return this.getOrThrow(id);
  }

  delete(id: string): void {
    const current = this.getOrThrow(id);
    if (current.isBuiltin) {
      throw new ServiceError(
        400,
        'builtin_pipeline_immutable',
        '内置流水线不能删除',
      );
    }
    this.db.prepare('DELETE FROM agent_pipelines WHERE id = ?').run(id);
  }

  private ensureBuiltins(): void {
    const now = new Date().toISOString();
    const existsById = this.db.prepare(
      'SELECT id FROM agent_pipelines WHERE id = ?',
    );
    const existsByName = this.db.prepare(
      'SELECT id FROM agent_pipelines WHERE name = ?',
    );
    const stmt = this.db.prepare(
      `INSERT INTO agent_pipelines (
        id, name, description, steps_json, is_builtin, created_at, updated_at
      ) VALUES (?, ?, ?, ?, 1, ?, ?)`,
    );
    for (const p of BUILTIN_PIPELINES) {
      if (existsById.get(p.id)) continue;
      let name = p.name;
      let suffixIndex = 1;
      while (existsByName.get(name)) {
        const suffix =
          suffixIndex === 1 ? '（内置）' : `（内置 ${suffixIndex}）`;
        name = `${p.name}${suffix}`;
        suffixIndex += 1;
      }
      stmt.run(
        p.id,
        name,
        p.description ?? '',
        JSON.stringify(p.steps),
        now,
        now,
      );
    }
  }
}
