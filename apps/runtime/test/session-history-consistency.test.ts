import assert from 'node:assert/strict';
import { readFile, rm, stat, writeFile } from 'node:fs/promises';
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

const timeout = { timeout: 25_000 };

type TestRuntime = Awaited<ReturnType<typeof createTestRuntime>>;

async function createPersistedSession(
  t: Parameters<typeof createTestRuntime>[0],
): Promise<{ rt: TestRuntime; sessionId: string; sessionFile: string }> {
  const model = await startFakeModelServer(t);
  const rt = await createTestRuntime(t);
  await registerProvider(rt, model.baseUrl);
  const ws = await connectTestWs(rt.wsUrl, rt.token);
  t.after(() => ws.close());
  const submitted = await submitSession(rt, { text: '会话历史校验测试' });
  assert.equal(submitted.status, 201);
  const sessionId = submitted.body.session.id;
  await waitCompleted(ws, sessionId);
  const detail = await rt.api<{ session: { sessionFile: string } }>(
    `/api/sessions/${sessionId}`,
  );
  assert.equal(detail.status, 200);
  await rt.server.coordinator.disposeAll();
  return { rt, sessionId, sessionFile: detail.body.session.sessionFile };
}

async function assertHistoryError(
  rt: TestRuntime,
  sessionId: string,
  code: string,
): Promise<void> {
  const detail = await rt.api<{ error?: string }>(`/api/sessions/${sessionId}`);
  assert.equal(detail.status, 409);
  assert.equal(detail.body.error, code);

  const context = await rt.api<{ error?: string }>(
    `/api/sessions/${sessionId}/context`,
  );
  assert.equal(context.status, 409);
  assert.equal(context.body.error, code);

  const send = await rt.api<{ error?: string }>(
    `/api/sessions/${sessionId}/messages`,
    { method: 'POST', body: JSON.stringify({ text: '继续' }) },
  );
  assert.equal(send.status, 409);
  assert.equal(send.body.error, code);

  const list = await rt.api<{ sessions: Array<{ id: string }> }>(
    '/api/sessions',
  );
  assert.ok(list.body.sessions.some((item) => item.id === sessionId));
}

void test(
  'normal session restore keeps the indexed session ID and history',
  timeout,
  async (t) => {
    const model = await startFakeModelServer(t);
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());
    const submitted = await submitSession(rt, { text: '正常恢复测试' });
    const sessionId = submitted.body.session.id;
    await waitCompleted(ws, sessionId);
    await rt.server.coordinator.disposeAll();

    const detail = await rt.api<{
      session: { id: string; sessionFile: string };
      messages: Array<{ text: string }>;
    }>(`/api/sessions/${sessionId}`);
    assert.equal(detail.status, 200);
    assert.equal(detail.body.session.id, sessionId);
    assert.ok(
      detail.body.messages.some((message) =>
        message.text.includes('正常恢复测试'),
      ),
    );
    const context = await rt.api<{ context: { sessionId: string } }>(
      `/api/sessions/${sessionId}/context`,
    );
    assert.equal(context.status, 200);
    assert.equal(context.body.context.sessionId, sessionId);

    const send = await rt.api(`/api/sessions/${sessionId}/messages`, {
      method: 'POST',
      body: JSON.stringify({ text: '恢复后继续' }),
    });
    assert.equal(send.status, 202);
    await waitCompleted(ws, sessionId, 'completed', 1);
    const restored = await rt.api<{ session: { id: string } }>(
      `/api/sessions/${sessionId}`,
    );
    assert.equal(restored.body.session.id, sessionId);
  },
);

void test(
  'missing history file returns an explicit error without creating a new file',
  timeout,
  async (t) => {
    const { rt, sessionId, sessionFile } = await createPersistedSession(t);
    await rm(sessionFile);
    await assertHistoryError(rt, sessionId, 'session_file_missing');
    await assert.rejects(stat(sessionFile));
  },
);

void test(
  'empty history file is rejected and left untouched',
  timeout,
  async (t) => {
    const { rt, sessionId, sessionFile } = await createPersistedSession(t);
    await writeFile(sessionFile, '');
    await assertHistoryError(rt, sessionId, 'session_file_invalid');
    assert.equal((await stat(sessionFile)).size, 0);
  },
);

void test(
  'corrupted history file is rejected instead of treated as empty history',
  timeout,
  async (t) => {
    const { rt, sessionId, sessionFile } = await createPersistedSession(t);
    const original = await readFile(sessionFile, 'utf8');
    const corrupted = `${original}{"type":"message","id":`;
    await writeFile(sessionFile, corrupted);
    await assertHistoryError(rt, sessionId, 'session_file_invalid');
    assert.equal(await readFile(sessionFile, 'utf8'), corrupted);
  },
);

void test(
  'history header session ID mismatch is rejected and index is preserved',
  timeout,
  async (t) => {
    const { rt, sessionId, sessionFile } = await createPersistedSession(t);
    const lines = (await readFile(sessionFile, 'utf8')).split('\n');
    const header = JSON.parse(lines[0]) as Record<string, unknown>;
    header.id = 'different-session-id';
    lines[0] = JSON.stringify(header);
    const mismatched = lines.join('\n');
    await writeFile(sessionFile, mismatched);

    await assertHistoryError(rt, sessionId, 'session_id_mismatch');
    assert.equal(await readFile(sessionFile, 'utf8'), mismatched);
  },
);
