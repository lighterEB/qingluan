import assert from 'node:assert/strict';
import { mkdtemp, rm } from 'node:fs/promises';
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
  'CR-017 subagent respects role explicit model, parent model, global default and disabled models',
  { timeout: 30_000 },
  async (t) => {
    const requestedModels: string[] = [];
    const mock = await startFakeModelServer(t, (res, _n, body) => {
      try {
        const parsed = JSON.parse(body) as { model?: string };
        if (parsed.model) requestedModels.push(parsed.model);
      } catch {
        // ignore
      }
      return streamFakeText(res, ['subagent ok']);
    });
    const rt = await createTestRuntime(t);
    await registerProvider(rt, mock.baseUrl, {
      id: 'fake-provider',
      models: [
        { id: 'model-a', name: 'Model A' },
        { id: 'model-b', name: 'Model B' },
      ],
    });
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    // Disable model-a and set parent session on model-b -> subagent must NOT pick disabled model-a!
    const toggle = await rt.api('/api/models/fake-provider/model-a', {
      method: 'PATCH',
      body: JSON.stringify({ enabled: false }),
    });
    assert.equal(toggle.status, 200);

    const created = await rt.api<{ session: { id: string } }>(
      '/api/sessions/submit',
      {
        method: 'POST',
        body: JSON.stringify({
          text: 'parent turn',
          modelProvider: 'fake-provider',
          modelId: 'model-b',
        }),
      },
    );
    assert.equal(created.status, 201);
    const sessionId = created.body.session.id;
    await waitCompleted(ws, sessionId);

    requestedModels.length = 0;
    const sub = await rt.api<{ run: { status: string } }>(
      `/api/sessions/${sessionId}/subagents`,
      {
        method: 'POST',
        body: JSON.stringify({
          roleId: 'builtin-reviewer',
          task: 'review parent model usage',
        }),
      },
    );
    assert.equal(sub.status, 200);
    assert.equal(sub.body.run.status, 'completed');
    assert.deepEqual(requestedModels, ['model-b']);

    // Role with explicit disabled model fails explicitly instead of silently falling back
    const badRole = await rt.api<{ assistant: { id: string } }>(
      '/api/assistants',
      {
        method: 'POST',
        body: JSON.stringify({
          name: '禁用模型角色',
          description: 'test',
          systemPrompt: 'test',
          modelProvider: 'fake-provider',
          modelId: 'model-a',
          canBeDelegated: true,
        }),
      },
    );
    assert.equal(badRole.status, 201);
    const failedSub = await rt.api<{
      run: { status: string; errorMessage?: string };
    }>(`/api/sessions/${sessionId}/subagents`, {
      method: 'POST',
      body: JSON.stringify({
        roleId: badRole.body.assistant.id,
        task: 'should fail because explicit model is disabled',
      }),
    });
    assert.equal(failedSub.status, 200);
    assert.equal(failedSub.body.run.status, 'failed');
  },
);

void test(
  'CR-020 rejects starting subagent/pipeline on archived or missing-workspace sessions while keeping snapshot readable',
  { timeout: 30_000 },
  async (t) => {
    const mock = await startFakeModelServer(t, (res) =>
      streamFakeText(res, ['hello']),
    );
    const rt = await createTestRuntime(t);
    await registerProvider(rt, mock.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const wsDir = await mkdtemp(join(tmpdir(), 'qingluan-cr020-'));
    const wsRes = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      {
        method: 'POST',
        body: JSON.stringify({ path: wsDir, name: 'CR020WS' }),
      },
    );
    assert.equal(wsRes.status, 201);

    const created = await rt.api<{ session: { id: string } }>(
      '/api/sessions/submit',
      {
        method: 'POST',
        body: JSON.stringify({
          text: 'initial',
          workspaceId: wsRes.body.workspace.id,
          modelProvider: 'fake-provider',
          modelId: 'fake-text',
        }),
      },
    );
    assert.equal(created.status, 201);
    const sessionId = created.body.session.id;
    await waitCompleted(ws, sessionId);

    // Archive session
    const archived = await rt.api(`/api/sessions/${sessionId}`, {
      method: 'PATCH',
      body: JSON.stringify({ archived: true }),
    });
    assert.equal(archived.status, 200);

    // Snapshot GET still succeeds
    const snap = await rt.api(`/api/sessions/${sessionId}/subagents`);
    assert.equal(snap.status, 200);

    // Starting subagent on archived session returns 409 session_archived
    const subArchived = await rt.api<{ error: string }>(
      `/api/sessions/${sessionId}/subagents`,
      {
        method: 'POST',
        body: JSON.stringify({ roleId: 'builtin-reviewer', task: 'blocked' }),
      },
    );
    assert.equal(subArchived.status, 409);
    assert.equal(subArchived.body.error, 'session_archived');

    // Unarchive then remove workspace directory -> returns 409 workspace_missing
    await rt.api(`/api/sessions/${sessionId}`, {
      method: 'PATCH',
      body: JSON.stringify({ archived: false }),
    });
    await rm(wsDir, { recursive: true, force: true });

    const subMissing = await rt.api<{ error: string }>(
      `/api/sessions/${sessionId}/subagents`,
      {
        method: 'POST',
        body: JSON.stringify({
          roleId: 'builtin-reviewer',
          task: 'missing ws',
        }),
      },
    );
    assert.equal(subMissing.status, 409);
    assert.equal(subMissing.body.error, 'workspace_missing');
  },
);

