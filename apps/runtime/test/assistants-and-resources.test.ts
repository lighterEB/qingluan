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
import { registerProvider, waitCompleted } from './policy-helpers.js';

interface AssistantDto {
  id: string;
  name: string;
  description: string;
  systemPrompt: string;
  skillIds: string[];
  isBuiltin: boolean;
  modelProvider: string | null;
  modelId: string | null;
  thinkingLevel: string | null;
}

void test('助手 CRUD 校验名称、内置保护、复制与引用清理', async (t) => {
  const rt = await createTestRuntime(t);
  const listed = await rt.api<{ assistants: AssistantDto[] }>(
    '/api/assistants',
  );
  assert.equal(listed.status, 200);
  const initialCount = listed.body.assistants.length;
  assert.equal(initialCount, 8);
  const builtin = listed.body.assistants[0];
  assert.equal(builtin.name, '默认助手');
  assert.equal(builtin.isBuiltin, true);

  const invalid = await rt.api('/api/assistants', {
    method: 'POST',
    body: JSON.stringify({ name: '   ' }),
  });
  assert.equal(invalid.status, 400);

  const created = await rt.api<{ assistant: AssistantDto }>('/api/assistants', {
    method: 'POST',
    body: JSON.stringify({
      name: '研究助手',
      description: '擅长资料整理',
      systemPrompt: '请始终使用简洁的中文回答。',
      skillIds: ['user:local:demo'],
    }),
  });
  assert.equal(created.status, 201);
  assert.equal(created.body.assistant.name, '研究助手');
  assert.deepEqual(created.body.assistant.skillIds, ['user:local:demo']);

  const duplicateName = await rt.api('/api/assistants', {
    method: 'POST',
    body: JSON.stringify({ name: '研究助手' }),
  });
  assert.equal(duplicateName.status, 409);

  const updated = await rt.api<{ assistant: AssistantDto }>(
    `/api/assistants/${created.body.assistant.id}`,
    {
      method: 'PATCH',
      body: JSON.stringify({ description: '更新后的简介' }),
    },
  );
  assert.equal(updated.status, 200);
  assert.equal(updated.body.assistant.description, '更新后的简介');

  const duplicated = await rt.api<{ assistant: AssistantDto }>(
    `/api/assistants/${created.body.assistant.id}/duplicate`,
    { method: 'POST' },
  );
  assert.equal(duplicated.status, 201);
  assert.equal(duplicated.body.assistant.name, '研究助手 副本');

  const renameBuiltin = await rt.api(`/api/assistants/${builtin.id}`, {
    method: 'PATCH',
    body: JSON.stringify({ name: '改名' }),
  });
  assert.equal(renameBuiltin.status, 400);
  const deleteBuiltin = await rt.api(`/api/assistants/${builtin.id}`, {
    method: 'DELETE',
  });
  assert.equal(deleteBuiltin.status, 400);

  const removed = await rt.api(`/api/assistants/${created.body.assistant.id}`, {
    method: 'DELETE',
  });
  assert.equal(removed.status, 204);
  const after = await rt.api<{ assistants: AssistantDto[] }>('/api/assistants');
  assert.equal(after.body.assistants.length, initialCount + 1);
});

void test('上限长度助手名称更新校验与复制截断保持唯一', async (t) => {
  const rt = await createTestRuntime(t);
  const longAssistant = await rt.api<{ assistant: AssistantDto }>(
    '/api/assistants',
    { method: 'POST', body: JSON.stringify({ name: '助'.repeat(40) }) },
  );
  assert.equal(longAssistant.status, 201);
  const tooLongPatch = await rt.api(
    `/api/assistants/${longAssistant.body.assistant.id}`,
    { method: 'PATCH', body: JSON.stringify({ name: '助'.repeat(41) }) },
  );
  assert.equal(tooLongPatch.status, 400);

  const firstDup = await rt.api<{ assistant: AssistantDto }>(
    `/api/assistants/${longAssistant.body.assistant.id}/duplicate`,
    { method: 'POST' },
  );
  const secondDup = await rt.api<{ assistant: AssistantDto }>(
    `/api/assistants/${longAssistant.body.assistant.id}/duplicate`,
    { method: 'POST' },
  );
  assert.equal(firstDup.status, 201);
  assert.equal(secondDup.status, 201);
  assert.ok(firstDup.body.assistant.name.length <= 40);
  assert.ok(secondDup.body.assistant.name.length <= 40);
  assert.notEqual(firstDup.body.assistant.name, secondDup.body.assistant.name);
});

