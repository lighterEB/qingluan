import assert from 'node:assert/strict';
import { mkdir, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import type { CommandCatalogItem } from '../src/agent/command-catalog.js';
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

async function setupSkillWorkspace(
  rt: Awaited<ReturnType<typeof createTestRuntime>>,
  skillName: string,
  skillBody: string,
): Promise<string> {
  const wsRes = await rt.api<{ workspace: { id: string } }>('/api/workspaces', {
    method: 'POST',
    body: JSON.stringify({ path: rt.workspaceDir }),
  });
  assert.equal(wsRes.status, 201);
  const skillDir = join(rt.workspaceDir, '.pi', 'skills', skillName);
  await mkdir(skillDir, { recursive: true });
  await writeFile(
    join(skillDir, 'SKILL.md'),
    `---\nname: ${skillName}\ndescription: 示例技能\n---\n${skillBody}\n`,
  );
  return wsRes.body.workspace.id;
}

void test(
  '命令目录按项目可信状态加载并由 Pi 展开技能',
  { timeout: 15000 },
  async (t) => {
    const model = await startFakeModelServer(t, (res) =>
      streamFakeText(res, ['已收到']),
    );
    const rt = await createTestRuntime(t);
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const skillName = 'qingluan-stage-4b2-test-skill';
    const skillBody = 'Fixture skill instructions for the current request.';
    const workspaceId = await setupSkillWorkspace(rt, skillName, skillBody);
    const skillCommand = `/skill:${skillName}`;
    const draftUrl = `/api/commands?workspaceId=${workspaceId}`;
    const getCommands = async (url: string) =>
      (await rt.api<{ commands: CommandCatalogItem[] }>(url)).body.commands;

    const draft = await getCommands(draftUrl);
    for (const [command, available] of [
      ['/new', true],
      ['/name', false],
      ['/compact', false],
    ] as const) {
      assert.equal(
        draft.find((item) => item.command === command)?.available,
        available,
      );
    }
    assert.equal(
      draft.some((item) => item.command === skillCommand),
      false,
    );

    const created = await submitSession(rt, {
      text: '开始工作区会话',
      workspaceId,
    });
    assert.equal(created.status, 201);
    const sessionId = created.body.session.id;
    await waitCompleted(ws, sessionId);

    const sessionUrl = `/api/commands?sessionId=${sessionId}`;
    assert.equal(
      (await getCommands(sessionUrl)).some(
        (item) => item.command === skillCommand,
      ),
      false,
    );
    const trustRes = await rt.api(`/api/workspaces/${workspaceId}/trust`, {
      method: 'PUT',
      body: JSON.stringify({ decision: 'trust' }),
    });
    assert.equal(trustRes.status, 200);

    const trustedDraft = await getCommands(draftUrl);
    assert.deepEqual(
      trustedDraft.find((item) => item.command === skillCommand),
      {
        name: `skill:${skillName}`,
        command: skillCommand,
        description: '示例技能',
        source: 'skill',
        scope: 'workspace',
        available: true,
      },
    );
    const trustedSession = await getCommands(sessionUrl);
    assert.equal(
      trustedSession.find((item) => item.command === '/name')?.available,
      true,
    );
    assert.ok(trustedSession.some((item) => item.command === skillCommand));

    await writeFile(join(rt.workspaceDir, 'input.txt'), '技能需要的文件内容');
    const msgRes = await rt.api(`/api/sessions/${sessionId}/messages`, {
      method: 'POST',
      body: JSON.stringify({
        text: skillCommand,
        fileRefs: ['input.txt'],
      }),
    });
    assert.equal(msgRes.status, 202);
    await waitCompleted(ws, sessionId, 'completed', 1);
    assert.ok(model.requests.at(-1)?.includes(skillBody));
    assert.ok(model.requests.at(-1)?.includes('技能需要的文件内容'));
  },
);
