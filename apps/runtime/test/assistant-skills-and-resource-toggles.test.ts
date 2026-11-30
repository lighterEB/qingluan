import assert from 'node:assert/strict';
import { mkdir, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import {
  connectTestWs,
  createTestRuntime,
  startFakeModelServer,
  streamFakeText,
} from './helpers.js';

interface AssistantDto {
  id: string;
  name: string;
  skillIds: string[];
}

async function writeTestSkill(
  skillsRoot: string,
  folder: string,
  name: string,
  description: string,
): Promise<void> {
  const skillDir = join(skillsRoot, folder);
  await mkdir(skillDir, { recursive: true });
  await writeFile(
    join(skillDir, 'SKILL.md'),
    `---\nname: ${name}\ndescription: ${description}\n---\n技能正文。`,
  );
}

async function configureModel(
  rt: Awaited<ReturnType<typeof createTestRuntime>>,
  baseUrl: string,
): Promise<void> {
  await rt.api('/api/providers', {
    method: 'POST',
    body: JSON.stringify({
      id: 'skill-provider',
      name: '测试服务商',
      api: 'openai-completions',
      baseUrl,
      apiKey: 'fake-key',
      models: [
        {
          id: 'skill-model',
          name: '测试模型',
          reasoning: false,
          contextWindow: 8192,
          maxTokens: 1024,
          supportsImages: false,
        },
      ],
    }),
  });
}

void test('助手技能按完整标识匹配，排除不同来源的同名技能', async (t) => {
  const model = await startFakeModelServer(t, (res) => streamFakeText(res));
  const rt = await createTestRuntime(t);
  const skillsRoot = join(rt.dataDir, 'agent', 'skills');
  await writeTestSkill(
    skillsRoot,
    'selected-skill',
    'selected-skill',
    '被助手选中的技能',
  );
  await writeTestSkill(
    skillsRoot,
    'other-skill',
    'other-skill',
    '未被选中的技能',
  );
  await configureModel(rt, model.baseUrl);

  const catalog = await rt.api<{
    resources: { skills: Array<{ id: string; name: string }> };
  }>('/api/resources');
  const selected = catalog.body.resources.skills.find(
    (skill) => skill.name === 'selected-skill',
  );
  assert.ok(selected);

  const workspace = await rt.api<{ workspace: { id: string } }>(
    '/api/workspaces',
    { method: 'POST', body: JSON.stringify({ path: rt.workspaceDir }) },
  );
  const workspaceId = workspace.body.workspace.id;
  await writeTestSkill(
    join(rt.workspaceDir, '.pi', 'skills'),
    'other-skill',
    'other-skill',
    '同名的工作区技能',
  );
  await rt.api(`/api/workspaces/${workspaceId}/trust`, {
    method: 'PUT',
    body: JSON.stringify({ decision: 'trust' }),
  });
  const candidates = await rt.api<{
    resources: Array<{ id: string; name: string; scope: string }>;
  }>(`/api/assistants/resources?workspaceId=${workspaceId}`);
  const other = candidates.body.resources.find(
    (skill) => skill.name === 'other-skill' && skill.scope === 'workspace',
  );
  assert.ok(other);

  const assistant = await rt.api<{ assistant: AssistantDto }>(
    '/api/assistants',
    {
      method: 'POST',
      body: JSON.stringify({
        name: '技能助手',
        skillIds: [selected.id, other.id],
      }),
    },
  );
  assert.equal(assistant.status, 201);

  const ws = await connectTestWs(rt.wsUrl, rt.token);
  t.after(() => ws.close());
  const submitted = await rt.api<{ session: { id: string } }>(
    '/api/sessions/submit',
    {
      method: 'POST',
      body: JSON.stringify({
        text: '你好',
        assistantId: assistant.body.assistant.id,
      }),
    },
  );
  assert.equal(submitted.status, 201);

  await ws.waitFor(
    (event) =>
      event.type === 'session.status' &&
      event.sessionId === submitted.body.session.id &&
      event.status === 'completed',
  );

  const sessionId = submitted.body.session.id;
  assert.deepEqual(await listSkillCommands(rt, sessionId), [
    '/skill:selected-skill',
  ]);
  const reload = await rt.api<{ reloaded: boolean }>('/api/resources/reload', {
    method: 'POST',
  });
  assert.equal(reload.body.reloaded, true);
  assert.deepEqual(await listSkillCommands(rt, sessionId), [
    '/skill:selected-skill',
  ]);

  const modelInput = model.requests.join('\n');
  assert.ok(modelInput.includes('selected-skill'));
  assert.ok(!modelInput.includes('other-skill'));
});

async function listSkillCommands(
  rt: Awaited<ReturnType<typeof createTestRuntime>>,
  sessionId: string,
): Promise<string[]> {
  const result = await rt.api<{
    commands: Array<{ command: string; source: string }>;
  }>(`/api/commands?sessionId=${sessionId}`);
  return result.body.commands
    .filter((item) => item.source === 'skill')
    .map((item) => item.command);
}

void test('资源启停配置反映到目录且可恢复', async (t) => {
  const rt = await createTestRuntime(t);
  const skillsRoot = join(rt.dataDir, 'agent', 'skills');
  await writeTestSkill(
    skillsRoot,
    'toggle-skill',
    'toggle-skill',
    '可启停技能',
  );

  const listed = await rt.api<{
    resources: {
      skills: Array<{
        id: string;
        name: string;
        path: string;
        enabled: boolean;
      }>;
    };
  }>('/api/resources');
  const skill = listed.body.resources.skills.find(
    (item) => item.name === 'toggle-skill',
  );
  assert.ok(skill);
  assert.equal(skill.enabled, true);

  const disabled = await rt.api('/api/resources/toggle', {
    method: 'POST',
    body: JSON.stringify({
      kind: 'skill',
      path: skill.path,
      enabled: false,
      scope: 'user',
    }),
  });
  assert.equal(disabled.status, 200);

  const afterDisable = await rt.api<{
    resources: {
      skills: Array<{
        id: string;
        name: string;
        path: string;
        enabled: boolean;
      }>;
    };
  }>('/api/resources');
  const disabledSkill = afterDisable.body.resources.skills.find(
    (item) => item.name === 'toggle-skill',
  );
  assert.ok(disabledSkill);
  assert.equal(disabledSkill.enabled, false);
  assert.equal(disabledSkill.id, skill.id);

  const enabledAgain = await rt.api('/api/resources/toggle', {
    method: 'POST',
    body: JSON.stringify({
      kind: 'skill',
      path: disabledSkill.path,
      enabled: true,
      scope: 'user',
    }),
  });
  assert.equal(enabledAgain.status, 200);

  const afterEnable = await rt.api<{
    resources: { skills: Array<{ name: string; enabled: boolean }> };
  }>('/api/resources');
  const enabledSkill = afterEnable.body.resources.skills.find(
    (item) => item.name === 'toggle-skill',
  );
  assert.ok(enabledSkill);
  assert.equal(enabledSkill.enabled, true);
});
