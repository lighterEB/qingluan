import assert from 'node:assert/strict';
import { once } from 'node:events';
import { mkdir, mkdtemp, rm, writeFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import type { ServerResponse } from 'node:http';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import type { TestContext } from 'node:test';
import { setTimeout as delay } from 'node:timers/promises';

import {
  createAgentSession,
  DefaultResourceLoader,
  ModelRuntime,
  SessionManager,
  SettingsManager,
} from '@earendil-works/pi-coding-agent';
import type {
  AgentSession,
  RetrySettings,
} from '@earendil-works/pi-coding-agent';

const modelId = 'spike-text';
const providerId = 'qingluan-spike';
export const replyChunks = ['Hello ', 'Qingluan.'];

export function writeChunk(
  response: ServerResponse,
  delta: object,
  finishReason: string | null = null,
): void {
  response.write(
    'data: ' +
      JSON.stringify({
        id: 'spike-response',
        object: 'chat.completion.chunk',
        created: 1,
        model: modelId,
        choices: [{ index: 0, delta, finish_reason: finishReason }],
      }) +
      '\n\n',
  );
}

export async function streamCompletion(
  response: ServerResponse,
): Promise<void> {
  response.writeHead(200, { 'Content-Type': 'text/event-stream' });
  writeChunk(response, { role: 'assistant' });
  for (const text of replyChunks) {
    writeChunk(response, { content: text });
    await delay(15);
  }
  writeChunk(response, {}, 'stop');
  response.write(
    'data: ' +
      JSON.stringify({
        id: 'spike-response',
        object: 'chat.completion.chunk',
        created: 1,
        model: modelId,
        choices: [],
        usage: { prompt_tokens: 23, completion_tokens: 4, total_tokens: 27 },
      }) +
      '\n\n',
  );
  response.end('data: [DONE]\n\n');
}

async function createIsolatedSession(
  root: string,
  baseUrl: string,
  retry: RetrySettings,
) {
  const cwd = join(root, 'workspace');
  const agentDir = join(root, 'agent');
  await mkdir(cwd);
  await mkdir(agentDir);

  const modelsPath = join(agentDir, 'models.json');
  await writeFile(
    modelsPath,
    JSON.stringify({
      providers: {
        [providerId]: {
          baseUrl,
          api: 'openai-completions',
          apiKey: 'local-fixture-not-a-real-key',
          models: [
            {
              id: modelId,
              name: 'Local spike fixture',
              reasoning: false,
              input: ['text'],
              contextWindow: 8192,
              maxTokens: 256,
              cost: { input: 0, output: 0, cacheRead: 0, cacheWrite: 0 },
            },
          ],
        },
      },
    }),
  );
  const modelRuntime = await ModelRuntime.create({
    authPath: join(agentDir, 'auth.json'),
    modelsPath,
  });
  const model = modelRuntime.getModel(providerId, modelId);
  assert.ok(model, 'Local model is registered by Pi');

  const settingsManager = SettingsManager.inMemory({
    compaction: { enabled: false },
    cacheWarming: 'off',
    // Observe session-level retry events rather than transparent provider retries.
    retry: { ...retry, provider: { maxRetries: 0 } },
  });
  const resourceLoader = new DefaultResourceLoader({
    cwd,
    agentDir,
    settingsManager,
    noExtensions: true,
    noSkills: true,
    noPromptTemplates: true,
    noThemes: true,
    noContextFiles: true,
  });
  await resourceLoader.reload();
  return createAgentSession({
    cwd,
    agentDir,
    modelRuntime,
    model,
    thinkingLevel: 'off',
    sessionManager: SessionManager.inMemory(cwd),
    settingsManager,
    resourceLoader,
    noTools: 'all',
  });
}

export async function openLocalSession(
  t: TestContext,
  respond: (
    response: ServerResponse,
    requestNumber: number,
  ) => void | Promise<void> = streamCompletion,
  retry: RetrySettings = { enabled: false },
) {
  const root = await mkdtemp(join(tmpdir(), 'qingluan-pi-spike-'));
  const requests: string[] = [];
  let session: AgentSession | undefined;
  const server = createServer(async (request, response) => {
    if (request.method !== 'POST' || request.url !== '/v1/chat/completions') {
      response.writeHead(404).end();
      return;
    }
    request.setEncoding('utf8');
    let body = '';
    for await (const chunk of request) body += String(chunk);
    requests.push(body);
    await respond(response, requests.length);
  });
  t.after(async () => {
    try {
      if (session) {
        await session.abort();
        session.dispose();
      }
    } finally {
      server.closeAllConnections();
      await new Promise<void>((resolve, reject) => {
        server.close((error) => (error ? reject(error) : resolve()));
      });
      await rm(root, { recursive: true, force: true });
    }
  });

  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const address = server.address();
  assert.ok(address && typeof address !== 'string');
  const created = await createIsolatedSession(
    root,
    `http://127.0.0.1:${address.port}/v1`,
    retry,
  );
  session = created.session;
  return { session, requests };
}
