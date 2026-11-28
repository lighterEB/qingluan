import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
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

async function registerProvider(
  rt: Awaited<ReturnType<typeof createTestRuntime>>,
  baseUrl: string,
): Promise<void> {
  const response = await rt.api('/api/providers', {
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
  assert.equal(response.status, 201);
}

async function submitSession(
  rt: Awaited<ReturnType<typeof createTestRuntime>>,
  options: { text: string; approvalPolicy?: string; workspaceId?: string },
) {
  return rt.api<{
    session: {
      id: string;
      cwd: string;
      approvalPolicy: string | null;
      workspaceId: string | null;
    };
    messages: Array<{ id: string; role: string; text: string }>;
  }>('/api/sessions/submit', {
    method: 'POST',
    body: JSON.stringify({
      ...options,
      modelProvider: 'fake-provider',
      modelId: 'fake-text',
    }),
  });
}

async function decideApproval(
  rt: Awaited<ReturnType<typeof createTestRuntime>>,
  ws: Awaited<ReturnType<typeof connectTestWs>>,
  sessionId: string,
  toolCallId: string,
  decision: 'allow' | 'deny',
): Promise<void> {
  const requested = await ws.waitFor(
    (event) =>
      event.type === 'approval.requested' &&
      event.approval.toolCallId === toolCallId,
  );
  if (requested.type !== 'approval.requested') {
    throw new Error('审批事件类型不匹配');
  }
  await rt.api(
    `/api/sessions/${sessionId}/approvals/${requested.approval.approvalId}`,
    { method: 'POST', body: JSON.stringify({ decision }) },
  );
}

async function assertProjectedHistoryAndFork(
  rt: Awaited<ReturnType<typeof createTestRuntime>>,
  sessionId: string,
  liveMessageIds: string[],
): Promise<string[]> {
  const detail = await rt.api<{
    messages: Array<{ id: string; role: string; text: string }>;
  }>(`/api/sessions/${sessionId}`);
  for (const id of liveMessageIds) {
    assert.ok(detail.body.messages.some((entry) => entry.id === id));
  }

  await rt.api(`/api/sessions/${sessionId}`, {
    method: 'PATCH',
    body: JSON.stringify({ approvalPolicy: 'disabled' }),
  });
  const reopened = await rt.api<{
    messages: Array<{ id: string; role: string; text: string }>;
  }>(`/api/sessions/${sessionId}`);
  assert.deepEqual(
    reopened.body.messages.map((message) => message.id),
    detail.body.messages.map((message) => message.id),
  );
  const assistantId = reopened.body.messages.find(
    (message) => message.role === 'assistant',
  )?.id;
  assert.ok(assistantId);
  const fork = await rt.api(`/api/sessions/${sessionId}/fork`, {
    method: 'POST',
    body: JSON.stringify({ entryId: assistantId }),
  });
  assert.equal(fork.status, 201);
  return reopened.body.messages.map((message) => message.id);
}

void test(
  'free chat always asks for tools and stream message IDs match session history',
  timeout,
  async (t) => {
    const model = await startFakeModelServer(t, async (response, requestNo) => {
      if (requestNo === 1 || requestNo === 3) {
        streamFakeToolCall(
          response,
          'write',
          {
            path: requestNo === 1 ? 'approved.txt' : 'denied.txt',
            content: 'free chat write',
          },
          `free-${requestNo}`,
        );
      } else {
        await streamFakeText(response, [`第${requestNo}轮完成。`]);
      }
    });
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const first = await submitSession(rt, { text: '请创建文件' });
    assert.equal(first.body.session.approvalPolicy, 'always');
    assert.equal(first.body.session.workspaceId, null);
    assert.equal(
      existsSync(join(first.body.session.cwd, 'approved.txt')),
      false,
    );
    await decideApproval(rt, ws, first.body.session.id, 'free-1', 'allow');
    const firstTool = await ws.waitFor(
      (event) => event.type === 'tool.start' && event.toolCall.id === 'free-1',
    );
    if (firstTool.type !== 'tool.start') {
      throw new Error('工具事件类型不匹配');
    }
    const firstMessage = ws.events.find(
      (event) =>
        event.type === 'message.complete' &&
        event.message.id === firstTool.messageId,
    );
    assert.ok(firstMessage?.type === 'message.complete');
    assert.equal(firstMessage.message.toolCalls?.[0]?.status, 'running');
    await ws.waitFor(
      (event) =>
        event.type === 'session.status' &&
        event.sessionId === first.body.session.id &&
        event.status === 'completed',
    );
    assert.equal(
      await readFile(join(first.body.session.cwd, 'approved.txt'), 'utf8'),
      'free chat write',
    );

    const second = await submitSession(rt, { text: '请拒绝这个文件' });
    await decideApproval(rt, ws, second.body.session.id, 'free-3', 'deny');
    await ws.waitFor(
      (event) =>
        event.type === 'session.status' &&
        event.sessionId === second.body.session.id &&
        event.status === 'completed',
    );
    assert.equal(
      existsSync(join(second.body.session.cwd, 'denied.txt')),
      false,
    );

    const firstLiveMessages = ws.events.filter(
      (event) =>
        (event.type === 'message.start' || event.type === 'message.complete') &&
        event.sessionId === first.body.session.id,
    );
    const liveMessageIds = firstLiveMessages.flatMap((event) =>
      event.type === 'message.complete' ? [event.message.id] : [],
    );
    const priorMessageIds = new Set(
      await assertProjectedHistoryAndFork(
        rt,
        first.body.session.id,
        liveMessageIds,
      ),
    );
    await rt.api(`/api/sessions/${first.body.session.id}/messages`, {
      method: 'POST',
      body: JSON.stringify({ text: '继续对话', approvalPolicy: 'always' }),
    });
    const nextUser = await ws.waitFor(
      (event) =>
        event.type === 'message.start' &&
        event.sessionId === first.body.session.id &&
        event.message.role === 'user' &&
        event.message.text === '继续对话',
    );
    if (nextUser.type !== 'message.start') {
      throw new Error('消息事件类型不匹配');
    }
    assert.equal(priorMessageIds.has(nextUser.message.id), false);
  },
);

void test(
  'always approves read while high-risk policy allows it automatically',
  timeout,
  async (t) => {
    const model = await startFakeModelServer(t, async (response, requestNo) => {
      if (requestNo === 1 || requestNo === 3) {
        streamFakeToolCall(
          response,
          'read',
          { path: 'source.txt' },
          `read-${requestNo}`,
        );
      } else {
        await streamFakeText(response, ['读完了。']);
      }
    });
    const rt = await createTestRuntime(t);
    await mkdir(join(rt.dataDir, 'free-chat'), { recursive: true });
    await writeFile(join(rt.dataDir, 'free-chat', 'source.txt'), '可读取');
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const always = await submitSession(rt, { text: '读取文件' });
    const approval = await ws.waitFor(
      (event) =>
        event.type === 'approval.requested' &&
        event.approval.toolCallId === 'read-1',
    );
    if (approval.type !== 'approval.requested') {
      throw new Error('审批事件类型不匹配');
    }
    await rt.api(
      `/api/sessions/${always.body.session.id}/approvals/${approval.approval.approvalId}`,
      { method: 'POST', body: JSON.stringify({ decision: 'allow' }) },
    );
    await ws.waitFor(
      (event) =>
        event.type === 'session.status' &&
        event.sessionId === always.body.session.id &&
        event.status === 'completed',
    );

    const highRisk = await submitSession(rt, {
      text: '自动读取文件',
      approvalPolicy: 'high_risk',
    });
    await ws.waitFor(
      (event) =>
        event.type === 'session.status' &&
        event.sessionId === highRisk.body.session.id &&
        event.status === 'completed',
    );
    assert.equal(highRisk.body.session.approvalPolicy, 'high_risk');
    assert.equal(
      ws.events.some(
        (event) =>
          event.type === 'approval.requested' &&
          event.approval.sessionId === highRisk.body.session.id,
      ),
      false,
    );
    assert.ok(
      ws.events.some(
        (event) =>
          event.type === 'tool.end' &&
          event.toolCallId === 'read-3' &&
          event.output.includes('可读取'),
      ),
    );
  },
);

void test(
  'disabled policy removes tools, replaces the coding prompt and follows global policy on null',
  timeout,
  async (t) => {
    const model = await startFakeModelServer(t, async (response, requestNo) =>
      streamFakeText(response, [`第${requestNo}轮完成。`]),
    );
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const settings = await rt.api<{ settings: { approvalPolicy: string } }>(
      '/api/settings',
    );
    assert.equal(settings.body.settings.approvalPolicy, 'always');
    const invalid = await rt.api('/api/settings', {
      method: 'PATCH',
      body: JSON.stringify({ approvalPolicy: 'sometimes' }),
    });
    assert.equal(invalid.status, 400);

    const disabled = await submitSession(rt, {
      text: '纯文本对话',
      approvalPolicy: 'disabled',
    });
    await ws.waitFor(
      (event) =>
        event.type === 'session.status' &&
        event.sessionId === disabled.body.session.id &&
        event.status === 'completed',
    );
    const context = await rt.api<{
      context: { availableTools: Array<{ name: string }> };
    }>(`/api/sessions/${disabled.body.session.id}/context`);
    assert.deepEqual(context.body.context.availableTools, []);
    const request = JSON.parse(model.requests[0]) as {
      tools?: unknown[];
      messages: Array<{ role: string; content: string }>;
    };
    const systemPrompt = request.messages
      .filter((message) => message.role === 'system')
      .map((message) => message.content)
      .join('\n');
    assert.match(systemPrompt, /已禁用本地文件读写/u);
    assert.match(systemPrompt, /严禁输出或伪造/u);
    assert.doesNotMatch(
      systemPrompt,
      /You are a coding assistant running inside pi/u,
    );
    assert.equal(request.tools?.length ?? 0, 0);

    await rt.api('/api/settings', {
      method: 'PATCH',
      body: JSON.stringify({ approvalPolicy: 'high_risk' }),
    });
    await rt.api(`/api/sessions/${disabled.body.session.id}/messages`, {
      method: 'POST',
      body: JSON.stringify({ text: '沿用会话策略' }),
    });
    await ws.waitFor(
      (event) =>
        event.type === 'message.complete' &&
        event.sessionId === disabled.body.session.id &&
        event.message.text === '第2轮完成。',
    );
    const preserved = await rt.api<{
      session: { approvalPolicy: string | null };
    }>(`/api/sessions/${disabled.body.session.id}`);
    assert.equal(preserved.body.session.approvalPolicy, 'disabled');
    const stillDisabled = await rt.api<{
      context: { availableTools: Array<{ name: string }> };
    }>(`/api/sessions/${disabled.body.session.id}/context`);
    assert.deepEqual(stillDisabled.body.context.availableTools, []);

    await rt.api(`/api/sessions/${disabled.body.session.id}/messages`, {
      method: 'POST',
      body: JSON.stringify({ text: '跟随全局策略', approvalPolicy: null }),
    });
    await ws.waitFor(
      (event) =>
        event.type === 'message.complete' &&
        event.sessionId === disabled.body.session.id &&
        event.message.text === '第3轮完成。',
    );
    const followsGlobal = await rt.api<{
      session: { approvalPolicy: string | null };
    }>(`/api/sessions/${disabled.body.session.id}`);
    assert.equal(followsGlobal.body.session.approvalPolicy, null);
    const enabledContext = await rt.api<{
      context: { availableTools: Array<{ name: string }> };
    }>(`/api/sessions/${disabled.body.session.id}/context`);
    assert.deepEqual(
      enabledContext.body.context.availableTools
        .map((tool) => tool.name)
        .sort(),
      ['bash', 'edit', 'read', 'write'],
    );
  },
);

void test(
  'PATCH toggles tool loadout only while the session is idle',
  timeout,
  async (t) => {
    const held = Promise.withResolvers<import('node:http').ServerResponse>();
    const model = await startFakeModelServer(t, (response) => {
      response.writeHead(200, { 'Content-Type': 'text/event-stream' });
      writeSseChunk(response, { role: 'assistant' });
      held.resolve(response);
    });
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const submit = await submitSession(rt, { text: '执行中切换权限' });
    await ws.waitFor(
      (event) =>
        event.type === 'session.status' &&
        event.sessionId === submit.body.session.id &&
        event.status === 'running',
    );
    const busyPatch = await rt.api(`/api/sessions/${submit.body.session.id}`, {
      method: 'PATCH',
      body: JSON.stringify({ approvalPolicy: 'disabled' }),
    });
    assert.equal(busyPatch.status, 409);

    const response = await held.promise;
    writeSseChunk(response, { content: '完成。' });
    writeSseChunk(response, {}, 'stop');
    response.end('data: [DONE]\n\n');
    await ws.waitFor(
      (event) =>
        event.type === 'session.status' &&
        event.sessionId === submit.body.session.id &&
        event.status === 'completed',
    );

    const disabled = await rt.api<{ session: { approvalPolicy: string } }>(
      `/api/sessions/${submit.body.session.id}`,
      {
        method: 'PATCH',
        body: JSON.stringify({ approvalPolicy: 'disabled' }),
      },
    );
    assert.equal(disabled.body.session.approvalPolicy, 'disabled');
    const context = await rt.api<{
      context: { availableTools: Array<{ name: string }> };
    }>(`/api/sessions/${submit.body.session.id}/context`);
    assert.deepEqual(context.body.context.availableTools, []);

    const highRisk = await rt.api<{ session: { approvalPolicy: string } }>(
      `/api/sessions/${submit.body.session.id}`,
      {
        method: 'PATCH',
        body: JSON.stringify({ approvalPolicy: 'high_risk' }),
      },
    );
    assert.equal(highRisk.body.session.approvalPolicy, 'high_risk');
    const enabledContext = await rt.api<{
      context: { availableTools: Array<{ name: string }> };
    }>(`/api/sessions/${submit.body.session.id}/context`);
    assert.deepEqual(
      enabledContext.body.context.availableTools
        .map((tool) => tool.name)
        .sort(),
      ['bash', 'edit', 'read', 'write'],
    );
  },
);
