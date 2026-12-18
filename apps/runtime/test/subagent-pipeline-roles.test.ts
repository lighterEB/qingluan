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

type Runtime = Awaited<ReturnType<typeof createTestRuntime>>;

async function createTestRole(
  rt: Runtime,
  name: string,
  canBeDelegated = true,
): Promise<string> {
  const result = await rt.api<{ assistant: { id: string } }>(
    '/api/assistants',
    {
      method: 'POST',
      body: JSON.stringify({ name, canBeDelegated }),
    },
  );
  assert.equal(result.status, 201);
  return result.body.assistant.id;
}

async function assertPipelineRoleValidation(
  rt: Runtime,
  roleA: string,
  roleB: string,
  nonDelegable: string,
): Promise<string> {
  const invalidMissing = await rt.api('/api/pipelines', {
    method: 'POST',
    body: JSON.stringify({
      name: '无效缺失角色',
      steps: [
        {
          roleId: 'missing-role-id',
          promptTemplate: '{{input}}',
        },
      ],
    }),
  });
  assert.ok(
    invalidMissing.status >= 400 && invalidMissing.status < 500,
    `unexpected status ${invalidMissing.status}`,
  );
  const invalidDelegation = await rt.api('/api/pipelines', {
    method: 'POST',
    body: JSON.stringify({
      name: '无效不可委派',
      steps: [
        {
          roleId: nonDelegable,
          promptTemplate: '{{input}}',
        },
      ],
    }),
  });
  assert.equal(invalidDelegation.status, 400);
  const pipeline = await rt.api<{ pipeline: { id: string } }>(
    '/api/pipelines',
    {
      method: 'POST',
      body: JSON.stringify({
        name: '预检流水线',
        steps: [
          {
            roleId: roleA,
            label: '步骤 A',
            promptTemplate: 'PREFLIGHT_STEP_A_MARKER {{input}}',
          },
          {
            roleId: roleB,
            label: '步骤 B',
            promptTemplate: '步骤 B {{previous}}',
          },
        ],
      }),
    },
  );
  assert.equal(pipeline.status, 201);
  const invalidPatch = await rt.api(
    `/api/pipelines/${pipeline.body.pipeline.id}`,
    {
      method: 'PATCH',
      body: JSON.stringify({
        steps: [
          {
            roleId: nonDelegable,
            promptTemplate: '{{input}}',
          },
        ],
      }),
    },
  );
  assert.equal(invalidPatch.status, 400);
  const blockedDelete = await rt.api<{ error: string }>(
    `/api/assistants/${roleA}`,
    { method: 'DELETE' },
  );
  assert.equal(blockedDelete.status, 409);
  assert.equal(blockedDelete.body.error, 'assistant_referenced_by_pipeline');
  const assistants = await rt.api<{
    assistants: Array<{ id: string }>;
  }>('/api/assistants');
  assert.ok(
    assistants.body.assistants.some((item) => item.id === roleA),
    '被流水线引用的角色不应被删除',
  );
  return pipeline.body.pipeline.id;
}

void test(
  'CR-043 pipeline role references are validated on create, patch, preflight, and assistant deletion',
  timeout,
  async (t) => {
    const model = await startFakeModelServer(t, async (res, _n, body) => {
      if (body.includes('PREFLIGHT_STEP_A_MARKER')) {
        await streamFakeText(res, ['不应执行步骤 A']);
        return;
      }
      await streamFakeText(res, ['父回复']);
    });
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const roleA = await createTestRole(rt, '流水线角色 A');
    const roleB = await createTestRole(rt, '流水线角色 B');
    const nonDelegable = await createTestRole(rt, '不可委派角色', false);
    const pipelineId = await assertPipelineRoleValidation(
      rt,
      roleA,
      roleB,
      nonDelegable,
    );

    const disabledRole = await rt.api(`/api/assistants/${roleB}`, {
      method: 'PATCH',
      body: JSON.stringify({ canBeDelegated: false }),
    });
    assert.equal(disabledRole.status, 200);

    const parent = await submitSession(rt, {
      text: '父会话',
      approvalPolicy: 'full_access',
    });
    const sid = parent.body.session.id;
    await waitCompleted(ws, sid);
    model.requests.length = 0;
    const preflight = await rt.api<{ error?: string }>(
      `/api/sessions/${sid}/pipelines/${pipelineId}/run`,
      {
        method: 'POST',
        body: JSON.stringify({ input: '启动前预检' }),
      },
    );
    assert.equal(preflight.status, 400);
    assert.equal(
      model.requests.filter((body) => body.includes('PREFLIGHT_STEP_A_MARKER'))
        .length,
      0,
    );
  },
);
