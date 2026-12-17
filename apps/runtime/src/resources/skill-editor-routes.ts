import {
  mkdir,
  open,
  readFile,
  rmdir,
  unlink,
  writeFile,
  type FileHandle,
} from 'node:fs/promises';
import { join, resolve } from 'node:path';
import type { FastifyInstance } from 'fastify';

import type { RuntimeConfig } from '../config.js';
import { ServiceError } from '../settings/provider-service.js';
import type { ResourceCatalogService } from './resource-catalog.js';

export interface SkillEditorRouteDeps {
  readonly config: RuntimeConfig;
  readonly catalog: ResourceCatalogService;
  readonly onSkillsChanged: () => Promise<void>;
}

const SKILL_NAME_RE = /^[a-z0-9][a-z0-9-]{0,63}$/;

const saveSkillBodySchema = {
  type: 'object',
  required: ['name', 'description', 'content'],
  properties: {
    name: { type: 'string', minLength: 1, maxLength: 64 },
    description: { type: 'string', minLength: 1, maxLength: 240 },
    content: { type: 'string', minLength: 1 },
  },
} as const;

const updateSkillBodySchema = {
  type: 'object',
  required: ['description', 'content'],
  properties: {
    description: { type: 'string', minLength: 1, maxLength: 240 },
    content: { type: 'string', minLength: 1 },
  },
} as const;

function serializeSkillMarkdown(options: {
  name: string;
  description: string;
  content: string;
}): string {
  const body = options.content.replace(/^\r?\n+/, '');
  return `---\nname: ${options.name}\ndescription: ${JSON.stringify(options.description.trim())}\n---\n\n${body}\n`;
}

function parseSkillBody(raw: string): string {
  const stripped = raw.replace(/^---\r?\n[\s\S]*?\r?\n---\r?\n?/, '');
  return stripped.trimStart();
}

function normalizeSkillName(name: string): string {
  const clean = name.trim();
  if (!SKILL_NAME_RE.test(clean)) {
    throw new ServiceError(
      400,
      'invalid_skill_name',
      '技能名仅支持小写字母、数字和连字符（1–64 字符）',
    );
  }
  return clean;
}

function hasErrorCode(error: unknown, code: string): boolean {
  return (
    typeof error === 'object' &&
    error !== null &&
    'code' in error &&
    error.code === code
  );
}

async function createUserSkillFile(
  root: string,
  name: string,
  description: string,
  content: string,
): Promise<string> {
  const clean = normalizeSkillName(name);
  const skillDir = join(root, clean);
  await mkdir(skillDir, { recursive: true });
  const filePath = join(skillDir, 'SKILL.md');
  try {
    await writeFile(
      filePath,
      serializeSkillMarkdown({ name: clean, description, content }),
      { encoding: 'utf8', flag: 'wx' },
    );
  } catch (error) {
    if (hasErrorCode(error, 'EEXIST')) {
      throw new ServiceError(409, 'skill_exists', '同名技能已存在');
    }
    throw error;
  }
  return filePath;
}

async function updateUserSkillFile(
  root: string,
  name: string,
  description: string,
  content: string,
): Promise<string> {
  const clean = normalizeSkillName(name);
  const filePath = join(root, clean, 'SKILL.md');
  const markdown = serializeSkillMarkdown({
    name: clean,
    description,
    content,
  });
  let handle: FileHandle;
  try {
    handle = await open(filePath, 'r+');
  } catch (error) {
    if (hasErrorCode(error, 'ENOENT')) {
      throw new ServiceError(404, 'skill_not_found', '未找到指定技能');
    }
    throw error;
  }
  try {
    await handle.truncate(0);
    await handle.writeFile(markdown, { encoding: 'utf8' });
  } finally {
    await handle.close();
  }
  return filePath;
}

async function deleteUserSkillFile(root: string, name: string): Promise<void> {
  const clean = name.trim();
  if (!SKILL_NAME_RE.test(clean)) {
    throw new ServiceError(400, 'invalid_skill_name', '无效的技能名称');
  }
  const skillDir = join(root, clean);
  const filePath = join(skillDir, 'SKILL.md');
  try {
    await unlink(filePath);
  } catch (error) {
    if (hasErrorCode(error, 'ENOENT')) {
      throw new ServiceError(404, 'skill_not_found', '未找到指定技能');
    }
    throw error;
  }
  try {
    await rmdir(skillDir);
  } catch (error) {
    if (
      !hasErrorCode(error, 'ENOTEMPTY') &&
      !hasErrorCode(error, 'EEXIST') &&
      !hasErrorCode(error, 'ENOENT')
    ) {
      throw error;
    }
  }
}

function isEditableCustomSkill(
  root: string,
  name: string,
  resolvedTarget: string,
): boolean {
  const clean = name.trim();
  if (!SKILL_NAME_RE.test(clean)) return false;
  return resolve(join(root, clean, 'SKILL.md')) === resolvedTarget;
}

export function registerSkillEditorRoutes(
  app: FastifyInstance,
  deps: SkillEditorRouteDeps,
): void {
  const userSkillsRoot = () => resolve(join(deps.config.agentDir, 'skills'));

  app.get<{ Querystring: { path?: string; workspaceId?: string } }>(
    '/api/skills/content',
    async (request) => {
      const target = request.query.path?.trim();
      if (!target) {
        throw new ServiceError(400, 'invalid_path', '缺少技能文件路径');
      }
      const catalog = await deps.catalog.list(request.query.workspaceId);
      const resolvedTarget = resolve(target);
      const matched = catalog.skills.find(
        (item) => resolve(item.path) === resolvedTarget,
      );
      if (!matched) {
        throw new ServiceError(404, 'skill_not_found', '未找到指定的技能文件');
      }
      const raw = await readFile(matched.path, 'utf8');
      return {
        skill: {
          name: matched.name,
          description: matched.description,
          path: matched.path,
          scope: matched.scope,
          editable: isEditableCustomSkill(
            userSkillsRoot(),
            matched.name,
            resolvedTarget,
          ),
          raw,
          body: parseSkillBody(raw),
        },
      };
    },
  );

  app.post<{ Body: { name: string; description: string; content: string } }>(
    '/api/skills/custom',
    { schema: { body: saveSkillBodySchema } },
    async (request, reply) => {
      const filePath = await createUserSkillFile(
        userSkillsRoot(),
        request.body.name,
        request.body.description,
        request.body.content,
      );
      await deps.onSkillsChanged();
      return reply
        .code(201)
        .send({ name: request.body.name.trim(), path: filePath });
    },
  );

  app.put<{
    Params: { name: string };
    Body: { description: string; content: string };
  }>(
    '/api/skills/custom/:name',
    { schema: { body: updateSkillBodySchema } },
    async (request) => {
      const filePath = await updateUserSkillFile(
        userSkillsRoot(),
        request.params.name,
        request.body.description,
        request.body.content,
      );
      await deps.onSkillsChanged();
      return { name: request.params.name.trim(), path: filePath };
    },
  );

  app.delete<{ Params: { name: string } }>(
    '/api/skills/custom/:name',
    async (request, reply) => {
      await deleteUserSkillFile(userSkillsRoot(), request.params.name);
      await deps.onSkillsChanged();
      return reply.code(204).send();
    },
  );
}
