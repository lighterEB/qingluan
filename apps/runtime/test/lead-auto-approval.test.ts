import assert from 'node:assert/strict';
import { writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import type { RuntimeWsEvent } from '../src/transport/events.js';
import {
  connectTestWs,
  createTestRuntime,
  startFakeModelServer,
  streamFakeText,
  streamFakeToolCall,
} from './helpers.js';
import { registerProvider, submitSession } from './policy-helpers.js';

const timeout = { timeout: 25_000 };

function asAutoApprovedEvent(
  event: RuntimeWsEvent,
): Extract<RuntimeWsEvent, { type: 'tool.auto_approved' }> {
  assert.equal(event.type, 'tool.auto_approved');
  return event;
}

function asApprovalRequestedEvent(
  event: RuntimeWsEvent,
): Extract<RuntimeWsEvent, { type: 'approval.requested' }> {
  assert.equal(event.type, 'approval.requested');
  return event;
}

void test(
  'auto-approval rules CRUD seeds defaults, rejects redlines/chaining, and persists lead_auto policy',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    const rulesResp = await rt.api<{
      rules: Array<{ id: string; pattern: string; enabled: boolean }>;
      redlines: Array<{ id: string; label: string }>;
    }>('/api/auto-approval/rules');
    assert.equal(rulesResp.status, 200);
    assert.ok(rulesResp.body.rules.some((r) => r.pattern === 'git status'));
    assert.ok(rulesResp.body.redlines.length >= 5);

    const badRedline = await rt.api('/api/auto-approval/rules', {
      method: 'POST',
      body: JSON.stringify({ pattern: 'git push --force' }),
    });
    assert.equal(badRedline.status, 400);

    const badChain = await rt.api('/api/auto-approval/rules', {
      method: 'POST',
      body: JSON.stringify({ pattern: 'echo hi && rm -rf /' }),
    });
    assert.equal(badChain.status, 400);

    const added = await rt.api<{ rule: { id: string; pattern: string } }>(
      '/api/auto-approval/rules',
      { method: 'POST', body: JSON.stringify({ pattern: 'echo' }) },
    );
    assert.equal(added.status, 201);

    const toggled = await rt.api<{ rule: { enabled: boolean } }>(
      `/api/auto-approval/rules/${added.body.rule.id}`,
      { method: 'PATCH', body: JSON.stringify({ enabled: false }) },
    );
    assert.equal(toggled.body.rule.enabled, false);

    const deleted = await rt.api(
      `/api/auto-approval/rules/${added.body.rule.id}`,
      { method: 'DELETE' },
    );
    assert.equal(deleted.status, 204);

    const setGlobal = await rt.api<{ settings: { approvalPolicy: string } }>(
      '/api/settings',
      {
        method: 'PATCH',
        body: JSON.stringify({ approvalPolicy: 'lead_auto' }),
      },
    );
    assert.equal(setGlobal.status, 200);
    assert.equal(setGlobal.body.settings.approvalPolicy, 'lead_auto');
  },
);

void test(
  'lead_auto auto-approves whitelisted commands and audits in timeline history',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    await writeFile(join(rt.workspaceDir, 'note.txt'), 'hello auto\n', 'utf8');
    await rt.api('/api/auto-approval/rules', {
      method: 'POST',
      body: JSON.stringify({ pattern: 'echo' }),
    });
    const createdWs = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      {
        method: 'POST',
        body: JSON.stringify({ name: 'auto-ws', path: rt.workspaceDir }),
      },
    );
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const model = await startFakeModelServer(t, async (res, reqNo) => {
      if (reqNo === 1) {
        return streamFakeToolCall(
          res,
          'bash',
          { command: 'echo hello-lead-auto' },
          'call-auto-echo',
        );
      }
      return streamFakeText(res, ['检查完成。']);
    });
    await registerProvider(rt, model.baseUrl);

    const session = await submitSession(rt, {
      text: '测试自动审批放行',
      workspaceId: createdWs.body.workspace.id,
      approvalPolicy: 'lead_auto',
    });
    const sid = session.body.session.id;

    const autoEv = asAutoApprovedEvent(
      await ws.waitFor(
        (ev) => ev.type === 'tool.auto_approved' && ev.sessionId === sid,
      ),
    );
    assert.match(autoEv.reason, /echo/);

    await ws.waitFor(
      (ev) =>
        ev.type === 'session.status' &&
        ev.sessionId === sid &&
        ev.status === 'completed',
    );
    const detail = await rt.api<{
      messages: Array<{
        toolCalls?: Array<{
          id: string;
          autoApproved?: boolean;
          autoApprovalReason?: string;
        }>;
      }>;
    }>(`/api/sessions/${sid}`);
    const echoCall = detail.body.messages
      .flatMap((m) => m.toolCalls ?? [])
      .find((c) => c.id === 'call-auto-echo');
    assert.equal(echoCall?.autoApproved, true);
    assert.match(echoCall?.autoApprovalReason ?? '', /echo/);
  },
);

