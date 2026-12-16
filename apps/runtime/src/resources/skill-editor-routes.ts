import { mkdir, readFile, rm, writeFile } from 'node:fs/promises';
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

async function writeUserSkillFile(
  root: string,
  name: string,
  description: string,
  content: string,
): Promise<string> {
  const clean = name.trim();
  if (!SKILL_NAME_RE.test(clean)) {
    throw new ServiceError(
      400,
      'invalid_skill_name',
      '技能名仅支持小写字母、数字和连字符（1–64 字符）',
    );
  }
  const skillDir = join(root, clean);
  await mkdir(skillDir, { recursive: true });
  const filePath = join(skillDir, 'SKILL.md');
  await writeFile(
    filePath,
    serializeSkillMarkdown({ name: clean, description, content }),
    'utf8',
  );
  return filePath;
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
          editable: resolvedTarget.startsWith(userSkillsRoot()),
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
      const filePath = await writeUserSkillFile(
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
      const filePath = await writeUserSkillFile(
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
      const name = request.params.name.trim();
      if (!SKILL_NAME_RE.test(name)) {
        throw new ServiceError(400, 'invalid_skill_name', '无效的技能名称');
      }
      await rm(join(userSkillsRoot(), name), { recursive: true, force: true });
      await deps.onSkillsChanged();
      return reply.code(204).send();
    },
  );
}
