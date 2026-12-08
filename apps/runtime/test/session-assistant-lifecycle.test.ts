import assert from 'node:assert/strict';
import { mkdir, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import {
  connectTestWs,
  createTestRuntime,
  startFakeModelServer,
  streamFakeText,
  streamFakeToolCall,
} from './helpers.js';
import {
  decideApproval,
  registerProvider,
  waitCompleted,
} from './policy-helpers.js';
import type { SessionDetailDto } from '../src/agent/session-types.js';

type Runtime = Awaited<ReturnType<typeof createTestRuntime>>;
type Ws = Awaited<ReturnType<typeof connectTestWs>>;

async function createAssistant(
  rt: Runtime,
  name: string,
  modelId: string,
  prompt: string,
  skillIds: string[] | null = null,
) {
  const result = await rt.api<{ assistant: { id: string } }>(
    '/api/assistants',
    {
      method: 'POST',
      body: JSON.stringify({
        name,
        modelProvider: 'fake-provider',
        modelId,
        systemPrompt: prompt,
        skillIds,
      }),
    },
  );
  assert.equal(result.status, 201);
  return result.body.assistant.id;
}

async function sendTurn(
  rt: Runtime,
  ws: Ws,
  sid: string,
  count: number,
  input: object,
) {
  const result = await rt.api('/api/sessions/' + sid + '/messages', {
    method: 'POST',
    body: JSON.stringify(input),
  });
  assert.equal(result.status, 202);
  await waitCompleted(ws, sid, 'completed', count);
  const detail = await rt.api<SessionDetailDto>('/api/sessions/' + sid);
  assert.equal(detail.status, 200);
  return detail.body;
}

async function selectAssistant(
  rt: Runtime,
  sid: string,
  assistantId: string | null,
  status = 200,
) {
  const result = await rt.api('/api/sessions/' + sid, {
    method: 'PATCH',
    body: JSON.stringify({ assistantId }),
  });
  assert.equal(result.status, status);
}

async function assertInheritedDeletion(
  rt: Runtime,
  ws: Ws,
  sid: string,
  b: string,
  requests: string[],
) {
  const fourth = await sendTurn(rt, ws, sid, 3, {
    text: 'inherit again',
    modelProvider: null,
    modelId: null,
    thinkingLevel: null,
  });
  assert.equal(fourth.session.modelOverrideId, null);
  assert.equal(fourth.session.modelId, 'model-a');
  const deleted = await rt.api('/api/assistants/' + b, { method: 'DELETE' });
  assert.equal(deleted.status, 204);
  const fifth = await sendTurn(rt, ws, sid, 4, { text: 'after delete' });
  assert.equal(fifth.session.assistantId, 'builtin-default');
  assert.equal(
    fifth.messages.filter((m) => m.role === 'assistant').at(-1)?.assistantName,
    '默认助手',
  );
  assert.ok(!requests[4].includes('PROMPT_GAMMA_UNIQUE'));
  assert.equal(
    new Set(fifth.messages.map((m) => m.id)).size,
    fifth.messages.length,
  );
  const reload = await rt.api('/api/resources/reload', { method: 'POST' });
  assert.equal(reload.status, 200);
  const reloaded = (await rt.api<SessionDetailDto>('/api/sessions/' + sid))
    .body;
  assert.deepEqual(reloaded.messages, fifth.messages);
}

void test(
  'switch and edit assistant, preserve history, inherit model or retain explicit override',
  { timeout: 40_000 },
  async (t) => {
    const model = await startFakeModelServer(t);
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl, {
      models: [
        { id: 'model-a', name: 'Model A' },
        { id: 'model-b', name: 'Model B' },
      ],
    });
    const a = await createAssistant(
      rt,
      'Assistant A',
      'model-a',
      'PROMPT_ALPHA_UNIQUE',
    );
    const b = await createAssistant(
      rt,
      'Assistant B',
      'model-b',
      'PROMPT_BETA_UNIQUE',
    );
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());
    const submitted = await rt.api<SessionDetailDto>('/api/sessions/submit', {
      method: 'POST',
      body: JSON.stringify({ text: 'first turn', assistantId: a }),
    });
    assert.equal(submitted.status, 201);
    const sid = submitted.body.session.id;
    assert.equal(submitted.body.session.modelOverrideId, null);
    await waitCompleted(ws, sid);
    const before = (await rt.api<SessionDetailDto>('/api/sessions/' + sid))
      .body;
    assert.equal(before.session.modelId, 'model-a');
    assert.equal(
      before.messages.find((m) => m.role === 'assistant')?.assistantName,
      'Assistant A',
    );

    await selectAssistant(rt, sid, 'missing-assistant', 400);
    await selectAssistant(rt, sid, b);
    const second = await sendTurn(rt, ws, sid, 1, { text: 'second turn' });
    assert.equal(second.session.id, sid);
    assert.equal(second.session.assistantId, b);
    assert.equal(second.session.modelId, 'model-b');
    assert.equal(second.session.modelOverrideId, null);
    assert.deepEqual(
      second.messages.slice(0, before.messages.length),
      before.messages,
    );
    assert.equal(
      second.messages.filter((m) => m.role === 'assistant').at(-1)
        ?.assistantName,
      'Assistant B',
    );
    assert.ok(model.requests[1].includes('PROMPT_BETA_UNIQUE'));
    assert.ok(!model.requests[1].includes('PROMPT_ALPHA_UNIQUE'));

    const edited = await rt.api('/api/assistants/' + b, {
      method: 'PATCH',
      body: JSON.stringify({
        name: 'Assistant B edited',
        systemPrompt: 'PROMPT_GAMMA_UNIQUE',
        modelId: 'model-a',
      }),
    });
    assert.equal(edited.status, 200);
    const third = await sendTurn(rt, ws, sid, 2, {
      text: 'third turn',
      modelProvider: 'fake-provider',
      modelId: 'model-b',
    });
    assert.equal(third.session.modelOverrideId, 'model-b');
    assert.equal(third.session.modelId, 'model-b');
    assert.ok(model.requests[2].includes('PROMPT_GAMMA_UNIQUE'));
    assert.ok(!model.requests[2].includes('PROMPT_BETA_UNIQUE'));
    assert.deepEqual(
      third.messages
        .filter((m) => m.role === 'assistant')
        .map((m) => m.assistantName),
      ['Assistant A', 'Assistant B', 'Assistant B edited'],
    );

    await assertInheritedDeletion(rt, ws, sid, b, model.requests);
  },
);

