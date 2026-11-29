import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
  connectTestWs,
  createTestRuntime,
  startFakeModelServer,
  streamFakeText,
} from './helpers.js';

const timeout = { timeout: 25_000 };

void test(
  'mutating JSON routes reject absent and ill-typed request bodies',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    const invalidRequests = [
      { path: '/api/sessions/submit', method: 'POST' },
      {
        path: '/api/sessions/submit',
        method: 'POST',
        body: JSON.stringify({ text: 12 }),
      },
      {
        path: '/api/sessions/session-1',
        method: 'PATCH',
        body: JSON.stringify({ title: 12 }),
      },
      {
        path: '/api/sessions/session-1/messages',
        method: 'POST',
        body: JSON.stringify({ text: false }),
      },
      {
        path: '/api/sessions/session-1/approvals/approval-1',
        method: 'POST',
        body: JSON.stringify({}),
      },
      {
        path: '/api/sessions/session-1/continue-in-workspace',
        method: 'POST',
        body: JSON.stringify({ archiveSource: true }),
      },
      {
        path: '/api/sessions/session-1/fork',
        method: 'POST',
        body: JSON.stringify({ entryId: 12 }),
      },
      {
        path: '/api/sessions/session-1/compact',
        method: 'POST',
        body: JSON.stringify({ instructions: 12 }),
      },
      { path: '/api/providers', method: 'POST' },
      {
        path: '/api/providers/provider-1',
        method: 'PATCH',
        body: JSON.stringify({ enabled: 'yes' }),
      },
      { path: '/api/providers/provider-1/api-key', method: 'PUT' },
      {
        path: '/api/providers/provider-1/models',
        method: 'POST',
        body: JSON.stringify({ id: 'model-1' }),
      },
      {
        path: '/api/models/provider-1/model-1',
        method: 'PATCH',
        body: JSON.stringify({ enabled: 'yes' }),
      },
      {
        path: '/api/settings',
        method: 'PATCH',
        body: JSON.stringify({ approvalPolicy: false }),
      },
      { path: '/api/workspaces', method: 'POST' },
      { path: '/api/workspaces/workspace-1/trust', method: 'PUT' },
    ];

    for (const request of invalidRequests) {
      const response = await rt.api<{ error: string }>(request.path, {
        method: request.method,
        ...(request.body ? { body: request.body } : {}),
      });
      assert.equal(response.status, 400, request.path);
      assert.equal(response.body.error, 'bad_request', request.path);
    }

    const wrongContentType = await rt.api<{ error: string }>(
      '/api/sessions/submit',
      {
        method: 'POST',
        body: JSON.stringify({ text: 'wrong content type' }),
        headers: { 'content-type': 'text/plain' },
      },
    );
    assert.equal(wrongContentType.status, 400);
    assert.equal(wrongContentType.body.error, 'bad_request');
  },
);

