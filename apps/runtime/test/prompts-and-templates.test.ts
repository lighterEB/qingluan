import assert from 'node:assert/strict';
import { mkdir, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import {
  connectTestWs,
  createTestRuntime,
  startFakeModelServer,
  streamFakeText,
} from './helpers.js';
import { registerProvider, submitSession } from './policy-helpers.js';

const timeout = { timeout: 25_000 };

void test(
  'global prompts and personal AGENTS.md persist, compose in preview, and reach model requests alongside assistant prompt',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    await writeFile(
      join(rt.workspaceDir, 'AGENTS.md'),
      'PROJECT-RULE-ALPHA: keep modules compact.\n',
      'utf8',
    );
    const createdWs = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      {
        method: 'POST',
        body: JSON.stringify({ name: 'prompt-ws', path: rt.workspaceDir }),
      },
    );
    const wsId = createdWs.body.workspace.id;

    const updated = await rt.api<{
      global: { appendSystem: string; personalRules: string };
    }>('/api/prompts/global', {
      method: 'PUT',
      body: JSON.stringify({
        appendSystem: 'GLOBAL-APPEND-RULE: answer in Simplified Chinese.',
        personalRules: 'PERSONAL-PREF-RULE: prefer direct conclusions.',
      }),
    });
    assert.equal(updated.status, 200);
    assert.match(updated.body.global.appendSystem, /GLOBAL-APPEND-RULE/);

    const createdAssistant = await rt.api<{ assistant: { id: string } }>(
      '/api/assistants',
      {
        method: 'POST',
        body: JSON.stringify({
          name: '代码复核员',
          systemPrompt: 'ROLE-RULE-BETA: focus on edge cases.',
        }),
      },
    );
    const assistantId = createdAssistant.body.assistant.id;

    const preview = await rt.api<{
      preview: {
        layers: Array<{ kind: string; content: string }>;
        composedPreview: string;
        totalChars: number;
      };
    }>(`/api/prompts/preview?workspaceId=${wsId}&assistantId=${assistantId}`);
    assert.equal(preview.status, 200);
    const kinds = preview.body.preview.layers.map((l) => l.kind);
    assert.ok(kinds.includes('append_system'));
    assert.ok(kinds.includes('personal_rules'));
    assert.ok(kinds.includes('project_context'));
    assert.ok(kinds.includes('assistant_prompt'));

    const model = await startFakeModelServer(t, (res) =>
      streamFakeText(res, ['提示词分层生效。']),
    );
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const session = await rt.api<{ session: { id: string } }>(
      '/api/sessions/submit',
      {
        method: 'POST',
        body: JSON.stringify({
          text: '检查当前规则',
          workspaceId: wsId,
          assistantId,
          modelProvider: 'fake-provider',
          modelId: 'fake-text',
        }),
      },
    );
    assert.equal(session.status, 201);
    await ws.waitFor(
      (ev) =>
        ev.type === 'session.status' &&
        ev.sessionId === session.body.session.id &&
        ev.status === 'completed',
    );

    const requestBody = JSON.parse(model.requests[0]) as {
      messages: Array<{ role: string; content: string }>;
    };
    const systemText = requestBody.messages
      .filter((m) => m.role === 'system')
      .map((m) => m.content)
      .join('\n');
    assert.match(systemText, /GLOBAL-APPEND-RULE/);
    assert.match(systemText, /PERSONAL-PREF-RULE/);
    assert.match(systemText, /PROJECT-RULE-ALPHA/);
    assert.match(systemText, /ROLE-RULE-BETA/);
  },
);

void test(
  'prompt templates CRUD populates /api/commands, respects project trust, and expands via Pi on submit',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    const projectPromptsDir = join(rt.workspaceDir, '.pi', 'prompts');
    await mkdir(projectPromptsDir, { recursive: true });
    await writeFile(
      join(projectPromptsDir, 'projcheck.md'),
      '---\ndescription: "项目级检查模板"\n---\nRun project check for $@\n',
      'utf8',
    );
    const createdWs = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      {
        method: 'POST',
        body: JSON.stringify({ name: 'tpl-ws', path: rt.workspaceDir }),
      },
    );
    const wsId = createdWs.body.workspace.id;
    const bad = await rt.api('/api/prompts/templates', {
      method: 'POST',
      body: JSON.stringify({ name: 'compact', content: 'conflict' }),
    });
    assert.equal(bad.status, 400);

    const created = await rt.api<{
      template: { name: string; command: string; argumentHint?: string };
    }>('/api/prompts/templates', {
      method: 'POST',
      body: JSON.stringify({
        name: 'review',
        description: '审查代码改动',
        argumentHint: '[重点]',
        content: '请审查变更，重点关注：${1:-边界与安全}。',
      }),
    });
    assert.equal(created.status, 201);
    assert.equal(created.body.template.command, '/review');
    assert.equal(created.body.template.argumentHint, '[重点]');

    const untrustedCmds = await rt.api<{
      commands: Array<{ command: string; source: string }>;
    }>(`/api/commands?workspaceId=${wsId}`);
    assert.ok(
      untrustedCmds.body.commands.some(
        (c) => c.command === '/review' && c.source === 'prompt',
      ),
    );
    assert.ok(
      !untrustedCmds.body.commands.some((c) => c.command === '/projcheck'),
    );

    await rt.api(`/api/workspaces/${wsId}/trust`, {
      method: 'PUT',
      body: JSON.stringify({ decision: 'trust' }),
    });
    const trustedCmds = await rt.api<{
      commands: Array<{ command: string; scope?: string }>;
    }>(`/api/commands?workspaceId=${wsId}`);
    assert.ok(
      trustedCmds.body.commands.some(
        (c) => c.command === '/projcheck' && c.scope === 'workspace',
      ),
    );

    // Submit `/review 性能瓶颈` -> Pi expands template before reaching model!
    const model = await startFakeModelServer(t, (res) =>
      streamFakeText(res, ['模板已展开。']),
    );
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const session = await submitSession(rt, {
      text: '/review 性能瓶颈',
      workspaceId: wsId,
    });
    await ws.waitFor(
      (ev) =>
        ev.type === 'session.status' &&
        ev.sessionId === session.body.session.id &&
        ev.status === 'completed',
    );
    const reqPayload = JSON.parse(model.requests[0]) as {
      messages: Array<{ role: string; content: unknown }>;
    };
    const userPayload = JSON.stringify(
      reqPayload.messages.filter((m) => m.role === 'user'),
    );
    assert.match(userPayload, /请审查变更，重点关注：性能瓶颈。/);

    // Delete user template
    const del = await rt.api('/api/prompts/templates/review', {
      method: 'DELETE',
    });
    assert.equal(del.status, 204);
  },
);
