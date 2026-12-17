import assert from 'node:assert/strict';
import { mkdtemp } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';

import {
  connectTestWs,
  createTestRuntime,
  startFakeModelServer,
  streamFakeText,
} from './helpers.js';
import { registerProvider, waitCompleted } from './policy-helpers.js';

void test(
  'CR-016 rejects canBePrimary=false role on session creation and CR-047 makes multi-field PATCH atomic',
  { timeout: 30_000 },
  async (t) => {
    const mock = await startFakeModelServer(t, (res) =>
      streamFakeText(res, ['ready']),
    );
    const rt = await createTestRuntime(t);
    await registerProvider(rt, mock.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const createdRole = await rt.api<{ assistant: { id: string } }>(
      '/api/assistants',
      {
        method: 'POST',
        body: JSON.stringify({
          name: '子代理专用角色',
          description: '只做子代理',
          systemPrompt: '你是子代理',
          canBePrimary: false,
          canBeDelegated: true,
        }),
      },
    );
    assert.equal(createdRole.status, 201);
    const subOnlyId = createdRole.body.assistant.id;

    // Creating a primary session with a canBePrimary=false role is rejected
    const badCreate = await rt.api<{ error: string }>('/api/sessions/submit', {
      method: 'POST',
      body: JSON.stringify({
        text: 'hello',
        assistantId: subOnlyId,
        modelProvider: 'fake-provider',
        modelId: 'fake-text',
      }),
    });
    assert.equal(badCreate.status, 400);
    assert.equal(badCreate.body.error, 'assistant_not_primary');

    // Create a normal session, then attempt a multi-field PATCH where assistantId is invalid
    const okCreate = await rt.api<{ session: { id: string } }>(
      '/api/sessions/submit',
      {
        method: 'POST',
        body: JSON.stringify({
          text: 'hello primary',
          modelProvider: 'fake-provider',
          modelId: 'fake-text',
        }),
      },
    );
    assert.equal(okCreate.status, 201);
    const sessionId = okCreate.body.session.id;
    await waitCompleted(ws, sessionId);

    // CR-047: multi-field PATCH with invalid assistantId does NOT partially apply title/policy!
    const badPatch = await rt.api<{ error: string }>(
      `/api/sessions/${sessionId}`,
      {
        method: 'PATCH',
        body: JSON.stringify({
          title: '不应被部分写入的标题',
          approvalPolicy: 'full_access',
          assistantId: subOnlyId,
        }),
      },
    );
    assert.equal(badPatch.status, 400);
    assert.equal(badPatch.body.error, 'assistant_not_primary');

    const afterBadPatch = await rt.api<{
      session: { title: string; approvalPolicy: string; assistantId: string };
    }>(`/api/sessions/${sessionId}`);
    assert.notEqual(afterBadPatch.body.session.title, '不应被部分写入的标题');
    assert.notEqual(afterBadPatch.body.session.approvalPolicy, 'full_access');
  },
);

void test(
  'CR-029 failed follow-up message does not mutate session approvalPolicy; CR-048 rejects unknown queue fields',
  { timeout: 30_000 },
  async (t) => {
    const mock = await startFakeModelServer(t, (res) =>
      streamFakeText(res, ['ok']),
    );
    const rt = await createTestRuntime(t);
    await registerProvider(rt, mock.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const created = await rt.api<{ session: { id: string } }>(
      '/api/sessions/submit',
      {
        method: 'POST',
        body: JSON.stringify({
          text: 'initial turn',
          approvalPolicy: 'always',
          modelProvider: 'fake-provider',
          modelId: 'fake-text',
        }),
      },
    );
    assert.equal(created.status, 201);
    const sessionId = created.body.session.id;
    await waitCompleted(ws, sessionId);

    // Follow-up fails model validation while also requesting full_access
    const failedFollowUp = await rt.api<{ error: string }>(
      `/api/sessions/${sessionId}/messages`,
      {
        method: 'POST',
        body: JSON.stringify({
          text: 'next turn',
          approvalPolicy: 'full_access',
          modelProvider: 'nonexistent-provider',
          modelId: 'nonexistent-model',
        }),
      },
    );
    assert.ok(failedFollowUp.status >= 400);

    const detail = await rt.api<{ session: { approvalPolicy: string } }>(
      `/api/sessions/${sessionId}`,
    );
    assert.equal(detail.body.session.approvalPolicy, 'always');

    // CR-048: queue request carrying unsupported fields returns 400 instead of silently stripping
    const badQueue = await rt.api<{ error: string }>(
      `/api/sessions/${sessionId}/queue`,
      {
        method: 'POST',
        body: JSON.stringify({
          mode: 'followUp',
          text: 'queued',
          attachments: [{ kind: 'image', data: 'abc' }],
        }),
      },
    );
    assert.equal(badQueue.status, 400);
    assert.equal(badQueue.body.error, 'unsupported_queue_fields');
  },
);

void test(
  'CR-030 returns pending approvals in session detail even when main session runtime is unloaded',
  { timeout: 30_000 },
  async (t) => {
    const mock = await startFakeModelServer(t, (res) =>
      streamFakeText(res, ['done']),
    );
    const rt = await createTestRuntime(t);
    await registerProvider(rt, mock.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const created = await rt.api<{ session: { id: string } }>(
      '/api/sessions/submit',
      {
        method: 'POST',
        body: JSON.stringify({
          text: 'seed session',
          modelProvider: 'fake-provider',
          modelId: 'fake-text',
        }),
      },
    );
    assert.equal(created.status, 201);
    const sessionId = created.body.session.id;
    await waitCompleted(ws, sessionId);

    // Unload main runtime (simulating reconnect / idle eviction while independent subagent waits for approval)
    await (
      rt.server.coordinator as unknown as {
        runtimeRegistry: { dispose(id: string): Promise<void> };
      }
    ).runtimeRegistry.dispose(sessionId);

    const gate = (
      rt.server.coordinator as unknown as {
        approvalGate: import('../src/agent/approval-gate.js').ApprovalGate;
      }
    ).approvalGate;

    type ToolCallHandler = (
      event: {
        toolCallId: string;
        toolName: string;
        input: Record<string, unknown>;
      },
      ctx: { cwd: string },
    ) => Promise<unknown>;
    let handler: ToolCallHandler | undefined;
    void gate.createExtension({
      sessionId,
      getPolicy: () => 'always',
      onRequested: () => {},
      onResolved: () => {},
    })({
      on: (_event: string, fn: ToolCallHandler) => {
        handler = fn;
      },
    } as never);
    assert.ok(handler);

    const pendingPromise = handler(
      {
        toolCallId: 'subagent-tool-call-1',
        toolName: 'bash',
        input: { command: 'echo test' },
      },
      { cwd: rt.dataDir },
    );

    const detail = await rt.api<{
      pendingApprovals: Array<{ approvalId: string; toolCallId: string }>;
    }>(`/api/sessions/${sessionId}`);
    assert.equal(detail.status, 200);
    assert.equal(detail.body.pendingApprovals.length, 1);
    assert.equal(
      detail.body.pendingApprovals[0]?.toolCallId,
      'subagent-tool-call-1',
    );

    gate.resolve(
      sessionId,
      detail.body.pendingApprovals[0]!.approvalId,
      'deny',
    );
    await pendingPromise;
  },
);

void test(
  'CR-044 rejects forking from non-completed entries and CR-045 reserves session during continue-in-workspace',
  { timeout: 30_000 },
  async (t) => {
    const mock = await startFakeModelServer(t, (res) =>
      streamFakeText(res, ['completed answer']),
    );
    const rt = await createTestRuntime(t);
    await registerProvider(rt, mock.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const created = await rt.api<{ session: { id: string } }>(
      '/api/sessions/submit',
      {
        method: 'POST',
        body: JSON.stringify({
          text: 'question',
          modelProvider: 'fake-provider',
          modelId: 'fake-text',
        }),
      },
    );
    assert.equal(created.status, 201);
    const sessionId = created.body.session.id;
    await waitCompleted(ws, sessionId);

    const detail = await rt.api<{
      messages: Array<{ id: string; role: string }>;
    }>(`/api/sessions/${sessionId}`);
    const userMsg = detail.body.messages.find((m) => m.role === 'user');
    assert.ok(userMsg);

    // Explicit fork targeting a user message (not a completed assistant reply) must return 400
    const badFork = await rt.api<{ error: string }>(
      `/api/sessions/${sessionId}/fork`,
      {
        method: 'POST',
        body: JSON.stringify({ entryId: userMsg.id }),
      },
    );
    assert.equal(badFork.status, 400);
    assert.equal(badFork.body.error, 'invalid_fork_entry');

    // Valid default fork succeeds
    const goodFork = await rt.api<{ session: { id: string } }>(
      `/api/sessions/${sessionId}/fork`,
      {
        method: 'POST',
        body: JSON.stringify({}),
      },
    );
    assert.equal(goodFork.status, 201);

    // CR-045: concurrent continue-in-workspace calls reserve the session cleanly
    const wsDir = await mkdtemp(join(tmpdir(), 'qingluan-ws-cont-'));
    const wsRes = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      {
        method: 'POST',
        body: JSON.stringify({ path: wsDir, name: 'ContWS' }),
      },
    );
    assert.equal(wsRes.status, 201);
    const targetWorkspaceId = wsRes.body.workspace.id;

    const [c1, c2] = await Promise.all([
      rt.api<{ session?: { id: string }; error?: string }>(
        `/api/sessions/${sessionId}/continue-in-workspace`,
        {
          method: 'POST',
          body: JSON.stringify({
            workspaceId: targetWorkspaceId,
            archiveSource: true,
          }),
        },
      ),
      rt.api<{ session?: { id: string }; error?: string }>(
        `/api/sessions/${sessionId}/continue-in-workspace`,
        {
          method: 'POST',
          body: JSON.stringify({
            workspaceId: targetWorkspaceId,
            archiveSource: true,
          }),
        },
      ),
    ]);
    const statuses = [c1.status, c2.status].sort();
    assert.deepEqual(statuses, [201, 409]);
  },
);
