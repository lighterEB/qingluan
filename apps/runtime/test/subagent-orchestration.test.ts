import assert from 'node:assert/strict';
import { join } from 'node:path';
import { setTimeout as delay } from 'node:timers/promises';
import { test } from 'node:test';

import { ApprovalGate } from '../src/agent/approval-gate.js';
import { executeChildSubagentSession } from '../src/agent/subagent-runner.js';
import type { AssistantRecord } from '../src/database/assistant-store.js';
import { WsHub } from '../src/transport/ws-hub.js';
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

const timeout = { timeout: 25_000 };

function reviewerRole(): AssistantRecord {
  const now = new Date().toISOString();
  return {
    id: 'builtin-reviewer',
    name: '代码评审',
    description: '',
    icon: 'reviewer',
    systemPrompt: '',
    modelProvider: null,
    modelId: null,
    thinkingLevel: null,
    skillIds: null,
    allowedTools: ['read', 'grep', 'find', 'ls'],
    mcpServers: null,
    canBePrimary: true,
    canBeDelegated: true,
    maxConcurrency: 3,
    maxCostUsd: null,
    roleCategory: 'engineering',
    isBuiltin: true,
    createdAt: now,
    updatedAt: now,
  };
}

function markerTask(body: string, name: string): string | undefined {
  return new RegExp(`${name}_([a-z0-9-]+)`).exec(body)?.[1];
}

void test(
  'CR-001 nested delegation from four concurrent top-level subagents does not deadlock and keeps cap 4',
  timeout,
  async (t) => {
    let activeRequests = 0;
    let maxConcurrent = 0;
    const model = await startFakeModelServer(t, async (res, _n, body) => {
      activeRequests += 1;
      maxConcurrent = Math.max(maxConcurrent, activeRequests);
      try {
        const childId = markerTask(body, 'CHILD_TASK');
        if (childId) {
          await delay(80);
          await streamFakeText(res, [`CHILD_OK_${childId}`]);
          return;
        }
        const parentId = markerTask(body, 'PARENT_TASK');
        if (parentId && body.includes(`CHILD_OK_${parentId}`)) {
          await streamFakeText(res, [`PARENT_DONE_${parentId}`]);
          return;
        }
        streamFakeToolCall(
          res,
          'delegate',
          {
            roleId: 'builtin-reviewer',
            task: `CHILD_TASK_${parentId}`,
          },
          `delegate-${parentId}`,
        );
      } finally {
        activeRequests -= 1;
      }
    });
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl, {
      maxTokens: 1024,
      contextWindow: 16384,
    });
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());
    const parent = await submitSession(rt, {
      text: '父会话准备',
      approvalPolicy: 'full_access',
    });
    assert.equal(parent.status, 201);
    const sid = parent.body.session.id;
    await waitCompleted(ws, sid);

    const launches = [1, 2, 3, 4].map((index) =>
      rt.api<{ run: { status: string; output?: string } }>(
        `/api/sessions/${sid}/subagents`,
        {
          method: 'POST',
          body: JSON.stringify({
            roleId: 'builtin-default',
            task: `PARENT_TASK_${index}`,
          }),
        },
      ),
    );
    try {
      const responses = await Promise.race([
        Promise.all(launches),
        delay(10_000).then(() => {
          throw new Error('嵌套子代理调度死锁：10 秒内未完成');
        }),
      ]);
      for (const response of responses) {
        assert.equal(response.status, 200);
        assert.equal(response.body.run.status, 'completed');
      }
      assert.ok(maxConcurrent <= 4, `并发请求数 ${maxConcurrent} 超过上限 4`);
    } finally {
      await rt.api(`/api/sessions/${sid}/stop`, { method: 'POST' });
    }
  },
);