void test(
  'request schemas retain optional bodies and domain validation errors',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);

    const absentForkBody = await rt.api<{ error: string }>(
      '/api/sessions/missing-session/fork',
      { method: 'POST' },
    );
    assert.equal(absentForkBody.status, 404);
    assert.equal(absentForkBody.body.error, 'session_not_found');

    const absentCompactBody = await rt.api<{ error: string }>(
      '/api/sessions/missing-session/compact',
      { method: 'POST' },
    );
    assert.equal(absentCompactBody.status, 404);
    assert.equal(absentCompactBody.body.error, 'session_not_found');

    const emptyMessage = await rt.api<{ error: string }>(
      '/api/sessions/submit',
      { method: 'POST', body: JSON.stringify({ text: '' }) },
    );
    assert.equal(emptyMessage.status, 400);
    assert.equal(emptyMessage.body.error, 'empty_message');

    const invalidPolicy = await rt.api<{ error: string }>('/api/settings', {
      method: 'PATCH',
      body: JSON.stringify({ approvalPolicy: 'invalid' }),
    });
    assert.equal(invalidPolicy.status, 400);
    assert.equal(invalidPolicy.body.error, 'invalid_policy');

    const nullPolicy = await rt.api<{ error: string }>('/api/settings', {
      method: 'PATCH',
      body: JSON.stringify({ approvalPolicy: null }),
    });
    assert.equal(nullPolicy.status, 400);
    assert.equal(nullPolicy.body.error, 'invalid_policy');

    const nullResourcePolicy = await rt.api<{ error: string }>(
      '/api/settings',
      {
        method: 'PATCH',
        body: JSON.stringify({ projectResourcePolicy: null }),
      },
    );
    assert.equal(nullResourcePolicy.status, 400);
    assert.equal(nullResourcePolicy.body.error, 'invalid_policy');

    const invalidAttachment = await rt.api<{ error: string }>(
      '/api/sessions/submit',
      {
        method: 'POST',
        body: JSON.stringify({
          text: '检查附件',
          attachments: [
            {
              name: 'image.png',
              kind: 'image',
              mimeType: 'image/png',
              data: 'eA==',
              size: 1,
            },
          ],
        }),
      },
    );
    assert.equal(invalidAttachment.status, 400);
    assert.equal(invalidAttachment.body.error, 'unsupported_attachment');

    const invalidPath = await rt.api<{ error: string }>('/api/workspaces', {
      method: 'POST',
      body: JSON.stringify({ path: ' ' }),
    });
    assert.equal(invalidPath.status, 400);
    assert.equal(invalidPath.body.error, 'invalid_path');

    const createdWorkspace = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      {
        method: 'POST',
        body: JSON.stringify({ path: rt.workspaceDir }),
      },
    );
    const invalidTrustDecision = await rt.api<{ error: string }>(
      `/api/workspaces/${createdWorkspace.body.workspace.id}/trust`,
      { method: 'PUT', body: JSON.stringify({ decision: 'invalid' }) },
    );
    assert.equal(invalidTrustDecision.status, 400);
    assert.equal(invalidTrustDecision.body.error, 'invalid_trust_decision');

    const missingTrustDecision = await rt.api<{ error: string }>(
      `/api/workspaces/${createdWorkspace.body.workspace.id}/trust`,
      { method: 'PUT', body: JSON.stringify({}) },
    );
    assert.equal(missingTrustDecision.status, 400);
    assert.equal(missingTrustDecision.body.error, 'invalid_trust_decision');
  },
);

void test(
  'provider connection and API key mutations reject while the provider is busy',
  timeout,
  async (t) => {
    let releaseModel = () => {};
    let signalRequestStarted = () => {};
    const modelGate = new Promise<void>((resolve) => {
      releaseModel = resolve;
    });
    const requestStarted = new Promise<void>((resolve) => {
      signalRequestStarted = resolve;
    });
    const model = await startFakeModelServer(t, async (response) => {
      signalRequestStarted();
      await modelGate;
      await streamFakeText(response);
    });
    const rt = await createTestRuntime(t);

    const createdProvider = await rt.api('/api/providers', {
      method: 'POST',
      body: JSON.stringify({
        id: 'busy-provider',
        name: 'Busy Provider',
        api: 'openai-completions',
        baseUrl: model.baseUrl,
        apiKey: 'fake-key',
        models: [
          {
            id: 'busy-model',
            name: 'Busy Model',
            reasoning: false,
            contextWindow: 8192,
            maxTokens: 256,
          },
        ],
      }),
    });
    assert.equal(createdProvider.status, 201);

    const ws = await connectTestWs(rt.wsUrl, rt.token);
    try {
      await rt.api('/api/sessions/submit', {
        method: 'POST',
        body: JSON.stringify({
          text: 'Keep this request running',
          modelProvider: 'busy-provider',
          modelId: 'busy-model',
        }),
      });
      await requestStarted;

      for (const request of [
        {
          path: '/api/providers/busy-provider',
          method: 'PATCH',
          body: JSON.stringify({ baseUrl: `${model.baseUrl}/changed` }),
        },
        {
          path: '/api/providers/busy-provider/api-key',
          method: 'PUT',
          body: JSON.stringify({ apiKey: 'replacement-key' }),
        },
        {
          path: '/api/providers/busy-provider/api-key',
          method: 'DELETE',
        },
        { path: '/api/providers/busy-provider', method: 'DELETE' },
      ]) {
        const response = await rt.api<{ error: string }>(request.path, {
          method: request.method,
          ...(request.body ? { body: request.body } : {}),
        });
        assert.equal(response.status, 409, request.path);
        assert.equal(response.body.error, 'provider_busy', request.path);
      }
    } finally {
      releaseModel();
      await ws.waitFor(
        (event) =>
          event.type === 'session.status' && event.status === 'completed',
      );
      ws.close();
    }
  },
);
