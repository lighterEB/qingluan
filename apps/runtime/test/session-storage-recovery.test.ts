import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
import { readdir, rm, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import { SessionStore } from '../src/database/session-store.js';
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

const timeout = { timeout: 25_000 };

async function createRuntimeSession(
  t: Parameters<typeof createTestRuntime>[0],
) {
  const model = await startFakeModelServer(t);
  const rt = await createTestRuntime(t);
  await registerProvider(rt, model.baseUrl);
  const ws = await connectTestWs(rt.wsUrl, rt.token);
  t.after(() => ws.close());
  const submitted = await submitSession(rt, { text: '存储一致性测试' });
  assert.equal(submitted.status, 201);
  const sessionId = submitted.body.session.id;
  await waitCompleted(ws, sessionId);
  const detail = await rt.api<{ session: { sessionFile: string } }>(
    `/api/sessions/${sessionId}`,
  );
  assert.equal(detail.status, 200);
  return {
    rt,
    sessionId,
    sessionFile: detail.body.session.sessionFile,
    sessionsDir: join(rt.dataDir, 'sessions'),
  };
}

async function listSessionDirNames(dir: string): Promise<string[]> {
  return (await readdir(dir)).sort();
}

void test(
  'failed index deletion restores the session history file and retry succeeds',
  timeout,
  async (t) => {
    const { rt, sessionId, sessionFile, sessionsDir } =
      await createRuntimeSession(t);
    const beforeFiles = await listSessionDirNames(sessionsDir);

    const originalDelete = SessionStore.prototype.delete;
    let failed: Awaited<ReturnType<typeof rt.api<{ error: string }>>>;
    try {
      SessionStore.prototype.delete = function (): boolean {
        throw new Error('injected delete failure');
      };
      failed = await rt.api<{ error: string }>(`/api/sessions/${sessionId}`, {
        method: 'DELETE',
      });
    } finally {
      SessionStore.prototype.delete = originalDelete;
    }
    assert.equal(failed.status, 500);
    assert.equal(failed.body.error, 'internal_error');
    assert.equal(existsSync(sessionFile), true);
    assert.deepEqual(await listSessionDirNames(sessionsDir), beforeFiles);

    const detail = await rt.api<{ session: { id: string } }>(
      `/api/sessions/${sessionId}`,
    );
    assert.equal(detail.status, 200);
    assert.equal(detail.body.session.id, sessionId);

    const retried = await rt.api(`/api/sessions/${sessionId}`, {
      method: 'DELETE',
    });
    assert.equal(retried.status, 204);
    assert.equal(existsSync(sessionFile), false);
    assert.deepEqual(await listSessionDirNames(sessionsDir), []);
  },
);

void test(
  'failed fork index insert removes only the newly created JSONL file',
  timeout,
  async (t) => {
    const { rt, sessionId, sessionsDir } = await createRuntimeSession(t);
    const beforeFiles = await listSessionDirNames(sessionsDir);

    const originalCreate = SessionStore.prototype.create;
    let failed: Awaited<ReturnType<typeof rt.api<{ error: string }>>>;
    try {
      SessionStore.prototype.create = function (): never {
        throw new Error('injected create failure');
      };
      failed = await rt.api<{ error: string }>(
        `/api/sessions/${sessionId}/fork`,
        { method: 'POST', body: JSON.stringify({}) },
      );
    } finally {
      SessionStore.prototype.create = originalCreate;
    }
    assert.equal(failed.status, 500);
    assert.deepEqual(await listSessionDirNames(sessionsDir), beforeFiles);

    const sessions = await rt.api<{ sessions: Array<{ id: string }> }>(
      '/api/sessions',
    );
    assert.deepEqual(
      sessions.body.sessions.map((item) => item.id),
      [sessionId],
    );
  },
);

void test(
  'failed continue transaction rolls back archive state and new history file',
  timeout,
  async (t) => {
    const { rt, sessionId, sessionsDir } = await createRuntimeSession(t);
    const workspace = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      {
        method: 'POST',
        body: JSON.stringify({
          path: rt.workspaceDir,
          name: 'continue-target',
        }),
      },
    );
    assert.equal(workspace.status, 201);
    const beforeFiles = await listSessionDirNames(sessionsDir);

    const originalUpdateArchived = SessionStore.prototype.updateArchived;
    let failed: Awaited<ReturnType<typeof rt.api<{ error: string }>>>;
    try {
      SessionStore.prototype.updateArchived = function (): boolean {
        throw new Error('injected archive failure');
      };
      failed = await rt.api<{ error: string }>(
        `/api/sessions/${sessionId}/continue-in-workspace`,
        {
          method: 'POST',
          body: JSON.stringify({
            workspaceId: workspace.body.workspace.id,
            archiveSource: true,
          }),
        },
      );
    } finally {
      SessionStore.prototype.updateArchived = originalUpdateArchived;
    }
    assert.equal(failed.status, 500);
    assert.deepEqual(await listSessionDirNames(sessionsDir), beforeFiles);

    const sessions = await rt.api<{
      sessions: Array<{ id: string; archived: boolean }>;
    }>('/api/sessions');
    assert.equal(sessions.body.sessions.length, 1);
    assert.equal(sessions.body.sessions[0].id, sessionId);
    assert.equal(sessions.body.sessions[0].archived, false);

    const retried = await rt.api<{ session: { id: string } }>(
      `/api/sessions/${sessionId}/continue-in-workspace`,
      {
        method: 'POST',
        body: JSON.stringify({
          workspaceId: workspace.body.workspace.id,
          archiveSource: true,
        }),
      },
    );
    assert.equal(retried.status, 201);
    assert.notEqual(retried.body.session.id, sessionId);
  },
);

