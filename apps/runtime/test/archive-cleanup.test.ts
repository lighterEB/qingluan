import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
import { readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import {
  connectTestWs,
  createTestRuntime,
  startFakeModelServer,
} from './helpers.js';
import {
  registerProvider,
  submitSession,
  waitCompleted,
} from './policy-helpers.js';

void test(
  'archive-only deletion removes real history but preserves restored sessions, forks and workspace files',
  { timeout: 25_000 },
  async (t) => {
    const model = await startFakeModelServer(t);
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());
    const file = join(rt.workspaceDir, 'keep.txt');
    await writeFile(file, 'workspace content');
    const workspace = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      {
        method: 'POST',
        body: JSON.stringify({ path: rt.workspaceDir, name: 'cleanup-test' }),
      },
    );
    assert.equal(workspace.status, 201);
    const submitted = await submitSession(rt, {
      text: '归档清理测试',
      workspaceId: workspace.body.workspace.id,
    });
    assert.equal(submitted.status, 201);
    const id = submitted.body.session.id;
    await waitCompleted(ws, id);
    const detail = await rt.api<{ session: { sessionFile: string } }>(
      `/api/sessions/${id}`,
    );
    const history = detail.body.session.sessionFile;
    assert.ok(existsSync(history));
    const fork = await rt.api<{ session: { id: string; sessionFile: string } }>(
      `/api/sessions/${id}/fork`,
      {
        method: 'POST',
        body: JSON.stringify({}),
      },
    );
    assert.equal(fork.status, 201);
    const forkPath = fork.body.session.sessionFile;
    assert.notEqual(forkPath, history);
    assert.ok(existsSync(forkPath));
    const updateArchive = (archived: boolean) =>
      rt.api(`/api/sessions/${id}`, {
        method: 'PATCH',
        body: JSON.stringify({ archived }),
      });
    const deleteArchived = () =>
      rt.api<{ error: string }>(`/api/sessions/${id}?archivedOnly=true`, {
        method: 'DELETE',
      });
    assert.equal((await updateArchive(true)).status, 200);
    assert.equal((await updateArchive(false)).status, 200);
    const restored = await deleteArchived();
    assert.equal(restored.status, 409);
    assert.equal(restored.body.error, 'session_not_archived');
    assert.ok(existsSync(history));
    assert.equal(
      (
        await rt.api(`/api/sessions/${id}?archivedOnly=invalid`, {
          method: 'DELETE',
        })
      ).status,
      400,
    );
    assert.ok(existsSync(history));
    assert.equal((await updateArchive(true)).status, 200);
    assert.equal((await deleteArchived()).status, 204);
    assert.equal(existsSync(history), false);
    assert.equal((await rt.api(`/api/sessions/${id}`)).status, 404);
    const remaining = await rt.api<{ sessions: Array<{ id: string }> }>(
      '/api/sessions',
    );
    assert.deepEqual(
      remaining.body.sessions.map((session) => session.id),
      [fork.body.session.id],
    );
    const forkDetail = await rt.api<{ messages: Array<{ text: string }> }>(
      `/api/sessions/${fork.body.session.id}`,
    );
    assert.equal(forkDetail.status, 200);
    assert.ok(
      forkDetail.body.messages.some((message) =>
        message.text.includes('归档清理测试'),
      ),
    );
    assert.ok(existsSync(forkPath));
    assert.equal(await readFile(file, 'utf8'), 'workspace content');
  },
);
