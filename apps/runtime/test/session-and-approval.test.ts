import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
import { mkdir, readFile, rename, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import {
  connectTestWs,
  createTestRuntime,
  startFakeModelServer,
  streamFakeText,
  streamFakeToolCall,
  writeSseChunk,
} from './helpers.js';

const timeout = { timeout: 25_000 };

async function registerFakeProvider(
  rt: Awaited<ReturnType<typeof createTestRuntime>>,
  baseUrl: string,
) {
  const res = await rt.api('/api/providers', {
    method: 'POST',
    body: JSON.stringify({
      id: 'fake-provider',
      name: 'Fake Provider',
      api: 'openai-completions',
      baseUrl,
      apiKey: 'fake-key',
      models: [
        {
          id: 'fake-text',
          name: 'Fake Text',
          reasoning: false,
          contextWindow: 8192,
          maxTokens: 256,
        },
      ],
    }),
  });
  assert.equal(res.status, 201);
}

void test(
  'free chat, continue in workspace, rename, archive, fork and delete',
  timeout,
  async (t) => {
    const model = await startFakeModelServer(t);
    const rt = await createTestRuntime(t);
    await registerFakeProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const emptyRes = await rt.api('/api/sessions/submit', {
      method: 'POST',
      body: JSON.stringify({ text: '   ' }),
    });
    assert.equal(emptyRes.status, 400);
    assert.equal(
      (await rt.api<{ sessions: unknown[] }>('/api/sessions')).body.sessions
        .length,
      0,
    );

    const submit = await rt.api<{
      session: {
        id: string;
        workspaceId: string | null;
        approvalPolicy: string;
      };
    }>('/api/sessions/submit', {
      method: 'POST',
      body: JSON.stringify({
        text: '自由对话测试',
        modelProvider: 'fake-provider',
        modelId: 'fake-text',
      }),
    });
    assert.equal(submit.status, 201);
    const freeId = submit.body.session.id;
    assert.equal(submit.body.session.workspaceId, null);

    await ws.waitFor(
      (e) =>
        e.type === 'session.status' &&
        e.sessionId === freeId &&
        e.status === 'completed',
    );

    const ctxRes = await rt.api<{
      context: { availableTools: Array<{ name: string }> };
    }>(`/api/sessions/${freeId}/context`);
    assert.deepEqual(
      ctxRes.body.context.availableTools.map((tool) => tool.name).sort(),
      ['bash', 'edit', 'read', 'write'],
    );

    const wsCreate = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      {
        method: 'POST',
        body: JSON.stringify({ path: rt.workspaceDir, name: 'demo-ws' }),
      },
    );
    assert.equal(wsCreate.status, 201);
    const wsId = wsCreate.body.workspace.id;

    const cont = await rt.api<{
      session: { id: string; workspaceId: string; parentSessionId: string };
      messages: Array<{ role: string; text: string }>;
    }>(`/api/sessions/${freeId}/continue-in-workspace`, {
      method: 'POST',
      body: JSON.stringify({ workspaceId: wsId, archiveSource: true }),
    });
    assert.equal(cont.status, 201);
    assert.equal(cont.body.session.workspaceId, wsId);
    assert.equal(cont.body.session.parentSessionId, freeId);
    assert.ok(cont.body.messages.some((m) => m.text.includes('青鸾')));

    const archivedSend = await rt.api(`/api/sessions/${freeId}/messages`, {
      method: 'POST',
      body: JSON.stringify({ text: 'should fail' }),
    });
    assert.equal(archivedSend.status, 409);

    const renamed = await rt.api<{ session: { title: string } }>(
      `/api/sessions/${cont.body.session.id}`,
      { method: 'PATCH', body: JSON.stringify({ title: '已重命名会话' }) },
    );
    assert.equal(renamed.body.session.title, '已重命名会话');

    const forked = await rt.api<{
      session: { id: string; parentSessionId: string };
    }>(`/api/sessions/${cont.body.session.id}/fork`, {
      method: 'POST',
      body: JSON.stringify({}),
    });
    assert.equal(forked.status, 201);
    assert.equal(forked.body.session.parentSessionId, cont.body.session.id);

    const del = await rt.api(`/api/sessions/${forked.body.session.id}`, {
      method: 'DELETE',
    });
    assert.equal(del.status, 204);
  },
);

