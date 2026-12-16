import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
  connectTestWs,
  createTestRuntime,
  startFakeModelServer,
  streamFakeText,
  streamFakeToolCall,
} from './helpers.js';
import { registerProvider, submitSession } from './policy-helpers.js';

const timeout = { timeout: 25_000 };

void test(
  'unified role pool seeds 8 builtin roles, persists delegation metadata, and manages pipelines',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    const listed = await rt.api<{
      assistants: Array<{
        id: string;
        name: string;
        icon: string;
        isBuiltin: boolean;
        canBePrimary: boolean;
        canBeDelegated: boolean;
        allowedTools: string[] | null;
      }>;
    }>('/api/assistants');
    assert.equal(listed.status, 200);
    assert.equal(listed.body.assistants.length, 8);
    const reviewer = listed.body.assistants.find(
      (a) => a.id === 'builtin-reviewer',
    );
    assert.ok(reviewer);
    assert.deepEqual(reviewer.allowedTools, ['read', 'grep', 'find', 'ls']);

    const createdRole = await rt.api<{
      assistant: {
        id: string;
        canBePrimary: boolean;
        canBeDelegated: boolean;
        maxConcurrency: number;
      };
    }>('/api/assistants', {
      method: 'POST',
      body: JSON.stringify({
        name: '安全审计员',
        icon: 'reviewer',
        canBePrimary: false,
        canBeDelegated: true,
        maxConcurrency: 2,
        allowedTools: ['read', 'grep'],
      }),
    });
    assert.equal(createdRole.status, 201);
    assert.equal(createdRole.body.assistant.canBePrimary, false);
    assert.equal(createdRole.body.assistant.canBeDelegated, true);
    assert.equal(createdRole.body.assistant.maxConcurrency, 2);

    const pipes = await rt.api<{
      pipelines: Array<{ id: string; name: string; isBuiltin: boolean }>;
    }>('/api/pipelines');
    assert.equal(pipes.status, 200);
    assert.equal(pipes.body.pipelines.length, 2);

    const createdPipe = await rt.api<{
      pipeline: { id: string; name: string };
    }>('/api/pipelines', {
      method: 'POST',
      body: JSON.stringify({
        name: '自定义双人核验',
        steps: [
          {
            roleId: 'builtin-architect',
            label: '设计',
            promptTemplate: '规划：{{input}}',
          },
          {
            roleId: 'builtin-reviewer',
            label: '复核',
            promptTemplate: '复核：{{previous}}',
          },
        ],
      }),
    });
    assert.equal(createdPipe.status, 201);

    const rejectBuiltinDel = await rt.api(
      '/api/pipelines/builtin-plan-implement-review',
      { method: 'DELETE' },
    );
    assert.equal(rejectBuiltinDel.status, 400);

    const del = await rt.api(`/api/pipelines/${createdPipe.body.pipeline.id}`, {
      method: 'DELETE',
    });
    assert.equal(del.status, 204);
  },
);

void test(
  'delegate tool spawns isolated in-process subagent, emits WS lifecycle, and runs multi-step pipeline',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    const model = await startFakeModelServer(t, async (res, reqNo, body) => {
      if (reqNo === 1) {
        return streamFakeToolCall(
          res,
          'delegate',
          {
            roleId: 'builtin-reviewer',
            task: '检查模块边界',
            context: '仅做静态审查',
          },
          'call-delegate-1',
        );
      }
      if (body.includes('检查模块边界')) {
        return streamFakeText(res, ['子代理审查结论：未发现高危缺陷。']);
      }
      if (body.includes('规划：')) {
        return streamFakeText(res, ['方案：保持最小变更。']);
      }
      if (body.includes('复核：')) {
        return streamFakeText(res, ['复核通过：方案符合规范。']);
      }
      return streamFakeText(res, ['主代理已汇总子代理结论。']);
    });
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const session = await submitSession(rt, {
      text: '请委派代码评审检查模块边界',
      approvalPolicy: 'full_access',
    });
    await ws.waitFor(
      (ev) =>
        ev.type === 'session.status' &&
        ev.sessionId === session.body.session.id &&
        ev.status === 'completed',
    );

    const runs = await rt.api<{
      runs: Array<{ roleId: string; status: string; output?: string }>;
    }>(`/api/sessions/${session.body.session.id}/subagents`);
    assert.equal(runs.status, 200);
    assert.equal(runs.body.runs.length, 1);
    assert.equal(runs.body.runs[0].roleId, 'builtin-reviewer');
    assert.equal(runs.body.runs[0].status, 'completed');
    assert.match(runs.body.runs[0].output ?? '', /未发现高危缺陷/);

    // Execute a 2-step pipeline with explicit handoff ({{previous}})
    const pipe = await rt.api<{ pipeline: { id: string } }>('/api/pipelines', {
      method: 'POST',
      body: JSON.stringify({
        name: '双步验收流',
        steps: [
          {
            roleId: 'builtin-architect',
            label: '设计',
            promptTemplate: '规划：{{input}}',
          },
          {
            roleId: 'builtin-reviewer',
            label: '复核',
            promptTemplate: '复核：{{previous}}',
          },
        ],
      }),
    });
    const ran = await rt.api<{
      runs: Array<{ status: string; stepLabel?: string }>;
      finalOutput: string;
    }>(
      `/api/sessions/${session.body.session.id}/pipelines/${pipe.body.pipeline.id}/run`,
      {
        method: 'POST',
        body: JSON.stringify({ input: '优化侧栏导航' }),
      },
    );
    assert.equal(ran.status, 200);
    assert.equal(ran.body.runs.length, 2);
    assert.equal(ran.body.runs[0].status, 'completed');
    assert.equal(ran.body.runs[1].status, 'completed');
    assert.match(ran.body.finalOutput, /复核通过/);
  },
);