void test(
  'lead_auto blocks chained commands and redline commands even with whitelisted prefix',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    await rt.api('/api/auto-approval/rules', {
      method: 'POST',
      body: JSON.stringify({ pattern: 'echo' }),
    });
    const createdWs = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      {
        method: 'POST',
        body: JSON.stringify({ name: 'guard-ws', path: rt.workspaceDir }),
      },
    );
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const model = await startFakeModelServer(t, async (res, reqNo) => {
      if (reqNo === 1) {
        return streamFakeToolCall(
          res,
          'bash',
          { command: 'echo hi && uname' },
          'call-chain',
        );
      }
      if (reqNo === 2) {
        return streamFakeToolCall(
          res,
          'bash',
          { command: 'git push --force origin main' },
          'call-redline',
        );
      }
      return streamFakeText(res, ['边界拦截完成。']);
    });
    await registerProvider(rt, model.baseUrl);

    const session = await submitSession(rt, {
      text: '测试红线与串接拦截',
      workspaceId: createdWs.body.workspace.id,
      approvalPolicy: 'lead_auto',
    });
    const sid = session.body.session.id;

    const chainReq = asApprovalRequestedEvent(
      await ws.waitFor(
        (ev) =>
          ev.type === 'approval.requested' &&
          ev.approval.sessionId === sid &&
          ev.approval.toolCallId === 'call-chain',
      ),
    );
    assert.equal(chainReq.approval.suggestedWhitelistPattern, undefined);
    await rt.api(
      `/api/sessions/${sid}/approvals/${chainReq.approval.approvalId}`,
      {
        method: 'POST',
        body: JSON.stringify({ decision: 'deny', reason: '拒绝串接命令' }),
      },
    );

    const redlineReq = asApprovalRequestedEvent(
      await ws.waitFor(
        (ev) =>
          ev.type === 'approval.requested' &&
          ev.approval.sessionId === sid &&
          ev.approval.toolCallId === 'call-redline',
      ),
    );
    assert.equal(redlineReq.approval.isRedline, true);
    const badWl = await rt.api(
      `/api/sessions/${sid}/approvals/${redlineReq.approval.approvalId}`,
      {
        method: 'POST',
        body: JSON.stringify({ decision: 'allow', addToWhitelist: true }),
      },
    );
    assert.equal(badWl.status, 400);
    await rt.api(
      `/api/sessions/${sid}/approvals/${redlineReq.approval.approvalId}`,
      {
        method: 'POST',
        body: JSON.stringify({ decision: 'deny' }),
      },
    );
    await ws.waitFor(
      (ev) =>
        ev.type === 'session.status' &&
        ev.sessionId === sid &&
        ev.status === 'completed',
    );
  },
);

void test(
  'allow with addToWhitelist persists rule so subsequent matching command auto-approves',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    const createdWs = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      {
        method: 'POST',
        body: JSON.stringify({ name: 'wl-ws', path: rt.workspaceDir }),
      },
    );
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const model = await startFakeModelServer(t, async (res, reqNo) => {
      if (reqNo === 1) {
        return streamFakeToolCall(res, 'bash', { command: 'uname -s' }, 'u-1');
      }
      if (reqNo === 2) {
        return streamFakeToolCall(res, 'bash', { command: 'uname -m' }, 'u-2');
      }
      return streamFakeText(res, ['两次 uname 完成。']);
    });
    await registerProvider(rt, model.baseUrl);

    const session = await submitSession(rt, {
      text: '查询系统信息',
      workspaceId: createdWs.body.workspace.id,
      approvalPolicy: 'lead_auto',
    });
    const sid = session.body.session.id;

    const req = asApprovalRequestedEvent(
      await ws.waitFor(
        (ev) =>
          ev.type === 'approval.requested' && ev.approval.sessionId === sid,
      ),
    );
    assert.equal(req.approval.suggestedWhitelistPattern, 'uname');

    const resolved = await rt.api(
      `/api/sessions/${sid}/approvals/${req.approval.approvalId}`,
      {
        method: 'POST',
        body: JSON.stringify({ decision: 'allow', addToWhitelist: true }),
      },
    );
    assert.equal(resolved.status, 200);

    const secondAuto = asAutoApprovedEvent(
      await ws.waitFor(
        (ev) =>
          ev.type === 'tool.auto_approved' &&
          ev.sessionId === sid &&
          ev.toolCallId === 'u-2',
      ),
    );
    assert.equal(secondAuto.rulePattern, 'uname');

    await ws.waitFor(
      (ev) =>
        ev.type === 'session.status' &&
        ev.sessionId === sid &&
        ev.status === 'completed',
    );
  },
);