async function createSkillFixtures(rt: Runtime) {
  const skillsRoot = join(rt.dataDir, 'agent', 'skills');
  for (const name of ['alpha-skill', 'beta-skill']) {
    const dir = join(skillsRoot, name);
    await mkdir(dir, { recursive: true });
    await writeFile(
      join(dir, 'SKILL.md'),
      '---\nname: ' +
        name +
        '\ndescription: ' +
        name +
        ' fixture\n---\nInstructions.',
    );
  }
  const catalog = await rt.api<{
    resources: { skills: Array<{ id: string; name: string }> };
  }>('/api/resources');
  const alpha = catalog.body.resources.skills.find(
    (s) => s.name === 'alpha-skill',
  );
  const beta = catalog.body.resources.skills.find(
    (s) => s.name === 'beta-skill',
  );
  assert.ok(alpha && beta);
  return { alpha, beta };
}

void test(
  'assistant edits during approval do not alter the accepted turn; next turn applies new skills',
  { timeout: 30_000 },
  async (t) => {
    const model = await startFakeModelServer(t, (res, n) => {
      if (n === 1)
        streamFakeToolCall(
          res,
          'write',
          { path: 'approved.txt', content: 'ok' },
          'approval-1',
        );
      else return streamFakeText(res);
    });
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const { alpha, beta } = await createSkillFixtures(rt);
    const a = await createAssistant(
      rt,
      'Busy assistant',
      'fake-text',
      'BUSY_ORIGINAL_PROMPT',
      [alpha.id],
    );
    const b = await createAssistant(
      rt,
      'Other assistant',
      'fake-text',
      'OTHER_PROMPT',
      [beta.id],
    );
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());
    const submitted = await rt.api<SessionDetailDto>('/api/sessions/submit', {
      method: 'POST',
      body: JSON.stringify({
        text: 'approval test',
        assistantId: a,
        approvalPolicy: 'always',
      }),
    });
    assert.equal(submitted.status, 201);
    const sid = submitted.body.session.id;
    await ws.waitFor(
      (e) => e.type === 'approval.requested' && e.approval.sessionId === sid,
    );
    await selectAssistant(rt, sid, b, 409);
    assert.equal(
      (await rt.api('/api/assistants/' + a, { method: 'DELETE' })).status,
      409,
    );
    assert.equal(
      (
        await rt.api('/api/assistants/' + a, {
          method: 'PATCH',
          body: JSON.stringify({
            systemPrompt: 'BUSY_UPDATED_PROMPT',
            skillIds: [beta.id],
          }),
        })
      ).status,
      200,
    );
    await decideApproval(rt, ws, sid, 'approval-1', 'allow');
    await waitCompleted(ws, sid);
    assert.ok(model.requests[1].includes('BUSY_ORIGINAL_PROMPT'));
    assert.ok(!model.requests[1].includes('BUSY_UPDATED_PROMPT'));
    const next = await sendTurn(rt, ws, sid, 1, { text: 'after edit' });
    assert.equal(next.session.assistantId, a);
    assert.ok(model.requests[2].includes('BUSY_UPDATED_PROMPT'));
    assert.ok(model.requests[2].includes('beta-skill'));
    assert.ok(!model.requests[2].includes('alpha-skill'));
    const commands = await rt.api<{
      commands: Array<{ command: string; source: string }>;
    }>('/api/commands?sessionId=' + sid);
    assert.deepEqual(
      commands.body.commands
        .filter((c) => c.source === 'skill')
        .map((c) => c.command),
      ['/skill:beta-skill'],
    );
  },
);
