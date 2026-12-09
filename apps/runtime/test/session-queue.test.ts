import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import type { SessionDetailDto } from '../src/agent/session-types.js';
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
  waitCompleted,
} from './policy-helpers.js';

const timeout = { timeout: 25_000 };

async function queueFixture(t: Parameters<typeof createTestRuntime>[0]) {
  const model = await startFakeModelServer(t, async (res, n) => {
    if (n === 1) {
      streamFakeToolCall(
        res,
        'write',
        { path: 'queue.txt', content: 'approved' },
        'queue-tool',
      );
    } else {
      await streamFakeText(res, ['完成']);
    }
  });
  const rt = await createTestRuntime(t);
  await registerProvider(rt, model.baseUrl);
  const ws = await connectTestWs(rt.wsUrl, rt.token);
  t.after(() => ws.close());
  const workspace = await rt.api<{ workspace: { id: string } }>(
    '/api/workspaces',
    {
      method: 'POST',
      body: JSON.stringify({ path: rt.workspaceDir }),
    },
  );
  const attachmentText = '首条消息附件';
  const submitted = await rt.api<SessionDetailDto>('/api/sessions/submit', {
    method: 'POST',
    body: JSON.stringify({
      text: '起始任务',
      workspaceId: workspace.body.workspace.id,
      modelProvider: 'fake-provider',
      modelId: 'fake-text',
      approvalPolicy: 'always',
      attachments: [
        {
          name: 'notes.txt',
          kind: 'text',
          mimeType: 'text/plain',
          textContent: attachmentText,
          size: Buffer.byteLength(attachmentText),
        },
      ],
    }),
  });
  assert.equal(submitted.status, 201);
  const sid = submitted.body.session.id;
  await ws.waitFor(
    (event) =>
      event.type === 'approval.requested' &&
      event.approval.sessionId === sid &&
      event.approval.toolCallId === 'queue-tool',
  );
  const path = '/api/sessions/' + sid;
  const queue = (mode: string, text: string) =>
    rt.api<{ disposition: string }>(path + '/queue', {
      method: 'POST',
      body: JSON.stringify({ mode, text }),
    });
  const detail = async () => (await rt.api<SessionDetailDto>(path)).body;
  return { model, rt, ws, sid, path, queue, detail };
}

void test(
  'Pi drains steering before follow-up without bypassing approval or copying first input metadata',
  timeout,
  async (t) => {
    const { model, rt, ws, sid, queue, detail } = await queueFixture(t);
    assert.equal((await queue('steer', '/skill:test')).status, 400);
    assert.equal((await queue('followUp', '  ')).status, 400);
    assert.equal((await queue('unknown', 'message')).status, 400);
    const follow = await queue('followUp', '后续消息');
    assert.equal(follow.status, 202);
    assert.equal(follow.body.disposition, 'queued');
    const steer = await queue('steer', '执行中引导');
    assert.equal(steer.status, 202);
    assert.equal(steer.body.disposition, 'queued');
    assert.deepEqual((await detail()).queue, {
      steering: ['执行中引导'],
      followUp: ['后续消息'],
      returned: [],
    });
    await ws.waitFor(
      (event) =>
        event.type === 'session.queue' &&
        event.sessionId === sid &&
        event.queue.steering.includes('执行中引导') &&
        event.queue.followUp.includes('后续消息'),
    );
    assert.equal(model.requests.length, 1);
    assert.equal(existsSync(join(rt.workspaceDir, 'queue.txt')), false);
    assert.equal(
      (await detail()).messages.filter((m) => m.role === 'user').length,
      1,
    );
    await decideApproval(rt, ws, sid, 'queue-tool', 'allow');
    await waitCompleted(ws, sid);
    assert.equal(
      await readFile(join(rt.workspaceDir, 'queue.txt'), 'utf8'),
      'approved',
    );
    assert.equal(model.requests.length, 3);
    assert.ok(model.requests[1].includes('执行中引导'));
    assert.ok(!model.requests[1].includes('后续消息'));
    assert.ok(model.requests[2].includes('后续消息'));
    const completed = await detail();
    const users = completed.messages.filter((m) => m.role === 'user');
    assert.deepEqual(
      users.map((m) => m.displayText ?? m.text),
      ['起始任务', '执行中引导', '后续消息'],
    );
    assert.equal(users[0].attachments?.[0]?.name, 'notes.txt');
    assert.ok(!users[1].attachments?.length);
    assert.ok(!users[2].attachments?.length);
    assert.deepEqual(completed.queue, {
      steering: [],
      followUp: [],
      returned: [],
    });
    assert.equal((await queue('steer', '已结束')).status, 409);
  },
);

void test(
  'stop returns only pending SDK queue text for explicit recovery, without executing it',
  timeout,
  async (t) => {
    const { model, rt, ws, sid, path, queue, detail } = await queueFixture(t);
    assert.equal((await queue('followUp', '待发送')).status, 202);
    assert.equal((await queue('steer', '待引导')).status, 202);
    assert.equal(
      (await rt.api(path + '/stop', { method: 'POST' })).status,
      200,
    );
    await waitCompleted(ws, sid, 'stopped');
    assert.equal(model.requests.length, 1);
    assert.equal(existsSync(join(rt.workspaceDir, 'queue.txt')), false);
    assert.deepEqual((await detail()).queue, {
      steering: [],
      followUp: [],
      returned: ['待引导', '待发送'],
    });
    const recovered = await rt.api<{ messages: string[] }>(
      path + '/queue/retrieve',
      { method: 'POST' },
    );
    assert.deepEqual(recovered.body.messages, ['待引导', '待发送']);
    assert.deepEqual((await detail()).queue, {
      steering: [],
      followUp: [],
      returned: [],
    });
    assert.deepEqual(
      (
        await rt.api<{ messages: string[] }>(path + '/queue/retrieve', {
          method: 'POST',
        })
      ).body.messages,
      [],
    );
    assert.equal(
      (await detail()).messages.filter((m) => m.role === 'user').length,
      1,
    );
  },
);