void test(
  'workspace tool approval allow, deny, and abort while waiting',
  timeout,
  async (t) => {
    const model = await startFakeModelServer(t, async (res, n) => {
      if (n === 1) {
        streamFakeToolCall(
          res,
          'write',
          { path: 'a.txt', content: 'ok' },
          'c-1',
        );
      } else if (n === 2) {
        streamFakeToolCall(
          res,
          'write',
          { path: 'b.txt', content: 'denied' },
          'c-2',
        );
      } else if (n === 3) {
        await streamFakeText(res, ['已处理完成。']);
      } else {
        streamFakeToolCall(
          res,
          'write',
          { path: 'c.txt', content: 'aborted' },
          'c-3',
        );
      }
    });

    const rt = await createTestRuntime(t);
    await registerFakeProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const wsCreate = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      { method: 'POST', body: JSON.stringify({ path: rt.workspaceDir }) },
    );
    const submit = await rt.api<{ session: { id: string } }>(
      '/api/sessions/submit',
      {
        method: 'POST',
        body: JSON.stringify({
          text: '请写文件',
          workspaceId: wsCreate.body.workspace.id,
          modelProvider: 'fake-provider',
          modelId: 'fake-text',
        }),
      },
    );
    const sid = submit.body.session.id;

    const req1 = await ws.waitFor(
      (e) => e.type === 'approval.requested' && e.approval.toolCallId === 'c-1',
    );
    assert.equal(req1.type, 'approval.requested');
    assert.equal(existsSync(join(rt.workspaceDir, 'a.txt')), false);
    await rt.api(`/api/sessions/${sid}/approvals/${req1.approval.approvalId}`, {
      method: 'POST',
      body: JSON.stringify({ decision: 'allow' }),
    });

    const req2 = await ws.waitFor(
      (e) => e.type === 'approval.requested' && e.approval.toolCallId === 'c-2',
    );
    assert.equal(req2.type, 'approval.requested');
    assert.equal(await readFile(join(rt.workspaceDir, 'a.txt'), 'utf8'), 'ok');
    await rt.api(`/api/sessions/${sid}/approvals/${req2.approval.approvalId}`, {
      method: 'POST',
      body: JSON.stringify({ decision: 'deny', reason: '不允许写入 b.txt' }),
    });

    await ws.waitFor(
      (e) =>
        e.type === 'session.status' &&
        e.sessionId === sid &&
        e.status === 'completed',
    );
    assert.equal(existsSync(join(rt.workspaceDir, 'b.txt')), false);
    assert.ok(model.requests[2].includes('不允许写入 b.txt'));

    await rt.api(`/api/sessions/${sid}/messages`, {
      method: 'POST',
      body: JSON.stringify({ text: '再写 c.txt' }),
    });
    await ws.waitFor(
      (e) => e.type === 'approval.requested' && e.approval.toolCallId === 'c-3',
    );
    await rt.api(`/api/sessions/${sid}/stop`, { method: 'POST' });
    await ws.waitFor(
      (e) =>
        e.type === 'session.status' &&
        e.sessionId === sid &&
        e.status === 'stopped',
    );
    assert.equal(existsSync(join(rt.workspaceDir, 'c.txt')), false);
  },
);

void test(
  'concurrent sessions isolate abort and missing workspace stays readable',
  timeout,
  async (t) => {
    const heldB = Promise.withResolvers<import('node:http').ServerResponse>();
    const model = await startFakeModelServer(t, (res, n) => {
      res.writeHead(200, { 'Content-Type': 'text/event-stream' });
      writeSseChunk(res, { role: 'assistant' });
      writeSseChunk(res, { content: n === 1 ? '流A' : '流B' });
      if (n === 2) heldB.resolve(res);
    });
    const rt = await createTestRuntime(t);
    await registerFakeProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const wsCreate = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      { method: 'POST', body: JSON.stringify({ path: rt.workspaceDir }) },
    );
    const wsId = wsCreate.body.workspace.id;

    const sA = (
      await rt.api<{ session: { id: string } }>('/api/sessions/submit', {
        method: 'POST',
        body: JSON.stringify({
          text: 'A',
          workspaceId: wsId,
          modelProvider: 'fake-provider',
          modelId: 'fake-text',
        }),
      })
    ).body.session.id;

    const sB = (
      await rt.api<{ session: { id: string } }>('/api/sessions/submit', {
        method: 'POST',
        body: JSON.stringify({
          text: 'B',
          modelProvider: 'fake-provider',
          modelId: 'fake-text',
        }),
      })
    ).body.session.id;

    await ws.waitFor((e) => e.type === 'message.delta' && e.sessionId === sB);
    await rt.api(`/api/sessions/${sA}/stop`, { method: 'POST' });
    await ws.waitFor(
      (e) =>
        e.type === 'session.status' &&
        e.sessionId === sA &&
        e.status === 'stopped',
    );

    const resB = await heldB.promise;
    writeSseChunk(resB, {}, 'stop');
    resB.end('data: [DONE]\n\n');
    await ws.waitFor(
      (e) =>
        e.type === 'session.status' &&
        e.sessionId === sB &&
        e.status === 'completed',
    );

    await rt.server.coordinator.disposeAll();
    await rename(rt.workspaceDir, join(rt.root, 'workspace-moved'));

    const detail = await rt.api<{
      session: { workspaceMissing: boolean };
      messages: Array<{ text: string }>;
    }>(`/api/sessions/${sA}`);
    assert.equal(detail.body.session.workspaceMissing, true);
    assert.ok(detail.body.messages.some((m) => m.text === 'A'));

    const replacement = join(rt.root, 'replacement');
    await mkdir(replacement);
    await writeFile(join(replacement, 'AGENTS.md'), '# test');
    const wsNew = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      { method: 'POST', body: JSON.stringify({ path: replacement }) },
    );
    const recovered = await rt.api<{
      session: { id: string; workspaceId: string };
    }>(`/api/sessions/${sA}/continue-in-workspace`, {
      method: 'POST',
      body: JSON.stringify({ workspaceId: wsNew.body.workspace.id }),
    });
    assert.equal(recovered.status, 201);
    assert.equal(recovered.body.session.workspaceId, wsNew.body.workspace.id);
  },
);
