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
  createAgentSessionFromServices,
  createAgentSessionRuntime,
  createAgentSessionServices,
  ModelRuntime,
  SessionManager,
  SettingsManager,
} from '@earendil-works/pi-coding-agent';
import type {
  AgentSessionRuntime,
  CreateAgentSessionRuntimeFactory,
  CreateAgentSessionServicesOptions,
  CreateAgentSessionFromServicesOptions,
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

export function writeToolCall(
  response: ServerResponse,
  name: string,
  input: object,
  id: string,
): void {
  writeChunk(response, {
    tool_calls: [
      {
        index: 0,
        id,
        type: 'function',
        function: { name, arguments: JSON.stringify(input) },
      },
    ],
  });
  writeChunk(response, {}, 'tool_calls');
  response.end('data: [DONE]\n\n');
}

export function streamTool(
  response: ServerResponse,
  name: string,
  input: object,
  id: string,
): void {
  response.writeHead(200, { 'Content-Type': 'text/event-stream' });
  writeChunk(response, { role: 'assistant' });
  writeToolCall(response, name, input, id);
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

async function createLocalModelRuntime(agentDir: string, baseUrl: string) {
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
  return modelRuntime;
}

type Respond = (
  response: ServerResponse,
  requestNumber: number,
) => void | Promise<void>;

type LocalOptions = {
  resources?: CreateAgentSessionServicesOptions['resourceLoaderOptions'];
  tools?: CreateAgentSessionFromServicesOptions['tools'];
};

function runtimeFactory(
  modelRuntime: ModelRuntime,
  retry: RetrySettings,
  options: LocalOptions,
): CreateAgentSessionRuntimeFactory {
  return async ({ cwd, agentDir, sessionManager, sessionStartEvent }) => {
    const settingsManager = SettingsManager.inMemory({
      compaction: { enabled: false },
      cacheWarming: 'off',
      // Observe session-level retries rather than transparent provider retries.
      retry: { ...retry, provider: { maxRetries: 0 } },
    });
    const services = await createAgentSessionServices({
      cwd,
      agentDir,
      modelRuntime,
      settingsManager,
      resourceLoaderOptions: {
        noExtensions: true,
        noSkills: true,
        noPromptTemplates: true,
        noThemes: true,
        noContextFiles: true,
        ...options.resources,
      },
    });
    const model = modelRuntime.getModel(providerId, modelId);
    assert.ok(model, 'Local model is registered by Pi');
    const result = await createAgentSessionFromServices({
      services,
      sessionManager,
      sessionStartEvent,
      model,
      thinkingLevel: 'off',
      ...(options.tools ? { tools: options.tools } : { noTools: 'all' }),
    });
    return { ...result, services, diagnostics: services.diagnostics };
  };
}

export async function openLocalModel(
  t: TestContext,
  respond: Respond = streamCompletion,
  retry: RetrySettings = { enabled: false },
  options: LocalOptions = {},
) {
  const root = await mkdtemp(join(tmpdir(), 'qingluan-pi-spike-'));
  const cwd = join(root, 'workspace');
  const agentDir = join(root, 'agent');
  const sessionDir = join(root, 'sessions');
  const requests: string[] = [];
  const runtimes = new Set<AgentSessionRuntime>();
  async function closeRuntime(runtime: AgentSessionRuntime): Promise<void> {
    await runtime.dispose();
    runtimes.delete(runtime);
  }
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
      for (const runtime of runtimes) await closeRuntime(runtime);
    } finally {
      server.closeAllConnections();
      await new Promise<void>((resolve, reject) => {
        server.close((error) => (error ? reject(error) : resolve()));
      });
      await rm(root, { recursive: true, force: true });
    }
  });

  await mkdir(cwd);
  await mkdir(agentDir);
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const address = server.address();
  assert.ok(address && typeof address !== 'string');
  const modelRuntime = await createLocalModelRuntime(
    agentDir,
    `http://127.0.0.1:${address.port}/v1`,
  );
  const factory = runtimeFactory(modelRuntime, retry, options);

  async function openRuntime(manager = SessionManager.inMemory(cwd)) {
    const runtime = await createAgentSessionRuntime(factory, {
      cwd: manager.getCwd(),
      agentDir,
      sessionManager: manager,
    });
    runtimes.add(runtime);
    return runtime;
  }
  return { cwd, sessionDir, requests, openRuntime, closeRuntime };
}

export async function openLocalSession(
  t: TestContext,
  respond: Respond = streamCompletion,
  retry: RetrySettings = { enabled: false },
) {
  const model = await openLocalModel(t, respond, retry);
  const runtime = await model.openRuntime();
  return { session: runtime.session, requests: model.requests };
}
