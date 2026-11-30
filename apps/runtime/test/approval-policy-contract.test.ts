import assert from 'node:assert/strict';
import { writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import {
  connectTestWs,
  createTestRuntime,
  startFakeModelServer,
  streamFakeText,
  streamFakeToolCall,
} from './helpers.js';
import {
  decideApproval,
  registerProvider,
  submitSession,
  waitCompleted,
} from './policy-helpers.js';

void test('API rejects legacy policies and global full access without mutating settings', async (t) => {
  const rt = await createTestRuntime(t);
  const model = await startFakeModelServer(t);
  await registerProvider(rt, model.baseUrl);
  const ws = await connectTestWs(rt.wsUrl, rt.token);
  t.after(() => ws.close());
  const created = await submitSession(rt, { text: '创建会话' });
  await waitCompleted(ws, created.body.session.id);
  for (const approvalPolicy of ['disabled', 'full_access', 'invalid']) {
    const result = await rt.api<{ error: string }>('/api/settings', {
      method: 'PATCH',
      body: JSON.stringify({ approvalPolicy, defaultThinkingLevel: 'off' }),
    });
    assert.equal(result.status, 400);
    assert.equal(result.body.error, 'invalid_policy');
  }
  const settings = await rt.api<{
    settings: { approvalPolicy: string; defaultThinkingLevel: string };
  }>('/api/settings');
  assert.equal(settings.body.settings.approvalPolicy, 'always');
  assert.equal(settings.body.settings.defaultThinkingLevel, 'medium');
  for (const [path, method, body] of [
    [
      '/api/sessions/submit',
      'POST',
      { text: '旧策略', approvalPolicy: 'disabled' },
    ],
    [
      `/api/sessions/${created.body.session.id}`,
      'PATCH',
      { approvalPolicy: 'disabled' },
    ],
    [
      `/api/sessions/${created.body.session.id}/messages`,
      'POST',
      { text: '旧策略', approvalPolicy: 'disabled' },
    ],
  ] as const) {
    const result = await rt.api<{ error: string }>(path, {
      method,
      body: JSON.stringify(body),
    });
    assert.equal(result.status, 400);
    assert.equal(result.body.error, 'invalid_policy');
  }
  const accepted = await rt.api(
    `/api/sessions/${created.body.session.id}/messages`,
    {
      method: 'POST',
      body: JSON.stringify({
        text: '本轮全部允许',
        approvalPolicy: 'full_access',
      }),
    },
  );
  assert.equal(accepted.status, 202);
  const detail = await rt.api<{ session: { approvalPolicy: string } }>(
    `/api/sessions/${created.body.session.id}`,
  );
  assert.equal(detail.body.session.approvalPolicy, 'full_access');
});

void test(
  'busy permission changes are rejected and null policy is snapshotted per round',
  { timeout: 25_000 },
  async (t) => {
    const model = await startFakeModelServer(t, async (res, n) => {
      if ([2, 3, 5].includes(n))
        streamFakeToolCall(
          res,
          'read',
          { path: 'source.txt' },
          `snapshot-${n}`,
        );
      else await streamFakeText(res, [`完成${n}`]);
    });
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());
    const created = await submitSession(rt, { text: '创建会话' });
    const sid = created.body.session.id;
    await waitCompleted(ws, sid);
    await writeFile(join(created.body.session.cwd, 'source.txt'), 'source');
    await rt.api(`/api/sessions/${sid}/messages`, {
      method: 'POST',
      body: JSON.stringify({ text: '按全局权限读取', approvalPolicy: null }),
    });
    await ws.waitFor(
      (e) =>
        e.type === 'approval.requested' &&
        e.approval.toolCallId === 'snapshot-2',
    );
    for (const [path, method, body] of [
      [`/api/sessions/${sid}`, 'PATCH', { approvalPolicy: 'full_access' }],
      [
        `/api/sessions/${sid}/messages`,
        'POST',
        { text: '运行中提权', approvalPolicy: 'full_access' },
      ],
    ] as const) {
      const rejected = await rt.api<{ error: string }>(path, {
        method,
        body: JSON.stringify(body),
      });
      assert.equal(rejected.status, 409);
      assert.equal(rejected.body.error, 'session_busy');
    }
    await rt.api('/api/settings', {
      method: 'PATCH',
      body: JSON.stringify({ approvalPolicy: 'high_risk' }),
    });
    await decideApproval(rt, ws, sid, 'snapshot-2', 'allow');
    // The next tool in this same round must still ask, despite the new global policy.
    await decideApproval(rt, ws, sid, 'snapshot-3', 'allow');
    await ws.waitFor(
      (e) =>
        e.type === 'message.complete' &&
        e.sessionId === sid &&
        e.message.text === '完成4',
    );
    const detail = await rt.api<{ session: { approvalPolicy: string | null } }>(
      `/api/sessions/${sid}`,
    );
    assert.equal(detail.body.session.approvalPolicy, null);
    await rt.api(`/api/sessions/${sid}/messages`, {
      method: 'POST',
      body: JSON.stringify({ text: '下一轮自动读取' }),
    });
    await ws.waitFor(
      (e) =>
        e.type === 'message.complete' &&
        e.sessionId === sid &&
        e.message.text === '完成6',
    );
    assert.equal(
      ws.events.some(
        (e) =>
          e.type === 'approval.requested' &&
          e.approval.toolCallId === 'snapshot-5',
      ),
      false,
    );
  },
);