void test(
  'CR-001 stopping a session cancels all queued waiters and releases slots for later work',
  timeout,
  async (t) => {
    const seen: string[] = [];
    const model = await startFakeModelServer(t, async (res, _n, body) => {
      const tag = /SLOW_TASK_([\da-z-]+)/.exec(body)?.[1] ?? '';
      seen.push(tag);
      await delay(tag === 'after' ? 10 : 4000);
      await streamFakeText(res, [`DONE_${tag}`]);
    });
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());
    const parent = await submitSession(rt, {
      text: '父会话',
      approvalPolicy: 'full_access',
    });
    const sid = parent.body.session.id;
    await waitCompleted(ws, sid);

    const running = [1, 2, 3, 4, 5, 6].map((index) =>
      rt.api<{ run: { id: string; status: string; task: string } }>(
        `/api/sessions/${sid}/subagents`,
        {
          method: 'POST',
          body: JSON.stringify({
            roleId: 'builtin-reviewer',
            task: `SLOW_TASK_${index}`,
          }),
        },
      ),
    );
    await delay(300);
    await rt.api(`/api/sessions/${sid}/stop`, { method: 'POST' });
    const responses = await Promise.race([
      Promise.all(running),
      delay(4000).then(() => {
        throw new Error('停止后仍有等待者未释放');
      }),
    ]);
    assert.equal(responses.length, 6);
    for (const response of responses) {
      assert.equal(response.status, 200);
      assert.equal(response.body.run.status, 'cancelled');
    }

    const after = await rt.api<{ run: { status: string; output?: string } }>(
      `/api/sessions/${sid}/subagents`,
      {
        method: 'POST',
        body: JSON.stringify({
          roleId: 'builtin-reviewer',
          task: 'SLOW_TASK_after',
        }),
      },
    );
    assert.equal(after.status, 200);
    assert.equal(after.body.run.status, 'completed');
  },
);

void test(
  'CR-002 aborts during initialization and prompt before model output completes',
  timeout,
  async (t) => {
    const model = await startFakeModelServer(t, async (res, _n, body) => {
      if (body.includes('CANCEL_PROMPT_MARKER')) {
        await delay(300);
        await streamFakeText(res, ['不应收到']);
        return;
      }
      await streamFakeText(res, ['测试']);
    });
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const deps = {
      agentDir: join(rt.dataDir, 'agent'),
      providerService: rt.server.providerService,
      approvalGate: new ApprovalGate(),
      wsHub: new WsHub(),
    };
    const baseParams = {
      parentSessionId: 'parent-session',
      cwd: rt.workspaceDir,
      isWorkspaceSession: false,
      isProjectTrusted: false,
      role: reviewerRole(),
      extraExtensions: [],
      getPolicy: () => 'full_access' as const,
      listAutoApprovalRules: () => [],
    };
    // 1) 调用前已取消：不进入模型请求
    const preAborted = new AbortController();
    preAborted.abort();
    await assert.rejects(
      executeChildSubagentSession(deps, {
        ...baseParams,
        runId: 'cancel-init-pre',
        task: 'CANCEL_INIT_MARKER',
        signal: preAborted.signal,
      }),
      /取消/,
    );

    // 2) 初始化扩展加载期间触发取消（确定性，不依赖主机速度）：释放会话且不发模型请求
    const initHookController = new AbortController();
    await assert.rejects(
      executeChildSubagentSession(deps, {
        ...baseParams,
        runId: 'cancel-init-hook',
        task: 'CANCEL_INIT_MARKER',
        signal: initHookController.signal,
        extraExtensions: [
          () => {
            initHookController.abort();
          },
        ],
      }),
      /取消/,
    );

    // 3) 首个事件循环切片立即取消
    const immediateController = new AbortController();
    const immediatePromise = executeChildSubagentSession(deps, {
      ...baseParams,
      runId: 'cancel-init-immediate',
      task: 'CANCEL_INIT_MARKER',
      signal: immediateController.signal,
    });
    setImmediate(() => immediateController.abort());
    await assert.rejects(immediatePromise, /取消/);

    assert.equal(
      model.requests.filter((body) => body.includes('CANCEL_INIT_MARKER'))
        .length,
      0,
    );

    const promptController = new AbortController();
    const promptPromise = executeChildSubagentSession(deps, {
      ...baseParams,
      runId: 'cancel-prompt',
      task: 'CANCEL_PROMPT_MARKER',
      signal: promptController.signal,
    });
    const deadline = Date.now() + 3000;
    while (
      !model.requests.some((body) => body.includes('CANCEL_PROMPT_MARKER')) &&
      Date.now() < deadline
    ) {
      await delay(10);
    }
    assert.ok(
      model.requests.some((body) => body.includes('CANCEL_PROMPT_MARKER')),
    );
    promptController.abort();
    await assert.rejects(promptPromise, /取消/);
  },
);

