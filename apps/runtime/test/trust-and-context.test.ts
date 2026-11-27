import assert from 'node:assert/strict';
import { mkdir, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import {
  connectTestWs,
  createTestRuntime,
  startFakeModelServer,
  streamFakeText,
  type WsCollector,
} from './helpers.js';

type ApiCaller = <T = unknown>(
  path: string,
  init?: RequestInit,
) => Promise<{ status: number; body: T }>;

async function setupMockProvider(
  api: ApiCaller,
  baseUrl: string,
): Promise<void> {
  const res = await api('/api/providers', {
    method: 'POST',
    body: JSON.stringify({
      id: 'mock-provider',
      name: 'Mock Provider',
      api: 'openai-completions',
      baseUrl,
      apiKey: 'mock-secret-key',
      models: [
        {
          id: 'mock-model',
          name: 'Mock Model',
          reasoning: false,
          contextWindow: 65536,
          maxTokens: 2048,
        },
      ],
    }),
  });
  assert.equal(res.status, 201);
}

async function waitForIdleCompletion(
  ws: WsCollector,
  sessionId: string,
  prevCount: number,
): Promise<number> {
  let matched = 0;
  await ws.waitFor((event) => {
    if (
      event.type === 'session.status' &&
      event.sessionId === sessionId &&
      event.status === 'completed'
    ) {
      matched += 1;
      return matched > prevCount;
    }
    return false;
  });
  return matched;
}

async function createAndCompleteSession(
  api: ApiCaller,
  ws: WsCollector,
  text: string,
  workspaceId?: string,
): Promise<string> {
  const submit = await api<{ session: { id: string } }>(
    '/api/sessions/submit',
    {
      method: 'POST',
      body: JSON.stringify({
        text,
        ...(workspaceId ? { workspaceId } : {}),
        modelProvider: 'mock-provider',
        modelId: 'mock-model',
      }),
    },
  );
  assert.equal(submit.status, 201);
  const sessionId = submit.body.session.id;
  await waitForIdleCompletion(ws, sessionId, 0);
  return sessionId;
}

void test('项目可信门控工作区技能重载与策略切换', async (t) => {
  const rt = await createTestRuntime(t);
  const fake = await startFakeModelServer(t);
  await setupMockProvider(rt.api, fake.baseUrl);

  const skillDir = join(rt.workspaceDir, '.pi', 'skills', 'demo-skill');
  await mkdir(skillDir, { recursive: true });
  await writeFile(
    join(skillDir, 'SKILL.md'),
    '---\nname: demo-skill\ndescription: Demo workspace skill\n---\nDemo body.',
  );
  await writeFile(join(rt.workspaceDir, 'AGENTS.md'), 'Project instructions.');

  const wsCreate = await rt.api<{
    workspace: {
      id: string;
      hasProtectedResources: boolean;
      trustStatus: string;
      needsTrustPrompt: boolean;
    };
  }>('/api/workspaces', {
    method: 'POST',
    body: JSON.stringify({ path: rt.workspaceDir, name: 'demo-ws' }),
  });
  assert.equal(wsCreate.status, 201);
  const wsId = wsCreate.body.workspace.id;
  assert.equal(wsCreate.body.workspace.hasProtectedResources, true);
  assert.equal(wsCreate.body.workspace.trustStatus, 'undecided');
  assert.equal(wsCreate.body.workspace.needsTrustPrompt, true);

  await rt.api('/api/settings', {
    method: 'PATCH',
    body: JSON.stringify({ projectResourcePolicy: 'deny' }),
  });
  const deniedList = await rt.api<{
    workspaces: Array<{ needsTrustPrompt: boolean }>;
  }>('/api/workspaces');
  assert.equal(deniedList.body.workspaces[0]?.needsTrustPrompt, false);

  await rt.api('/api/settings', {
    method: 'PATCH',
    body: JSON.stringify({ projectResourcePolicy: 'ask' }),
  });
  const denyOnce = await rt.api<{
    workspace: { trustStatus: string; needsTrustPrompt: boolean };
  }>(`/api/workspaces/${wsId}/trust`, {
    method: 'PUT',
    body: JSON.stringify({ decision: 'deny_once' }),
  });
  assert.equal(denyOnce.body.workspace.trustStatus, 'session_denied');
  assert.equal(denyOnce.body.workspace.needsTrustPrompt, false);

  const ws = await connectTestWs(rt.wsUrl, rt.token);
  t.after(() => ws.close());
  const sessionId = await createAndCompleteSession(
    rt.api,
    ws,
    '第一次检查技能加载',
    wsId,
  );
  assert.ok(!fake.requests.at(-1)?.includes('demo-skill'));

  const trustRes = await rt.api<{ workspace: { trustStatus: string } }>(
    `/api/workspaces/${wsId}/trust`,
    { method: 'PUT', body: JSON.stringify({ decision: 'trust' }) },
  );
  assert.equal(trustRes.body.workspace.trustStatus, 'trusted');

  await rt.api(`/api/sessions/${sessionId}/messages`, {
    method: 'POST',
    body: JSON.stringify({ text: '信任后再次请求' }),
  });
  await waitForIdleCompletion(ws, sessionId, 1);
  assert.ok(fake.requests.at(-1)?.includes('demo-skill'));

  const resetRes = await rt.api<{
    workspace: { trustStatus: string; needsTrustPrompt: boolean };
  }>(`/api/workspaces/${wsId}/trust`, {
    method: 'PUT',
    body: JSON.stringify({ decision: 'reset' }),
  });
  assert.equal(resetRes.body.workspace.trustStatus, 'undecided');
  assert.equal(resetRes.body.workspace.needsTrustPrompt, true);
});

void test('上下文文件列表包含作用分类且仅允许白名单预览', async (t) => {
  const rt = await createTestRuntime(t);
  const fake = await startFakeModelServer(t);
  await setupMockProvider(rt.api, fake.baseUrl);

  const agentsPath = join(rt.workspaceDir, 'AGENTS.md');
  const appendDir = join(rt.workspaceDir, '.pi');
  const appendPath = join(appendDir, 'APPEND_SYSTEM.md');
  const unrelatedPath = join(rt.workspaceDir, 'unrelated.txt');
  await mkdir(appendDir, { recursive: true });
  await writeFile(agentsPath, 'Workspace agents guidance.');
  await writeFile(appendPath, 'Extra workspace system rules.');
  await writeFile(unrelatedPath, 'Not a context file.');

  const wsCreate = await rt.api<{ workspace: { id: string } }>(
    '/api/workspaces',
    { method: 'POST', body: JSON.stringify({ path: rt.workspaceDir }) },
  );
  await rt.api(`/api/workspaces/${wsCreate.body.workspace.id}/trust`, {
    method: 'PUT',
    body: JSON.stringify({ decision: 'trust' }),
  });
  const ws = await connectTestWs(rt.wsUrl, rt.token);
  t.after(() => ws.close());
  const sessionId = await createAndCompleteSession(
    rt.api,
    ws,
    '读取上下文信息',
    wsCreate.body.workspace.id,
  );

  const ctx = await rt.api<{
    context: {
      contextFiles: Array<{
        path: string;
        name: string;
        kind: string;
        scope: string;
      }>;
    };
  }>(`/api/sessions/${sessionId}/context`);
  assert.equal(ctx.status, 200);
  const agentsMeta = ctx.body.context.contextFiles.find(
    (f) => f.name === 'AGENTS.md',
  );
  const appendMeta = ctx.body.context.contextFiles.find(
    (f) => f.name === 'APPEND_SYSTEM.md',
  );
  assert.equal(agentsMeta?.kind, 'context');
  assert.equal(agentsMeta?.scope, 'workspace');
  assert.equal(appendMeta?.kind, 'system_append');
  assert.equal(appendMeta?.scope, 'workspace');

  const previewOk = await rt.api<{
    file: { content: string; truncated: boolean };
  }>(
    `/api/sessions/${sessionId}/context-file?path=${encodeURIComponent(agentsMeta!.path)}`,
  );
  assert.equal(previewOk.status, 200);
  assert.equal(previewOk.body.file.content, 'Workspace agents guidance.');
  assert.equal(previewOk.body.file.truncated, false);

  const previewBlocked = await rt.api(
    `/api/sessions/${sessionId}/context-file?path=${encodeURIComponent(unrelatedPath)}`,
  );
  assert.equal(previewBlocked.status, 404);
});

void test('手动压缩广播事件并清零上下文占用且失败时保留历史', async (t) => {
  const rt = await createTestRuntime(t);
  let failSummary = false;
  const fake = await startFakeModelServer(t, async (res, n, body) => {
    if (failSummary && body.includes('summar')) {
      res.writeHead(401, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ error: { message: 'Summary auth failed' } }));
      return;
    }
    await streamFakeText(res, [`第${n}轮摘要或回复。`]);
  });
  await setupMockProvider(rt.api, fake.baseUrl);

  const ws = await connectTestWs(rt.wsUrl, rt.token);
  t.after(() => ws.close());

  const longRecent = `RECENT_FACT_2 ${'recent '.repeat(13000)}`;
  const sessionId = await createAndCompleteSession(
    rt.api,
    ws,
    `OLD_FACT_1 ${'history '.repeat(200)}`,
  );
  await rt.api(`/api/sessions/${sessionId}/messages`, {
    method: 'POST',
    body: JSON.stringify({ text: longRecent }),
  });
  await waitForIdleCompletion(ws, sessionId, 1);

  const compactOk = await rt.api<{
    compaction?: { summary: string; tokensBefore: number };
    message?: string;
  }>(`/api/sessions/${sessionId}/compact`, {
    method: 'POST',
    body: JSON.stringify({ instructions: '保留事实' }),
  });
  assert.equal(compactOk.status, 200, JSON.stringify(compactOk.body));
  assert.ok((compactOk.body.compaction?.summary.length ?? 0) > 0);
  await ws.waitFor(
    (e) =>
      e.type === 'session.compaction' &&
      e.sessionId === sessionId &&
      e.phase === 'end' &&
      !e.aborted,
  );

  const ctxAfter = await rt.api<{
    context: { contextUsage: { tokens: number | null } | null };
  }>(`/api/sessions/${sessionId}/context`);
  assert.equal(ctxAfter.body.context.contextUsage?.tokens, null);

  const detailAfter = await rt.api<{ messages: Array<{ role: string }> }>(
    `/api/sessions/${sessionId}`,
  );
  assert.ok(detailAfter.body.messages.some((m) => m.role === 'compaction'));

  const session2 = await createAndCompleteSession(
    rt.api,
    ws,
    `KEEP_HISTORY_ONLY ${'history '.repeat(200)}`,
  );
  await rt.api(`/api/sessions/${session2}/messages`, {
    method: 'POST',
    body: JSON.stringify({ text: longRecent }),
  });
  await waitForIdleCompletion(ws, session2, 1);

  failSummary = true;
  const compactFail = await rt.api<{ error: string }>(
    `/api/sessions/${session2}/compact`,
    { method: 'POST', body: JSON.stringify({}) },
  );
  assert.equal(compactFail.status, 400);
  assert.equal(compactFail.body.error, 'compaction_failed');

  const detail2 = await rt.api<{ messages: Array<{ role: string }> }>(
    `/api/sessions/${session2}`,
  );
  assert.ok(!detail2.body.messages.some((m) => m.role === 'compaction'));
  assert.equal(
    detail2.body.messages.filter((m) => m.role === 'user').length,
    2,
  );
});