void test(
  'CR-033 defers prompt reload for busy session until settle; CR-035 & CR-036 count reservations and await subagent shutdown',
  { timeout: 30_000 },
  async (t) => {
    let releaseTurn!: () => void;
    const turnGate = new Promise<void>((resolve) => {
      releaseTurn = resolve;
    });
    let callCount = 0;
    const mock = await startFakeModelServer(t, async (res) => {
      callCount += 1;
      if (callCount === 1) await turnGate;
      await streamFakeText(res, [`reply-${callCount}`]);
    });
    const rt = await createTestRuntime(t);
    await registerProvider(rt, mock.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const created = await rt.api<{ session: { id: string } }>(
      '/api/sessions/submit',
      {
        method: 'POST',
        body: JSON.stringify({
          text: 'long running turn',
          modelProvider: 'fake-provider',
          modelId: 'fake-text',
        }),
      },
    );
    assert.equal(created.status, 201);
    const sessionId = created.body.session.id;

    // CR-035: active task count is >= 1 while busy
    assert.ok(rt.server.coordinator.getActiveTaskCount() >= 1);

    // CR-033: trigger prompts reload while session is busy -> marks pendingReload, does NOT disrupt active turn
    await rt.server.coordinator.notifyPromptsChanged();
    const managedMap = (
      rt.server.coordinator as unknown as {
        managed: Map<string, unknown>;
      }
    ).managed;
    assert.ok(managedMap.has(sessionId));

    // Finish turn -> settled hook disposes stale runtime automatically so next turn loads fresh config
    releaseTurn();
    await waitCompleted(ws, sessionId);
    // Allow microtask dispose to complete
    await new Promise((resolve) => setTimeout(resolve, 60));
    assert.equal(managedMap.has(sessionId), false);
    assert.equal(rt.server.coordinator.getActiveTaskCount(), 0);

    // CR-036: after coordinator.disposeAll(), orchestrator rejects new tasks cleanly
    await rt.server.coordinator.disposeAll();
    const afterShutdown = await rt.api<{ error: string }>(
      `/api/sessions/${sessionId}/subagents`,
      {
        method: 'POST',
        body: JSON.stringify({
          roleId: 'builtin-reviewer',
          task: 'after close',
        }),
      },
    );
    assert.equal(afterShutdown.status, 503);
    assert.equal(afterShutdown.body.error, 'runtime_shutting_down');
  },
);

void test(
  'CR-028 subagent reads live workspace trust state when trust changes after session open',
  { timeout: 30_000 },
  async (t) => {
    const mock = await startFakeModelServer(t, (res) =>
      streamFakeText(res, ['trusted-check-ok']),
    );
    const rt = await createTestRuntime(t);
    await registerProvider(rt, mock.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const wsDir = await mkdtemp(join(tmpdir(), 'qingluan-cr028-'));
    const wsRes = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      {
        method: 'POST',
        body: JSON.stringify({ path: wsDir, name: 'CR028WS' }),
      },
    );
    assert.equal(wsRes.status, 201);
    const workspaceId = wsRes.body.workspace.id;

    const created = await rt.api<{ session: { id: string } }>(
      '/api/sessions/submit',
      {
        method: 'POST',
        body: JSON.stringify({
          text: 'open before trust',
          workspaceId,
          modelProvider: 'fake-provider',
          modelId: 'fake-text',
        }),
      },
    );
    assert.equal(created.status, 201);
    const sessionId = created.body.session.id;
    await waitCompleted(ws, sessionId);

    const observedTrust: boolean[] = [];
    const orch = rt.server.coordinator.orchestrator;
    const origRun = orch.runSubagent.bind(orch);
    orch.runSubagent = async (input) => {
      observedTrust.push(
        input.getIsProjectTrusted
          ? input.getIsProjectTrusted()
          : input.isProjectTrusted,
      );
      return origRun(input);
    };

    await rt.api(`/api/sessions/${sessionId}/subagents`, {
      method: 'POST',
      body: JSON.stringify({ roleId: 'builtin-reviewer', task: 'check 1' }),
    });
    assert.deepEqual(observedTrust, [false]);

    const grant = await rt.api(`/api/workspaces/${workspaceId}/trust`, {
      method: 'PUT',
      body: JSON.stringify({ decision: 'trust' }),
    });
    assert.equal(grant.status, 200);
    await rt.api(`/api/sessions/${sessionId}/subagents`, {
      method: 'POST',
      body: JSON.stringify({ roleId: 'builtin-reviewer', task: 'check 2' }),
    });
    assert.deepEqual(observedTrust, [false, true]);

    const revoke = await rt.api(`/api/workspaces/${workspaceId}/trust`, {
      method: 'PUT',
      body: JSON.stringify({ decision: 'deny' }),
    });
    assert.equal(revoke.status, 200);
    await rt.api(`/api/sessions/${sessionId}/subagents`, {
      method: 'POST',
      body: JSON.stringify({ roleId: 'builtin-reviewer', task: 'check 3' }),
    });
    assert.deepEqual(observedTrust, [false, true, false]);
  },
);
