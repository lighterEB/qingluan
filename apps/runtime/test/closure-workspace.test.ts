import assert from 'node:assert/strict';
import { mkdir } from 'node:fs/promises';
import { join } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { test } from 'node:test';
import type {
  SessionContextDto,
  SessionDetailDto,
} from '../src/agent/session-types.js';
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
  'workspace removal preserves history and legacy detached sessions remain read-only',
  { timeout: 30000 },
  async (t) => {
    const model = await startFakeModelServer(t);
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const created = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      {
        method: 'POST',
        body: JSON.stringify({ path: rt.workspaceDir }),
      },
    );
    assert.equal(created.status, 201);
    const wid = created.body.workspace.id;
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());
    const submitted = await submitSession(rt, {
      text: 'workspace history',
      workspaceId: wid,
    });
    assert.equal(submitted.status, 201);
    const sid = submitted.body.session.id;
    await waitCompleted(ws, sid);
    const contextPath = `/api/sessions/${sid}/context`;
    const before = await rt.api<{ context: SessionContextDto }>(contextPath);
    assert.ok(before.body.context.stats.totalTokens > 0);
    assert.equal(
      (await rt.api(`/api/workspaces/${wid}`, { method: 'DELETE' })).status,
      409,
    );
    const retained = await rt.api<SessionDetailDto>(`/api/sessions/${sid}`);
    assert.equal(retained.body.session.workspaceId, wid);
    const messagePart = before.body.context.contextBreakdown?.items
      .find((item) => item.id === 'messages')
      ?.details.find((part) => part.label.includes('workspace history'));
    assert.ok(messagePart?.messageId);
    assert.ok(
      retained.body.messages.some(
        (m) => m.id === messagePart.messageId && m.text === 'workspace history',
      ),
    );
    await rt.server.coordinator.disposeAll();
    // Reproduce the historical ON DELETE SET NULL outcome in an isolated fixture.
    const db = new DatabaseSync(join(rt.dataDir, 'qingluan.sqlite'));
    try {
      db.prepare('UPDATE sessions SET workspace_id = NULL WHERE id = ?').run(
        sid,
      );
    } finally {
      db.close();
    }
    const detached = await rt.api<SessionDetailDto>(`/api/sessions/${sid}`);
    assert.equal(detached.body.session.workspaceId, null);
    assert.equal(detached.body.session.workspaceMissing, true);
    assert.ok(
      detached.body.messages.some((m) => m.text === 'workspace history'),
    );
    const blocked = await rt.api(`/api/sessions/${sid}/messages`, {
      method: 'POST',
      body: JSON.stringify({ text: 'must not execute' }),
    });
    assert.equal(blocked.status, 409);
    const readonly = await rt.api<{ context: SessionContextDto }>(contextPath);
    assert.deepEqual(readonly.body.context.stats, before.body.context.stats);
    assert.equal(readonly.body.context.contextUsage, null);
    assert.deepEqual(readonly.body.context.availableTools, []);
    const replacement = join(rt.root, 'replacement');
    await mkdir(replacement);
    const target = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      {
        method: 'POST',
        body: JSON.stringify({ path: replacement }),
      },
    );
    const recovered = await rt.api<SessionDetailDto>(
      `/api/sessions/${sid}/continue-in-workspace`,
      {
        method: 'POST',
        body: JSON.stringify({ workspaceId: target.body.workspace.id }),
      },
    );
    assert.equal(recovered.status, 201);
    assert.notEqual(recovered.body.session.id, sid);
    assert.equal(recovered.body.session.workspaceId, target.body.workspace.id);
    assert.ok(
      recovered.body.messages.some((m) => m.text === 'workspace history'),
    );
  },
);
