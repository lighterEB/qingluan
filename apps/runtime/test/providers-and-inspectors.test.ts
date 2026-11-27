import assert from 'node:assert/strict';
import { execFile } from 'node:child_process';
import { mkdir, symlink, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';
import { promisify } from 'node:util';

import {
  connectTestWs,
  createTestRuntime,
  startFakeModelServer,
  streamFakeText,
  streamFakeToolCall,
} from './helpers.js';

const execFileAsync = promisify(execFile);
const timeout = { timeout: 25_000 };

async function setupGitWorkspaceFixture(
  rt: Awaited<ReturnType<typeof createTestRuntime>>,
  baseUrl: string,
): Promise<string> {
  await rt.api('/api/providers', {
    method: 'POST',
    body: JSON.stringify({
      id: 'git-test-provider',
      name: 'Git Test',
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

  await writeFile(join(rt.workspaceDir, 'tracked.txt'), 'line1\n');
  await execFileAsync('git', ['init', '-b', 'main'], { cwd: rt.workspaceDir });
  await execFileAsync('git', ['config', 'user.email', 'test@qingluan.local'], {
    cwd: rt.workspaceDir,
  });
  await execFileAsync('git', ['config', 'user.name', 'Qingluan Test'], {
    cwd: rt.workspaceDir,
  });
  await execFileAsync('git', ['add', 'tracked.txt'], { cwd: rt.workspaceDir });
  await execFileAsync('git', ['commit', '-m', 'init'], {
    cwd: rt.workspaceDir,
  });

  await writeFile(
    join(rt.workspaceDir, 'tracked.txt'),
    'line1\ndirty-before\n',
  );
  await writeFile(join(rt.workspaceDir, 'binary.bin'), Buffer.from([0, 1, 2]));
  const outsideFile = join(rt.root, 'outside.txt');
  await writeFile(outsideFile, 'secret');
  await mkdir(join(rt.workspaceDir, 'sub'));
  await symlink(outsideFile, join(rt.workspaceDir, 'sub', 'link.txt'));

  const res = await rt.api<{ workspace: { id: string } }>('/api/workspaces', {
    method: 'POST',
    body: JSON.stringify({ path: rt.workspaceDir }),
  });
  return res.body.workspace.id;
}

void test(
  'providers, api key lifecycle, connection check invalidation and custom models',
  timeout,
  async (t) => {
    const model = await startFakeModelServer(t);
    const rt = await createTestRuntime(t);

    const created = await rt.api<{
      provider: { id: string; configured: boolean; lastCheck: unknown };
    }>('/api/providers', {
      method: 'POST',
      body: JSON.stringify({
        id: 'compat-1',
        name: '兼容服务商',
        api: 'openai-completions',
        baseUrl: model.baseUrl,
        apiKey: 'secret-value-never-returned',
      }),
    });
    assert.equal(created.status, 201);
    assert.equal(created.body.provider.configured, true);
    assert.equal(JSON.stringify(created.body).includes('secret-value'), false);

    const addModel = await rt.api<{
      model: { modelId: string; thinkingLevels: string[] };
    }>('/api/providers/compat-1/models', {
      method: 'POST',
      body: JSON.stringify({
        id: 'reason-1',
        name: 'Reason 1',
        reasoning: true,
        thinkingLevels: ['off', 'low', 'high'],
        contextWindow: 64000,
        maxTokens: 4096,
      }),
    });
    assert.equal(addModel.status, 201);
    assert.deepEqual(addModel.body.model.thinkingLevels, [
      'off',
      'low',
      'high',
    ]);

    const checkOk = await rt.api<{
      result: { ok: boolean; statusCode: number };
    }>('/api/providers/compat-1/check', { method: 'POST' });
    assert.equal(checkOk.body.result.ok, true);
    assert.equal(checkOk.body.result.statusCode, 200);

    model.setModelsStatus(503);
    await rt.api('/api/providers/compat-1', {
      method: 'PATCH',
      body: JSON.stringify({ name: '兼容服务商2', baseUrl: model.baseUrl }),
    });
    const listAfterPatch = await rt.api<{
      providers: Array<{ id: string; lastCheck: unknown }>;
    }>('/api/providers');
    const compat = listAfterPatch.body.providers.find(
      (p) => p.id === 'compat-1',
    );
    assert.equal(compat?.lastCheck, null);

    const checkFail = await rt.api<{
      result: { ok: boolean; statusCode: number };
    }>('/api/providers/compat-1/check', { method: 'POST' });
    assert.equal(checkFail.body.result.ok, false);
    assert.equal(checkFail.body.result.statusCode, 503);

    const rmKey = await rt.api<{ provider: { configured: boolean } }>(
      '/api/providers/compat-1/api-key',
      { method: 'DELETE' },
    );
    assert.equal(rmKey.body.provider.configured, false);
  },
);

void test(
  'file preview security and git turn vs workspace change separation',
  timeout,
  async (t) => {
    const model = await startFakeModelServer(t, async (res, n) => {
      if (n === 1) {
        streamFakeToolCall(
          res,
          'write',
          { path: 'agent-note.txt', content: 'from-agent\n' },
          'call-git-1',
        );
      } else {
        await streamFakeText(res, ['已写入 agent-note.txt']);
      }
    });
    const rt = await createTestRuntime(t);
    const wsId = await setupGitWorkspaceFixture(rt, model.baseUrl);

    const escapeRes = await rt.api(
      `/api/workspaces/${wsId}/file-content?path=../outside.txt`,
    );
    assert.equal(escapeRes.status, 403);

    const symRes = await rt.api(
      `/api/workspaces/${wsId}/file-content?path=sub/link.txt`,
    );
    assert.equal(symRes.status, 403);

    const binRes = await rt.api<{
      preview: { isBinary: boolean; content: null };
    }>(`/api/workspaces/${wsId}/file-content?path=binary.bin`);
    assert.equal(binRes.body.preview.isBinary, true);
    assert.equal(binRes.body.preview.content, null);

    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());
    const submit = await rt.api<{ session: { id: string } }>(
      '/api/sessions/submit',
      {
        method: 'POST',
        body: JSON.stringify({
          text: '写入 agent-note.txt',
          workspaceId: wsId,
          modelProvider: 'git-test-provider',
          modelId: 'fake-text',
        }),
      },
    );
    const sid = submit.body.session.id;
    const req = await ws.waitFor((e) => e.type === 'approval.requested');
    assert.equal(req.type, 'approval.requested');
    await rt.api(`/api/sessions/${sid}/approvals/${req.approval.approvalId}`, {
      method: 'POST',
      body: JSON.stringify({ decision: 'allow' }),
    });
    await ws.waitFor(
      (e) =>
        e.type === 'session.status' &&
        e.sessionId === sid &&
        e.status === 'completed',
    );

    const gitStatus = await rt.api<{
      status: {
        isGitRepo: boolean;
        branch: string;
        turnChanges: Array<{ path: string }>;
        workspaceChanges: Array<{ path: string }>;
      };
    }>(`/api/workspaces/${wsId}/git/status?sessionId=${sid}`);
    assert.equal(gitStatus.body.status.isGitRepo, true);
    assert.equal(gitStatus.body.status.branch, 'main');
    assert.ok(
      gitStatus.body.status.turnChanges.some(
        (f) => f.path === 'agent-note.txt',
      ),
    );
    assert.ok(
      gitStatus.body.status.workspaceChanges.some(
        (f) => f.path === 'tracked.txt',
      ),
    );

    const diff = await rt.api<{ diff: { additions: number; diff: string } }>(
      `/api/workspaces/${wsId}/git/diff?path=agent-note.txt`,
    );
    assert.ok(diff.body.diff.diff.includes('+from-agent'));
  },
);
