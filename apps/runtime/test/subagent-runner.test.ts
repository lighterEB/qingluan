import assert from 'node:assert/strict';
import type { ServerResponse } from 'node:http';
import { test } from 'node:test';

import {
  connectTestWs,
  createTestRuntime,
  startFakeModelServer,
  streamFakeText,
  streamFakeToolCall,
  writeSseChunk,
} from './helpers.js';
import {
  registerProvider,
  submitSession,
  waitCompleted,
} from './policy-helpers.js';

const timeout = { timeout: 25_000 };

function streamFakeTextWithUsage(
  response: ServerResponse,
  chunks: readonly string[],
  usage: { prompt: number; completion: number },
): void {
  response.writeHead(200, { 'Content-Type': 'text/event-stream' });
  writeSseChunk(response, { role: 'assistant' });
  for (const text of chunks) writeSseChunk(response, { content: text });
  writeSseChunk(response, {}, 'stop');
  response.write(
    `data: ${JSON.stringify({
      id: 'fake-resp',
      object: 'chat.completion.chunk',
      created: 1,
      model: 'fake-text',
      choices: [],
      usage: {
        prompt_tokens: usage.prompt,
        completion_tokens: usage.completion,
        total_tokens: usage.prompt + usage.completion,
      },
    })}\n\n`,
  );
  response.end('data: [DONE]\n\n');
}

function streamFakeToolCallWithUsage(
  response: ServerResponse,
  name: string,
  input: object,
  id: string,
  usage: { prompt: number; completion: number },
): void {
  response.writeHead(200, { 'Content-Type': 'text/event-stream' });
  writeSseChunk(response, { role: 'assistant' });
  writeSseChunk(response, {
    tool_calls: [
      {
        index: 0,
        id,
        type: 'function',
        function: { name, arguments: JSON.stringify(input) },
      },
    ],
  });
  writeSseChunk(response, {}, 'tool_calls');
  response.write(
    `data: ${JSON.stringify({
      id: 'fake-resp',
      object: 'chat.completion.chunk',
      created: 1,
      model: 'fake-text',
      choices: [],
      usage: {
        prompt_tokens: usage.prompt,
        completion_tokens: usage.completion,
        total_tokens: usage.prompt + usage.completion,
      },
    })}\n\n`,
  );
  response.end('data: [DONE]\n\n');
}

void test(
  'CR-003 reports and accumulates usage for every model call and omits unknown cost',
  timeout,
  async (t) => {
    const model = await startFakeModelServer(t, async (res, _n, body) => {
      if (body.includes('USAGE_SUBAGENT_TASK')) {
        if (body.includes('"role":"tool"')) {
          streamFakeTextWithUsage(res, ['USAGE_OK_SUB'], {
            prompt: 30,
            completion: 10,
          });
          return;
        }
        streamFakeToolCallWithUsage(
          res,
          'read',
          { path: 'README.md' },
          'usage-tool-call',
          { prompt: 30, completion: 10 },
        );
        return;
      }
      if (body.includes('USAGE_OK_SUB')) {
        await streamFakeText(res, ['父代理完成']);
        return;
      }
      if (body.includes('请委派用量测试')) {
        streamFakeToolCall(
          res,
          'delegate',
          { roleId: 'builtin-reviewer', task: 'USAGE_SUBAGENT_TASK' },
          'delegate-usage',
        );
        return;
      }
      await streamFakeText(res, ['默认响应']);
    });
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());
    const parent = await submitSession(rt, {
      text: '请委派用量测试',
      approvalPolicy: 'full_access',
    });
    assert.equal(parent.status, 201);
    const sid = parent.body.session.id;
    await waitCompleted(ws, sid);

    const runs = await rt.api<{
      runs: Array<{
        status: string;
        usage?: {
          input: number;
          output: number;
          totalTokens: number;
        };
        costUsd?: number;
      }>;
    }>(`/api/sessions/${sid}/subagents`);
    assert.equal(runs.status, 200);
    assert.equal(runs.body.runs.length, 1);
    const run = runs.body.runs[0];
    assert.ok(run);
    assert.equal(run.status, 'completed');
    assert.deepEqual(run.usage, {
      input: 60,
      output: 20,
      cacheRead: 0,
      cacheWrite: 0,
      totalTokens: 80,
    });
    assert.equal(run.costUsd, undefined);

    const context = await rt.api<{
      context: {
        stats: {
          inputTokens: number;
          outputTokens: number;
          cost: number | null;
        };
      };
    }>(`/api/sessions/${sid}/context`);
    assert.equal(context.status, 200);
    assert.equal(context.body.context.stats.inputTokens, 90);
    assert.equal(context.body.context.stats.outputTokens, 30);
    assert.equal(context.body.context.stats.cost, null);
  },
);

