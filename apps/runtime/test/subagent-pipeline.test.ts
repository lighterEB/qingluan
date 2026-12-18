import assert from 'node:assert/strict';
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
  'CR-005 pipeline template substitutes input and previous once without re-expanding user tokens',
  timeout,
  async (t) => {
    const model = await startFakeModelServer(t, async (res, _n, body) => {
      if (body.includes('第二步：')) {
        await streamFakeText(res, ['流水线完成']);
        return;
      }
      if (body.includes('第一步：')) {
        await streamFakeText(res, ['第一步输出']);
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
    const pipeline = await rt.api<{ pipeline: { id: string } }>(
      '/api/pipelines',
      {
        method: 'POST',
        body: JSON.stringify({
          name: '模板字面量测试',
          steps: [
            {
              roleId: 'builtin-reviewer',
              label: '第一步',
              promptTemplate: '第一步：{{input}}',
            },
            {
              roleId: 'builtin-reviewer',
              label: '第二步',
              promptTemplate: '第二步：{{input}} || {{previous}}',
            },
          ],
        }),
      },
    );
    assert.equal(pipeline.status, 201);
    model.requests.length = 0;
    const rawInput = '原文 {{previous}} 与 $&';
    const ran = await rt.api<{ runs: Array<{ status: string }> }>(
      `/api/sessions/${sid}/pipelines/${pipeline.body.pipeline.id}/run`,
      {
        method: 'POST',
        body: JSON.stringify({ input: rawInput }),
      },
    );
    assert.equal(ran.status, 200);
    assert.equal(ran.body.runs.length, 2);
    assert.equal(ran.body.runs[0]?.status, 'completed');
    assert.equal(ran.body.runs[1]?.status, 'completed');
    assert.ok(
      model.requests[0]?.includes('第一步：原文 {{previous}} 与 $&'),
      model.requests[0],
    );
    assert.ok(
      model.requests[1]?.includes(
        '第二步：原文 {{previous}} 与 $& || [第一步]\\n第一步输出',
      ),
      model.requests[1],
    );
  },
);
