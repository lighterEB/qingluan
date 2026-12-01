import assert from 'node:assert/strict';
import { execFile } from 'node:child_process';
import { writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { promisify } from 'node:util';

import { connectTestWs, createTestRuntime } from './helpers.js';

const execFileAsync = promisify(execFile);

export interface RegisterProviderOptions {
  readonly id?: string;
  readonly name?: string;
  readonly modelId?: string;
  readonly modelName?: string;
  readonly contextWindow?: number;
  readonly maxTokens?: number;
  readonly supportsImages?: boolean;
  readonly models?: ReadonlyArray<{
    readonly id: string;
    readonly name: string;
    readonly reasoning?: boolean;
    readonly supportsImages?: boolean;
    readonly contextWindow?: number;
    readonly maxTokens?: number;
  }>;
}

export async function registerProvider(
  rt: Awaited<ReturnType<typeof createTestRuntime>>,
  baseUrl: string,
  options: RegisterProviderOptions = {},
): Promise<void> {
  const models = options.models ?? [
    {
      id: options.modelId ?? 'fake-text',
      name: options.modelName ?? 'Fake Text',
      reasoning: false,
      supportsImages: options.supportsImages ?? false,
      contextWindow: options.contextWindow ?? 8192,
      maxTokens: options.maxTokens ?? 256,
    },
  ];
  const response = await rt.api('/api/providers', {
    method: 'POST',
    body: JSON.stringify({
      id: options.id ?? 'fake-provider',
      name: options.name ?? 'Fake Provider',
      api: 'openai-completions',
      baseUrl,
      apiKey: 'fake-key',
      models: models.map((m) => ({
        reasoning: false,
        contextWindow: 8192,
        maxTokens: 256,
        ...m,
      })),
    }),
  });
  assert.equal(response.status, 201);
}

export async function initGitRepo(
  cwd: string,
  initialFiles: Record<string, string> = { 'tracked.txt': 'tracked content\n' },
): Promise<void> {
  await execFileAsync('git', ['init', '-b', 'main'], { cwd });
  await execFileAsync('git', ['config', 'user.email', 'test@qingluan.local'], {
    cwd,
  });
  await execFileAsync('git', ['config', 'user.name', 'Qingluan Test'], {
    cwd,
  });
  const paths = Object.keys(initialFiles);
  for (const [relPath, content] of Object.entries(initialFiles)) {
    await writeFile(join(cwd, relPath), content);
  }
  await execFileAsync('git', ['add', ...paths], { cwd });
  await execFileAsync('git', ['commit', '-m', 'init'], { cwd });
}

export async function submitSession(
  rt: Awaited<ReturnType<typeof createTestRuntime>>,
  options: {
    text: string;
    approvalPolicy?: string;
    workspaceId?: string;
    modelProvider?: string;
    modelId?: string;
  },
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
      modelProvider: 'fake-provider',
      modelId: 'fake-text',
      ...options,
    }),
  });
}

export async function decideApproval(
  rt: Awaited<ReturnType<typeof createTestRuntime>>,
  ws: Awaited<ReturnType<typeof connectTestWs>>,
  sessionId: string,
  toolCallId: string,
  decision: 'allow' | 'deny',
  reason?: string,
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
    {
      method: 'POST',
      body: JSON.stringify({ decision, ...(reason ? { reason } : {}) }),
    },
  );
  assert.equal(result.status, 200);
}

export async function waitCompleted(
  ws: Awaited<ReturnType<typeof connectTestWs>>,
  sessionId: string,
  status: 'completed' | 'stopped' = 'completed',
  afterCount = 0,
): Promise<void> {
  let matched = 0;
  await ws.waitFor((event) => {
    if (
      event.type === 'session.status' &&
      event.sessionId === sessionId &&
      event.status === status
    ) {
      matched += 1;
      return matched > afterCount;
    }
    return false;
  });
}
