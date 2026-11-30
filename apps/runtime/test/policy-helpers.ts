import assert from 'node:assert/strict';

import { connectTestWs, createTestRuntime } from './helpers.js';

export async function registerProvider(
  rt: Awaited<ReturnType<typeof createTestRuntime>>,
  baseUrl: string,
): Promise<void> {
  const response = await rt.api('/api/providers', {
    method: 'POST',
    body: JSON.stringify({
      id: 'fake-provider',
      name: 'Fake Provider',
      api: 'openai-completions',
      baseUrl,
      apiKey: 'fake-key',
      models: [
        {
          id: 'fake-text',
          name: 'Fake Text',
          reasoning: false,
          contextWindow: 8192,
          maxTokens: 256,
        },
      ],
    }),
  });
  assert.equal(response.status, 201);
}

export async function submitSession(
  rt: Awaited<ReturnType<typeof createTestRuntime>>,
  options: { text: string; approvalPolicy?: string; workspaceId?: string },
) {
  return rt.api<{
    session: {
      id: string;
      cwd: string;
      approvalPolicy: string | null;
      workspaceId: string | null;
    };
    messages: Array<{ id: string; role: string; text: string }>;
  }>('/api/sessions/submit', {
    method: 'POST',
    body: JSON.stringify({
      ...options,
      modelProvider: 'fake-provider',
      modelId: 'fake-text',
    }),
  });
}

export async function decideApproval(
  rt: Awaited<ReturnType<typeof createTestRuntime>>,
  ws: Awaited<ReturnType<typeof connectTestWs>>,
  sessionId: string,
  toolCallId: string,
  decision: 'allow' | 'deny',
): Promise<void> {
  const requested = await ws.waitFor(
    (event) =>
      event.type === 'approval.requested' &&
      event.approval.sessionId === sessionId &&
      event.approval.toolCallId === toolCallId,
  );
  if (requested.type !== 'approval.requested') {
    throw new Error('审批事件类型不匹配');
  }
  const result = await rt.api(
    `/api/sessions/${sessionId}/approvals/${requested.approval.approvalId}`,
    { method: 'POST', body: JSON.stringify({ decision }) },
  );
  assert.equal(result.status, 200);
}

export async function waitCompleted(
  ws: Awaited<ReturnType<typeof connectTestWs>>,
  sessionId: string,
): Promise<void> {
  await ws.waitFor(
    (event) =>
      event.type === 'session.status' &&
      event.sessionId === sessionId &&
      event.status === 'completed',
  );
}