void test(
  'CR-002 cancels queued run before slot acquisition and releases waiter',
  timeout,
  async (t) => {
    const model = await startFakeModelServer(t, async (res, _n, body) => {
      const tag = /CANCEL_TASK_([\da-z-]+)/.exec(body)?.[1] ?? '';
      await delay(tag.startsWith('blocker') ? 500 : 0);
      await streamFakeText(res, [`OK_${tag}`]);
    });
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());
    const parent = await submitSession(rt, {
      text: '父会话',
      approvalPolicy: 'full_access',
    });
    const sid = parent.body.session.id;
    await waitCompleted(ws, sid);

    const blockers = [1, 2, 3, 4].map((i) =>
      rt.api(`/api/sessions/${sid}/subagents`, {
        method: 'POST',
        body: JSON.stringify({
          roleId: 'builtin-reviewer',
          task: `CANCEL_TASK_blocker-${i}`,
        }),
      }),
    );
    await delay(150);
    const queuedPromise = rt.api<{ run: { id: string; status: string } }>(
      `/api/sessions/${sid}/subagents`,
      {
        method: 'POST',
        body: JSON.stringify({
          roleId: 'builtin-reviewer',
          task: 'CANCEL_TASK_queued',
        }),
      },
    );
    await delay(50);
    const list = await rt.api<{
      runs: Array<{ id: string; task: string; status: string }>;
    }>(`/api/sessions/${sid}/subagents`);
    const queued = list.body.runs.find(
      (run) => run.task === 'CANCEL_TASK_queued' && run.status === 'queued',
    );
    assert.ok(queued);
    await rt.api(`/api/sessions/${sid}/subagents/${queued.id}/cancel`, {
      method: 'POST',
    });
    const queuedResult = await queuedPromise;
    assert.equal(queuedResult.body.run.status, 'cancelled');
    assert.equal(
      model.requests.filter((body) => body.includes('CANCEL_TASK_queued'))
        .length,
      0,
    );
    await Promise.all(blockers);
  },
);

void test(
  'CR-004 finished runs remain display history and session deletion clears scheduling state',
  timeout,
  async (t) => {
    const model = await startFakeModelServer(t, async (res, _n, body) => {
      if (body.includes('RUN_HISTORY_MARKER')) {
        await streamFakeText(res, ['历史输出']);
        return;
      }
      await streamFakeText(res, ['父回复']);
    });
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());
    const parent = await submitSession(rt, {
      text: '父会话',
      approvalPolicy: 'full_access',
    });
    const sid = parent.body.session.id;
    await waitCompleted(ws, sid);
    const ran = await rt.api(`/api/sessions/${sid}/subagents`, {
      method: 'POST',
      body: JSON.stringify({
        roleId: 'builtin-reviewer',
        task: 'RUN_HISTORY_MARKER',
      }),
    });
    assert.equal(ran.status, 200);
    const orchestrator = rt.server.coordinator.orchestrator;
    assert.equal(orchestrator.listForSession(sid).length, 1);
    assert.equal(rt.server.coordinator.getActiveTaskCount(), 0);

    const deleted = await rt.api(`/api/sessions/${sid}`, { method: 'DELETE' });
    assert.equal(deleted.status, 204);
    assert.equal(orchestrator.listForSession(sid).length, 0);
  },
);
