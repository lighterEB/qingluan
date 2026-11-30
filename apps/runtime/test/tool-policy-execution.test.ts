import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
import { mkdir, readFile, symlink, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import { isHighRiskToolCall } from '../src/agent/tool-risk.js';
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

void test('risk classification only auto-grants ordinary files inside cwd', async (t) => {
  const rt = await createTestRuntime(t);
  const cwd = rt.workspaceDir;
  await writeFile(join(cwd, 'source.txt'), 'source');
  await writeFile(join(cwd, '.env'), 'secret');
  await writeFile(join(rt.root, 'outside.txt'), 'outside');
  await symlink(rt.root, join(cwd, 'escape'), 'dir');
  await symlink(join(rt.root, 'missing'), join(cwd, 'dangling'), 'file');
  for (const name of ['read', 'edit', 'write']) {
    assert.equal(
      await isHighRiskToolCall(name, { path: 'source.txt' }, cwd),
      false,
    );
    for (const path of ['../outside.txt', '.env', 'escape/outside.txt', cwd]) {
      assert.equal(await isHighRiskToolCall(name, { path }, cwd), true, path);
    }
  }
  assert.equal(
    await isHighRiskToolCall('write', { path: 'new/target.txt' }, cwd),
    false,
  );
  assert.equal(
    await isHighRiskToolCall('write', { path: 'escape/new.txt' }, cwd),
    true,
  );
  assert.equal(
    await isHighRiskToolCall('write', { path: 'dangling' }, cwd),
    true,
  );
  for (const name of ['bash', 'powershell', 'custom-tool']) {
    assert.equal(await isHighRiskToolCall(name, {}, cwd), true);
  }
});

void test(
  'high risk auto-executes safe write/edit/read but waits for shell',
  { timeout: 25_000 },
  async (t) => {
    const calls = [
      { name: 'write', input: { path: 'safe.txt', content: 'before' } },
      {
        name: 'edit',
        input: { path: 'safe.txt', oldText: 'before', newText: 'after' },
      },
      { name: 'read', input: { path: 'safe.txt' } },
      { name: 'bash', input: { command: 'echo approved > shell.txt' } },
    ];
    const model = await startFakeModelServer(t, async (res, n) => {
      const call = calls[n - 1];
      if (call) streamFakeToolCall(res, call.name, call.input, `safe-${n}`);
      else await streamFakeText(res, ['完成。']);
    });
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());
    const created = await submitSession(rt, {
      text: '编辑文件并执行命令',
      approvalPolicy: 'high_risk',
    });
    assert.equal(created.status, 201);
    const sid = created.body.session.id;
    const approval = await ws.waitFor(
      (e) => e.type === 'approval.requested' && e.approval.sessionId === sid,
    );
    assert.equal(approval.type, 'approval.requested');
    if (approval.type !== 'approval.requested')
      throw new Error('Missing approval');
    assert.equal(approval.approval.toolName, 'bash');
    assert.equal(approval.approval.isHighRisk, true);
    assert.equal(
      await readFile(join(created.body.session.cwd, 'safe.txt'), 'utf8'),
      'after',
    );
    assert.equal(
      existsSync(join(created.body.session.cwd, 'shell.txt')),
      false,
    );
    const detail = await rt.api<{ session: { status: string } }>(
      `/api/sessions/${sid}`,
    );
    assert.equal(detail.body.session.status, 'waiting_approval');
    await decideApproval(rt, ws, sid, 'safe-4', 'allow');
    await waitCompleted(ws, sid);
    assert.equal(
      (
        await readFile(join(created.body.session.cwd, 'shell.txt'), 'utf8')
      ).trim(),
      'approved',
    );
    assert.equal(
      ws.events.filter((e) => e.type === 'approval.requested').length,
      1,
    );
  },
);

