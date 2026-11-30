import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
import { mkdir, writeFile } from 'node:fs/promises';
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
  registerProvider,
  submitSession,
  waitCompleted,
} from './policy-helpers.js';

void test('extension denial precedes Qingluan approval and remains effective under full access', async (t) => {
  const rt = await createTestRuntime(t);
  const extensionsDir = join(rt.workspaceDir, '.pi', 'extensions');
  await mkdir(extensionsDir, { recursive: true });
  await writeFile(
    join(extensionsDir, 'deny-write.ts'),
    `export default function (pi) {
      pi.on('tool_call', (event) => {
        if (event.toolName === 'write') return { block: true, reason: 'Extension denied write' };
      });
    }`,
  );
  const workspace = await rt.api<{ workspace: { id: string } }>(
    '/api/workspaces',
    { method: 'POST', body: JSON.stringify({ path: rt.workspaceDir }) },
  );
  const workspaceId = workspace.body.workspace.id;
  const trust = await rt.api(`/api/workspaces/${workspaceId}/trust`, {
    method: 'PUT',
    body: JSON.stringify({ decision: 'trust' }),
  });
  assert.equal(trust.status, 200);
  const model = await startFakeModelServer(t, async (res, n) => {
    if (n % 2 === 1) {
      streamFakeToolCall(
        res,
        'write',
        { path: 'denied.txt', content: 'blocked' },
        `blocked-${n}`,
      );
    } else {
      await streamFakeText(res, ['写入被拒绝。']);
    }
  });
  await registerProvider(rt, model.baseUrl);
  const ws = await connectTestWs(rt.wsUrl, rt.token);
  t.after(() => ws.close());
  for (const approvalPolicy of ['always', 'full_access']) {
    const session = await submitSession(rt, {
      text: '尝试写入',
      workspaceId,
      approvalPolicy,
    });
    assert.equal(session.status, 201);
    await waitCompleted(ws, session.body.session.id);
    assert.equal(existsSync(join(rt.workspaceDir, 'denied.txt')), false);
    assert.equal(
      ws.events.some(
        (e) =>
          e.type === 'approval.requested' &&
          e.approval.sessionId === session.body.session.id,
      ),
      false,
    );
  }
  assert.ok(model.requests[1].includes('Extension denied write'));
  assert.ok(model.requests[3].includes('Extension denied write'));
});