void test(
  'CR-019 model failure marks subagent failed and blocks later pipeline steps',
  timeout,
  async (t) => {
    const model = await startFakeModelServer(t, async (res, _n, body) => {
      if (body.includes('FAIL_STEP_MARKER')) {
        res.writeHead(400, { 'Content-Type': 'application/json' });
        res.end(
          JSON.stringify({
            error: { message: 'CONTROLLED_MODEL_FAILURE' },
          }),
        );
        return;
      }
      if (body.includes('SECOND_STEP_MARKER')) {
        await streamFakeText(res, ['不应执行第二步']);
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

    const single = await rt.api<{
      run: { status: string; errorMessage?: string; output?: string };
    }>(`/api/sessions/${sid}/subagents`, {
      method: 'POST',
      body: JSON.stringify({
        roleId: 'builtin-reviewer',
        task: 'FAIL_STEP_MARKER single',
      }),
    });
    assert.equal(single.status, 200);
    assert.equal(single.body.run.status, 'failed');
    assert.match(
      single.body.run.errorMessage ?? '',
      /CONTROLLED_MODEL_FAILURE/,
    );
    assert.equal(single.body.run.output, undefined);

    const pipeline = await rt.api<{ pipeline: { id: string } }>(
      '/api/pipelines',
      {
        method: 'POST',
        body: JSON.stringify({
          name: '失败阻断流水线',
          steps: [
            {
              roleId: 'builtin-reviewer',
              label: '失败步骤',
              promptTemplate: 'FAIL_STEP_MARKER：{{input}}',
            },
            {
              roleId: 'builtin-reviewer',
              label: '后续步骤',
              promptTemplate: 'SECOND_STEP_MARKER：{{previous}}',
            },
          ],
        }),
      },
    );
    assert.equal(pipeline.status, 201);
    const ran = await rt.api<{
      runs: Array<{ status: string; errorMessage?: string }>;
      finalOutput: string;
    }>(`/api/sessions/${sid}/pipelines/${pipeline.body.pipeline.id}/run`, {
      method: 'POST',
      body: JSON.stringify({ input: '核验失败状态' }),
    });
    assert.equal(ran.status, 200);
    assert.equal(ran.body.runs.length, 1);
    assert.equal(ran.body.runs[0]?.status, 'failed');
    assert.match(
      ran.body.runs[0]?.errorMessage ?? '',
      /CONTROLLED_MODEL_FAILURE/,
    );
    assert.equal(
      model.requests.filter((body) => body.includes('SECOND_STEP_MARKER'))
        .length,
      0,
    );
  },
);

void test(
  'CR-019 automatic retry intermediate error is not treated as final subagent failure',
  timeout,
  async (t) => {
    let attempts = 0;
    const model = await startFakeModelServer(t, async (res, _n, body) => {
      if (body.includes('RETRY_SUBAGENT_MARKER')) {
        attempts += 1;
        if (attempts === 1) {
          res.writeHead(500, { 'Content-Type': 'application/json' });
          res.end(
            JSON.stringify({
              error: { message: 'TEMP_RETRYABLE_ERROR' },
            }),
          );
          return;
        }
        await streamFakeText(res, ['RETRY_OK']);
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
    const failedOnce = await rt.api<{
      run: { status: string; output?: string; errorMessage?: string };
    }>(`/api/sessions/${sid}/subagents`, {
      method: 'POST',
      body: JSON.stringify({
        roleId: 'builtin-reviewer',
        task: 'RETRY_SUBAGENT_MARKER',
      }),
    });
    assert.equal(failedOnce.status, 200);
    assert.equal(failedOnce.body.run.status, 'completed');
    assert.match(failedOnce.body.run.output ?? '', /RETRY_OK/);
    assert.ok(attempts >= 2);
  },
);