void test(
  'storage diagnostics reports missing indexes, orphans and unknown files without deleting them',
  timeout,
  async (t) => {
    const model = await startFakeModelServer(t);
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());
    const first = await submitSession(rt, { text: '保留的会话' });
    const second = await submitSession(rt, { text: '缺失历史的会话' });
    const firstId = first.body.session.id;
    const secondId = second.body.session.id;
    await waitCompleted(ws, firstId);
    await waitCompleted(ws, secondId);
    const secondDetail = await rt.api<{ session: { sessionFile: string } }>(
      `/api/sessions/${secondId}`,
    );
    const missingFile = secondDetail.body.session.sessionFile;
    const sessionsDir = join(rt.dataDir, 'sessions');
    await rt.server.coordinator.disposeAll();
    await rm(missingFile);

    const orphanFile = join(sessionsDir, 'orphan-history.jsonl');
    const orphanHeader = {
      type: 'session',
      version: 3,
      id: 'orphan-session',
      timestamp: new Date().toISOString(),
      cwd: rt.workspaceDir,
    };
    await writeFile(orphanFile, `${JSON.stringify(orphanHeader)}\n`);
    const unknownFile = join(sessionsDir, 'unrecognized.tmp');
    await writeFile(unknownFile, 'unknown');

    const response = await rt.api<{
      diagnostics: {
        indexedSessions: number;
        missingHistoryFiles: Array<{ sessionId: string; sessionFile: string }>;
        invalidHistoryFiles: Array<{ sessionId: string; sessionFile: string }>;
        mismatchedHistoryFiles: Array<{
          sessionId: string;
          sessionFile: string;
          headerSessionId: string;
        }>;
        orphanFiles: Array<{
          sessionFile: string;
          headerSessionId: string | null;
        }>;
      };
    }>('/api/sessions/diagnostics');
    assert.equal(response.status, 200);
    assert.equal(response.body.diagnostics.indexedSessions, 2);
    assert.deepEqual(response.body.diagnostics.missingHistoryFiles, [
      { sessionId: secondId, sessionFile: missingFile },
    ]);
    assert.deepEqual(response.body.diagnostics.invalidHistoryFiles, []);
    assert.deepEqual(response.body.diagnostics.mismatchedHistoryFiles, []);
    const orphans = new Map(
      response.body.diagnostics.orphanFiles.map((item) => [
        item.sessionFile,
        item.headerSessionId,
      ]),
    );
    assert.equal(orphans.get(orphanFile), 'orphan-session');
    assert.equal(orphans.get(unknownFile), null);
    assert.equal(existsSync(orphanFile), true);
    assert.equal(existsSync(unknownFile), true);
  },
);
