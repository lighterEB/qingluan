import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
  connectTestWs,
  createTestRuntime,
  startFakeModelServer,
  streamFakeText,
  streamFakeToolCall,
} from './helpers.js';
import { registerProvider, waitCompleted } from './policy-helpers.js';

const timeout = { timeout: 25_000 };

async function submitWithAssistant(
  rt: Awaited<ReturnType<typeof createTestRuntime>>,
  body: Record<string, unknown>,
) {
  return rt.api<{ session: { id: string } }>('/api/sessions/submit', {
    method: 'POST',
    body: JSON.stringify({
      modelProvider: 'fake-provider',
      modelId: 'fake-text',
      ...body,
    }),
  });
}

void test(
  'CR-015 applies assistant allowedTools on main sessions and rebuilds when updated',
  timeout,
  async (t) => {
    const seenTools: string[][] = [];
    const model = await startFakeModelServer(t, async (res, _n, body) => {
      const parsed = JSON.parse(body) as {
        tools?: Array<{ function?: { name?: string } }>;
      };
      seenTools.push(
        (parsed.tools ?? [])
          .map((item) => item.function?.name ?? '')
          .filter(Boolean)
          .sort(),
      );
      await streamFakeText(res, ['已检查工具范围。']);
    });

    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const reviewRes = await submitWithAssistant(rt, {
      text: '只读审查',
      assistantId: 'builtin-reviewer',
      approvalPolicy: 'full_access',
    });
    assert.equal(reviewRes.status, 201);
    const sid = reviewRes.body.session.id;
    await waitCompleted(ws, sid);

    assert.equal(seenTools.length, 1);
    assert.deepEqual(seenTools[0], ['find', 'grep', 'ls', 'read']);

    const ctxRes = await rt.api<{
      context: { availableTools: Array<{ name: string }> };
    }>(`/api/sessions/${sid}/context`);
    assert.equal(ctxRes.status, 200);
    assert.deepEqual(
      ctxRes.body.context.availableTools.map((tool) => tool.name).sort(),
      ['find', 'grep', 'ls', 'read'],
    );

    // Custom assistant with restricted allowedTools -> then expanded to null
    const custom = await rt.api<{ assistant: { id: string } }>(
      '/api/assistants',
      {
        method: 'POST',
        body: JSON.stringify({
          name: '受限主助手',
          allowedTools: ['read'],
        }),
      },
    );
    assert.equal(custom.status, 201);
    const aid = custom.body.assistant.id;

    const customSession = await submitWithAssistant(rt, {
      text: '第一轮仅 read',
      assistantId: aid,
    });
    assert.equal(customSession.status, 201);
    await waitCompleted(ws, customSession.body.session.id);
    assert.deepEqual(seenTools[1], ['read']);

    const patched = await rt.api(`/api/assistants/${aid}`, {
      method: 'PATCH',
      body: JSON.stringify({ allowedTools: null }),
    });
    assert.equal(patched.status, 200);

    const ws2 = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws2.close());
    const followUp = await rt.api(
      `/api/sessions/${customSession.body.session.id}/messages`,
      { method: 'POST', body: JSON.stringify({ text: '第二轮恢复全工具' }) },
    );
    assert.equal(followUp.status, 202);
    await waitCompleted(ws2, customSession.body.session.id);
    assert.ok(seenTools[2]?.includes('bash'));
    assert.ok(seenTools[2]?.includes('write'));
  },
);

void test(
  'CR-034 keeps session status waiting_approval while additional approvals remain pending',
  timeout,
  async (t) => {
    let mainTriggered = false;
    let subTriggered = false;
    const model = await startFakeModelServer(t, async (res, _n, body) => {
      if (body.includes('SUBAGENT_APPROVAL_TASK') && !subTriggered) {
        subTriggered = true;
        streamFakeToolCall(res, 'ls', { path: '.' }, 'call-sub-approval');
        return;
      }
      if (body.includes('MAIN_APPROVAL_TASK') && !mainTriggered) {
        mainTriggered = true;
        streamFakeToolCall(res, 'ls', { path: '.' }, 'call-main-approval');
        return;
      }
      await streamFakeText(res, ['审批完成。']);
    });

    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const submitted = await submitWithAssistant(rt, {
      text: 'MAIN_APPROVAL_TASK',
      assistantId: 'builtin-reviewer',
      approvalPolicy: 'always',
    });
    assert.equal(submitted.status, 201);
    const sid = submitted.body.session.id;

    const mainEv = await ws.waitFor(
      (ev) => ev.type === 'approval.requested' && ev.approval.sessionId === sid,
    );
    assert.equal(mainEv.type, 'approval.requested');

    const subPromise = rt.api<{ run: { status: string } }>(
      `/api/sessions/${sid}/subagents`,
      {
        method: 'POST',
        body: JSON.stringify({
          roleId: 'builtin-reviewer',
          task: 'SUBAGENT_APPROVAL_TASK',
        }),
      },
    );

    const subEv = await ws.waitFor(
      (ev) =>
        ev.type === 'approval.requested' &&
        ev.approval.sessionId === sid &&
        ev.approval.approvalId !== mainEv.approval.approvalId,
    );
    assert.equal(subEv.type, 'approval.requested');

    // Approve main tool call while subagent approval is still pending
    const allowMain = await rt.api(
      `/api/sessions/${sid}/approvals/${mainEv.approval.approvalId}`,
      { method: 'POST', body: JSON.stringify({ decision: 'allow' }) },
    );
    assert.equal(allowMain.status, 200);

    // Must NOT have broadcast session.status = 'running' while subagent approval is still pending
    const prematureRunning = ws.events.some(
      (ev) =>
        ev.type === 'session.status' &&
        ev.sessionId === sid &&
        ev.status === 'running' &&
        ws.events.indexOf(ev) > ws.events.indexOf(subEv),
    );
    assert.equal(
      prematureRunning,
      false,
      '仍有待审批请求时不应将主会话提前切回 running',
    );

    const allowSub = await rt.api(
      `/api/sessions/${sid}/approvals/${subEv.approval.approvalId}`,
      { method: 'POST', body: JSON.stringify({ decision: 'allow' }) },
    );
    assert.equal(allowSub.status, 200);

    const subRes = await subPromise;
    assert.equal(subRes.status, 200);
    assert.equal(subRes.body.run.status, 'completed');
    await waitCompleted(ws, sid);
  },
);
