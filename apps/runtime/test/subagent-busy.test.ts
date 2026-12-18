import assert from 'node:assert/strict';
import { setTimeout as delay } from 'node:timers/promises';
import { test } from 'node:test';

import {
  connectTestWs,
  createTestRuntime,
  startFakeModelServer,
  streamFakeText,
} from './helpers.js';
import {
  registerProvider,
  submitSession,
  waitCompleted,
} from './policy-helpers.js';

const timeout = { timeout: 25_000 };

type Runtime = Awaited<ReturnType<typeof createTestRuntime>>;

async function assertBusyConflicts(
  rt: Runtime,
  sid: string,
  workspaceId: string,
): Promise<void> {
  const diagnostics = await rt.api<{
    diagnostics: { activeTasks: number };
  }>('/api/diagnostics');
  assert.ok(
    diagnostics.body.diagnostics.activeTasks >= 1,
    `activeTasks=${diagnostics.body.diagnostics.activeTasks}`,
  );
  const rename = await rt.api<{ error?: string }>(`/api/sessions/${sid}`, {
    method: 'PATCH',
    body: JSON.stringify({ title: '任务期间不应改名' }),
  });
  assert.equal(rename.status, 409);
  assert.equal(rename.body.error, 'session_busy');
  const archive = await rt.api<{ error?: string }>(`/api/sessions/${sid}`, {
    method: 'PATCH',
    body: JSON.stringify({ archived: true }),
  });
  assert.equal(archive.status, 409);
  const send = await rt.api<{ error?: string }>(
    `/api/sessions/${sid}/messages`,
    {
      method: 'POST',
      body: JSON.stringify({ text: '子代理期间不应接受新消息' }),
    },
  );
  assert.equal(send.status, 409);
  assert.equal(send.body.error, 'session_busy');
  const trust = await rt.api<{ error?: string }>(
    `/api/workspaces/${workspaceId}/trust`,
    {
      method: 'PUT',
      body: JSON.stringify({ decision: 'reset' }),
    },
  );
  assert.equal(trust.status, 409);
  assert.equal(trust.body.error, 'workspace_busy');
  const provider = await rt.api<{ error?: string }>(
    '/api/providers/fake-provider',
    {
      method: 'PATCH',
      body: JSON.stringify({ name: '不应更新' }),
    },
  );
  assert.equal(provider.status, 409);
  assert.equal(provider.body.error, 'provider_busy');
  const reload = await rt.api<{
    reloaded: boolean;
    reason?: string;
    activeTasks: number;
  }>('/api/resources/reload', { method: 'POST' });
  assert.equal(reload.body.reloaded, false);
  assert.equal(reload.body.reason, 'busy');
  assert.ok(reload.body.activeTasks >= 1);
  const removed = await rt.api<{ error?: string }>(`/api/sessions/${sid}`, {
    method: 'DELETE',
  });
  assert.equal(removed.status, 409);
  assert.equal(removed.body.error, 'session_busy');
}

async function assertSettledRecovery(
  rt: Runtime,
  sid: string,
  workspaceId: string,
): Promise<void> {
  const diagnostics = await rt.api<{
    diagnostics: { activeTasks: number };
  }>('/api/diagnostics');
  assert.equal(diagnostics.body.diagnostics.activeTasks, 0);
  const renamed = await rt.api<{ session: { title: string } }>(
    `/api/sessions/${sid}`,
    {
      method: 'PATCH',
      body: JSON.stringify({ title: '任务结束可改名' }),
    },
  );
  assert.equal(renamed.status, 200);
  const trusted = await rt.api(`/api/workspaces/${workspaceId}/trust`, {
    method: 'PUT',
    body: JSON.stringify({ decision: 'reset' }),
  });
  assert.equal(trusted.status, 200);
  const updatedProvider = await rt.api('/api/providers/fake-provider', {
    method: 'PATCH',
    body: JSON.stringify({ name: 'Fake Provider' }),
  });
  assert.equal(updatedProvider.status, 200);
  const removed = await rt.api(`/api/sessions/${sid}`, { method: 'DELETE' });
  assert.equal(removed.status, 204);
}

void test(
  'CR-018 standalone subagent marks session, workspace, provider, and active tasks busy until settled',
  timeout,
  async (t) => {
    let releaseSubagent: (() => void) | undefined;
    let markStarted: (() => void) | undefined;
    const started = new Promise<void>((resolve) => {
      markStarted = resolve;
    });
    const model = await startFakeModelServer(t, async (res, _n, body) => {
      if (body.includes('BUSY_SUBAGENT_MARKER')) {
        markStarted?.();
        await new Promise<void>((resolve) => {
          releaseSubagent = resolve;
        });
        await streamFakeText(res, ['慢子代理完成']);
        return;
      }
      await streamFakeText(res, ['父回复']);
    });
    t.after(() => {
      releaseSubagent?.();
    });
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const workspace = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      {
        method: 'POST',
        body: JSON.stringify({ path: rt.workspaceDir, name: '忙碌测试工作区' }),
      },
    );
    assert.equal(workspace.status, 201);
    const workspaceId = workspace.body.workspace.id;
    const parent = await submitSession(rt, {
      text: '父会话',
      workspaceId,
      approvalPolicy: 'full_access',
    });
    const sid = parent.body.session.id;
    await waitCompleted(ws, sid);

    const role = await rt.api<{ assistant: { id: string } }>(
      '/api/assistants',
      {
        method: 'POST',
        body: JSON.stringify({
          name: '忙碌测试角色',
          modelProvider: 'fake-provider',
          modelId: 'fake-text',
        }),
      },
    );
    assert.equal(role.status, 201);
    const roleId = role.body.assistant.id;

    const subagentPromise = rt.api<{
      run: { status: string };
    }>(`/api/sessions/${sid}/subagents`, {
      method: 'POST',
      body: JSON.stringify({
        roleId,
        task: 'BUSY_SUBAGENT_MARKER',
      }),
    });
    await started;
    await delay(50);

    try {
      await assertBusyConflicts(rt, sid, workspaceId);
    } finally {
      releaseSubagent?.();
      await subagentPromise.catch(() => undefined);
    }
    const completed = await subagentPromise;
    assert.equal(completed.status, 200);
    assert.equal(completed.body.run.status, 'completed');

    await assertSettledRecovery(rt, sid, workspaceId);
  },
);
