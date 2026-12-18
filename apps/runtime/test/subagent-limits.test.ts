import assert from 'node:assert/strict';
import { readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { setTimeout as delay } from 'node:timers/promises';
import { test } from 'node:test';

import {
  connectTestWs,
  createTestRuntime,
  startFakeModelServer,
  streamFakeText,
} from './helpers.js';
import {
  registerProvider,
  submitSession,
  waitCompleted,
} from './policy-helpers.js';

const timeout = { timeout: 25_000 };

void test(
  'CR-023 enforces per-role maxConcurrency without blocking other roles',
  timeout,
  async (t) => {
    let activeLimited = 0;
    let maxLimited = 0;
    let overlapWithOther = false;
    const model = await startFakeModelServer(t, async (res, _n, body) => {
      if (body.includes('ROLE_CAP_LIMITED')) {
        activeLimited += 1;
        maxLimited = Math.max(maxLimited, activeLimited);
        try {
          await delay(140);
          await streamFakeText(res, ['LIMITED_OK']);
        } finally {
          activeLimited -= 1;
        }
        return;
      }
      if (body.includes('ROLE_CAP_OTHER')) {
        if (activeLimited > 0) overlapWithOther = true;
        await delay(140);
        await streamFakeText(res, ['OTHER_OK']);
        return;
      }
      await streamFakeText(res, ['READY']);
    });

    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const created = await rt.api<{ assistant: { id: string } }>(
      '/api/assistants',
      {
        method: 'POST',
        body: JSON.stringify({
          name: '单并发专家',
          canBeDelegated: true,
          maxConcurrency: 1,
        }),
      },
    );
    assert.equal(created.status, 201);
    const limitedRoleId = created.body.assistant.id;

    const parent = await submitSession(rt, {
      text: '父会话',
      approvalPolicy: 'full_access',
    });
    const sid = parent.body.session.id;
    await waitCompleted(ws, sid);

    const runs = await Promise.all([
      rt.api<{ run: { status: string } }>(`/api/sessions/${sid}/subagents`, {
        method: 'POST',
        body: JSON.stringify({
          roleId: limitedRoleId,
          task: 'ROLE_CAP_LIMITED_1',
        }),
      }),
      rt.api<{ run: { status: string } }>(`/api/sessions/${sid}/subagents`, {
        method: 'POST',
        body: JSON.stringify({
          roleId: limitedRoleId,
          task: 'ROLE_CAP_LIMITED_2',
        }),
      }),
      rt.api<{ run: { status: string } }>(`/api/sessions/${sid}/subagents`, {
        method: 'POST',
        body: JSON.stringify({
          roleId: 'builtin-reviewer',
          task: 'ROLE_CAP_OTHER',
        }),
      }),
    ]);

    for (const r of runs) {
      assert.equal(r.status, 200);
      assert.equal(r.body.run.status, 'completed');
    }
    assert.equal(
      maxLimited,
      1,
      `同角色并发达到 ${maxLimited}，应受 maxConcurrency=1 限制`,
    );
    assert.equal(overlapWithOther, true, '其他角色应与单并发角色并行执行');
  },
);

function streamToolCallWithUsage(
  res: import('node:http').ServerResponse,
): void {
  res.writeHead(200, { 'content-type': 'text/event-stream' });
  res.write(
    `data: ${JSON.stringify({
      id: 'cmpl-cost-1',
      object: 'chat.completion.chunk',
      choices: [
        {
          index: 0,
          delta: {
            role: 'assistant',
            tool_calls: [
              {
                index: 0,
                id: 'call-cost-1',
                type: 'function',
                function: {
                  name: 'ls',
                  arguments: JSON.stringify({ path: '.' }),
                },
              },
            ],
          },
          finish_reason: 'tool_calls',
        },
      ],
      usage: { prompt_tokens: 20, completion_tokens: 5, total_tokens: 25 },
    })}\n\n`,
  );
  res.write('data: [DONE]\n\n');
  res.end();
}

void test(
  'CR-023 aborts and fails subagent when cumulative cost exceeds role maxCostUsd',
  timeout,
  async (t) => {
    let turns = 0;
    const model = await startFakeModelServer(t, async (res, _n, body) => {
      if (body.includes('COST_CAP_TASK')) {
        turns += 1;
        if (turns === 1) {
          streamToolCallWithUsage(res);
          return;
        }
        await streamFakeText(res, ['不应执行第二轮']);
        return;
      }
      await streamFakeText(res, ['READY']);
    });

    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const modelsPath = join(rt.dataDir, 'agent', 'models.json');
    const raw = JSON.parse(await readFile(modelsPath, 'utf8')) as {
      providers: Record<
        string,
        { models?: Array<{ id: string; cost?: Record<string, number> }> }
      >;
    };
    const fakeModel = raw.providers['fake-provider']?.models?.[0];
    assert.ok(fakeModel);
    fakeModel.cost = {
      input: 1_000_000,
      output: 1_000_000,
      cacheRead: 0,
      cacheWrite: 0,
    };
    await writeFile(modelsPath, JSON.stringify(raw, null, 2));
    await rt.server.providerService.modelRuntime.refresh();

    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const created = await rt.api<{ assistant: { id: string } }>(
      '/api/assistants',
      {
        method: 'POST',
        body: JSON.stringify({
          name: '低预算专家',
          canBeDelegated: true,
          maxCostUsd: 0.01,
        }),
      },
    );
    assert.equal(created.status, 201);

    const parent = await submitSession(rt, {
      text: '父会话',
      approvalPolicy: 'full_access',
    });
    const sid = parent.body.session.id;
    await waitCompleted(ws, sid);

    const run = await rt.api<{
      run: { status: string; errorMessage?: string };
    }>(`/api/sessions/${sid}/subagents`, {
      method: 'POST',
      body: JSON.stringify({
        roleId: created.body.assistant.id,
        task: 'COST_CAP_TASK',
      }),
    });
    assert.equal(run.status, 200);
    assert.equal(run.body.run.status, 'failed');
    assert.match(run.body.run.errorMessage ?? '', /超出角色上限/);
    assert.equal(turns, 1, '超出预算后应立即中止，不得继续后续轮次');
  },
);