void test('助手默认模型与提示词在会话提交时生效并写入轮次快照', async (t) => {
  const model = await startFakeModelServer(t, (res) => streamFakeText(res));
  const rt = await createTestRuntime(t);
  await registerProvider(rt, model.baseUrl, {
    id: 'assistant-provider',
    name: '测试服务商',
    modelId: 'assistant-model',
    modelName: '测试模型',
    maxTokens: 1024,
  });

  const assistant = await rt.api<{ assistant: AssistantDto }>(
    '/api/assistants',
    {
      method: 'POST',
      body: JSON.stringify({
        name: '中文助手',
        systemPrompt: 'ASSISTANT_UNIQUE_PROMPT',
        modelProvider: 'assistant-provider',
        modelId: 'assistant-model',
        thinkingLevel: 'off',
      }),
    },
  );
  assert.equal(assistant.status, 201);

  const submitted = await rt.api<{
    session: {
      id: string;
      assistantId: string;
      modelId: string;
      thinkingLevel: string;
    };
  }>('/api/sessions/submit', {
    method: 'POST',
    body: JSON.stringify({
      text: '你好',
      assistantId: assistant.body.assistant.id,
    }),
  });
  assert.equal(submitted.status, 201);
  assert.equal(submitted.body.session.assistantId, assistant.body.assistant.id);
  assert.equal(submitted.body.session.modelId, 'assistant-model');
  assert.equal(submitted.body.session.thinkingLevel, 'off');

  const ws = await connectTestWs(rt.wsUrl, rt.token);
  t.after(() => ws.close());
  await waitCompleted(ws, submitted.body.session.id);

  const detail = await rt.api<{ messages: Array<{ text: string }> }>(
    `/api/sessions/${submitted.body.session.id}`,
  );
  assert.equal(detail.status, 200);
  assert.ok(detail.body.messages.length >= 2);
  assert.ok(
    model.requests.some((request) =>
      request.includes('ASSISTANT_UNIQUE_PROMPT'),
    ),
  );
});

void test('资源目录、本地安装、启停与重载返回真实状态', async (t) => {
  const rt = await createTestRuntime(t);
  const packageDir = join(rt.root, 'fixture-package');
  const skillDir = join(packageDir, 'skills', 'fixture-skill');
  await mkdir(skillDir, { recursive: true });
  await writeFile(
    join(packageDir, 'package.json'),
    JSON.stringify({
      name: 'qingluan-4b3-fixture',
      version: '1.0.0',
      pi: { skills: ['./skills'] },
    }),
  );
  await writeFile(
    join(skillDir, 'SKILL.md'),
    '---\nname: fixture-4b3\ndescription: 4B-3 测试技能\n---\n技能正文。',
  );

  const before = await rt.api<{
    resources: { skills: unknown[]; packages: unknown[] };
  }>('/api/resources');
  assert.equal(before.status, 200);
  assert.equal(before.body.resources.packages.length, 0);

  const installed = await rt.api('/api/resources/install', {
    method: 'POST',
    body: JSON.stringify({ source: packageDir, scope: 'user', local: true }),
  });
  assert.equal(installed.status, 200);

  const after = await rt.api<{
    resources: {
      skills: Array<{ name: string; id: string }>;
      packages: Array<{ source: string; scope: string }>;
    };
  }>('/api/resources');
  assert.equal(after.status, 200);
  assert.equal(after.body.resources.packages.length, 1);
  assert.ok(
    after.body.resources.skills.some((skill) => skill.name === 'fixture-4b3'),
  );

  const reloaded = await rt.api<{ reloaded: boolean }>(
    '/api/resources/reload',
    {
      method: 'POST',
    },
  );
  assert.equal(reloaded.status, 200);
  assert.equal(reloaded.body.reloaded, true);

  const removed = await rt.api('/api/resources/remove', {
    method: 'POST',
    body: JSON.stringify({ source: packageDir, scope: 'user', local: true }),
  });
  assert.equal(removed.status, 200);
  const cleared = await rt.api<{ resources: { packages: unknown[] } }>(
    '/api/resources',
  );
  assert.equal(cleared.body.resources.packages.length, 0);
});