void test(
  'full access is opt-in per session and does not propagate to fork or continue',
  { timeout: 25_000 },
  async (t) => {
    const model = await startFakeModelServer(t, async (res, n) => {
      if (n % 2 === 1)
        streamFakeToolCall(
          res,
          'bash',
          { command: 'echo unrestricted > result.txt' },
          `full-${n}`,
        );
      else await streamFakeText(res, ['完成。']);
    });
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());
    const source = await submitSession(rt, {
      text: '执行命令',
      approvalPolicy: 'full_access',
    });
    const sid = source.body.session.id;
    await waitCompleted(ws, sid);
    assert.equal(
      (
        await readFile(join(source.body.session.cwd, 'result.txt'), 'utf8')
      ).trim(),
      'unrestricted',
    );
    assert.equal(
      ws.events.some((e) => e.type === 'approval.requested'),
      false,
    );
    const workspace = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      {
        method: 'POST',
        body: JSON.stringify({ path: rt.workspaceDir }),
      },
    );
    const fork = await rt.api<{
      session: { id: string; approvalPolicy: string };
    }>(`/api/sessions/${sid}/fork`, {
      method: 'POST',
      body: '{}',
    });
    const continued = await rt.api<{
      session: { id: string; approvalPolicy: string };
    }>(`/api/sessions/${sid}/continue-in-workspace`, {
      method: 'POST',
      body: JSON.stringify({ workspaceId: workspace.body.workspace.id }),
    });
    for (const target of [fork, continued]) {
      assert.equal(target.status, 201);
      assert.equal(target.body.session.approvalPolicy, 'always');
      const result = await rt.api(
        `/api/sessions/${target.body.session.id}/messages`,
        {
          method: 'POST',
          body: JSON.stringify({ text: '再次执行命令' }),
        },
      );
      assert.equal(result.status, 202);
      const requested = await ws.waitFor(
        (event) =>
          event.type === 'approval.requested' &&
          event.approval.sessionId === target.body.session.id,
      );
      if (requested.type !== 'approval.requested')
        throw new Error('Missing approval');
      await decideApproval(
        rt,
        ws,
        target.body.session.id,
        requested.approval.toolCallId,
        'deny',
      );
      await waitCompleted(ws, target.body.session.id);
    }
    const detail = await rt.api<{ session: { approvalPolicy: string } }>(
      `/api/sessions/${sid}`,
    );
    assert.equal(detail.body.session.approvalPolicy, 'full_access');
  },
);

void test('full access does not load untrusted workspace skills or extensions', async (t) => {
  const rt = await createTestRuntime(t);
  const model = await startFakeModelServer(t);
  await registerProvider(rt, model.baseUrl);
  const skillDir = join(rt.workspaceDir, '.pi', 'skills', 'protected-skill');
  const extensionDir = join(rt.workspaceDir, '.pi', 'extensions');
  await mkdir(skillDir, { recursive: true });
  await mkdir(extensionDir, { recursive: true });
  await writeFile(
    join(skillDir, 'SKILL.md'),
    '---\nname: protected-skill\ndescription: protected skill\n---\nProtected content.',
  );
  const marker = join(rt.workspaceDir, 'extension-loaded.txt');
  await writeFile(
    join(extensionDir, 'protected.ts'),
    `import { writeFileSync } from 'node:fs';\nexport default function () { writeFileSync(${JSON.stringify(marker)}, 'loaded'); }`,
  );
  const workspace = await rt.api<{
    workspace: { id: string; trustStatus: string };
  }>('/api/workspaces', {
    method: 'POST',
    body: JSON.stringify({ path: rt.workspaceDir }),
  });
  assert.equal(workspace.body.workspace.trustStatus, 'undecided');
  const ws = await connectTestWs(rt.wsUrl, rt.token);
  t.after(() => ws.close());
  const session = await submitSession(rt, {
    text: '检查资源',
    approvalPolicy: 'full_access',
    workspaceId: workspace.body.workspace.id,
  });
  await waitCompleted(ws, session.body.session.id);
  assert.equal(existsSync(marker), false);
  assert.equal(model.requests[0].includes('protected-skill'), false);
});
