import assert from 'node:assert/strict';
import { once } from 'node:events';
import { mkdir, mkdtemp, rm, writeFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import type { IncomingMessage, ServerResponse } from 'node:http';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { setTimeout as delay } from 'node:timers/promises';

import {
  createAgentSession,
  DefaultResourceLoader,
  ModelRuntime,
  SessionManager,
  SettingsManager,
} from '@earendil-works/pi-coding-agent';

const prompt = 'SP-01: return the local fixture response.';
const chunks = ['Hello ', 'Qingluan.'];
const modelId = 'spike-text';
const providerId = 'qingluan-spike';

async function serveCompletion(
  request: IncomingMessage,
  response: ServerResponse,
  requests: string[],
): Promise<void> {
  if (request.method !== 'POST' || request.url !== '/v1/chat/completions') {
    response.writeHead(404).end();
    return;
  }

  request.setEncoding('utf8');
  let body = '';
  for await (const chunk of request) body += String(chunk);
  requests.push(body);

  response.writeHead(200, { 'Content-Type': 'text/event-stream' });
  const send = (delta: object, finishReason: string | null) => {
    response.write(
      'data: ' +
        JSON.stringify({
          id: 'sp01-response',
          object: 'chat.completion.chunk',
          created: 1,
          model: modelId,
          choices: [{ index: 0, delta, finish_reason: finishReason }],
        }) +
        '\n\n',
    );
  };

  send({ role: 'assistant' }, null);
  for (const text of chunks) {
    send({ content: text }, null);
    await delay(15);
  }
  send({}, 'stop');
  response.write(
    'data: ' +
      JSON.stringify({
        id: 'sp01-response',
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

async function createIsolatedSession(root: string, baseUrl: string) {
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
              name: 'SP-01 fixture',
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
    retry: { enabled: false },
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

test(
  'SP-01: real Pi SDK session with a local streaming model',
  {
    timeout: 20_000,
  },
  async (t) => {
    const root = await mkdtemp(join(tmpdir(), 'qingluan-sp01-'));
    const requests: string[] = [];
    const server = createServer((request, response) => {
      void serveCompletion(request, response, requests);
    });

    try {
      server.listen(0, '127.0.0.1');
      await once(server, 'listening');
      const address = server.address();
      assert.ok(address && typeof address !== 'string');
      const { session } = await createIsolatedSession(
        root,
        `http://127.0.0.1:${address.port}/v1`,
      );
      const events: string[] = [];
      const deltas: string[] = [];
      const settled: boolean[] = [];
      const unsubscribe = session.subscribe((event) => {
        events.push(event.type);
        if (
          event.type === 'message_update' &&
          event.assistantMessageEvent.type === 'text_delta'
        ) {
          deltas.push(event.assistantMessageEvent.delta);
        }
        if (event.type === 'agent_settled') settled.push(event.aborted);
      });

      try {
        assert.equal(session.messages.length, 0);
        assert.equal(session.isStreaming, false);
        await session.prompt(prompt);
        assert.equal(requests.length, 1);
        assert.ok(requests[0].includes(JSON.stringify(prompt)));
        assert.match(requests[0], /"stream":\s*true/);
        assert.equal(deltas.join(''), chunks.join(''));
        assert.ok(deltas.length >= 2, 'Text is delivered incrementally');
        assert.equal(session.getLastAssistantText(), chunks.join(''));
        assert.deepEqual(
          session.messages.map((message) => message.role),
          ['system', 'user', 'assistant'],
        );
        assert.equal(session.isStreaming, false);
        assert.ok(events.includes('agent_start'));
        assert.ok(events.includes('message_end'));
        assert.ok(events.indexOf('agent_end') > events.indexOf('agent_start'));
        assert.ok(
          events.indexOf('agent_settled') > events.indexOf('agent_end'),
        );
        assert.deepEqual(settled, [false]);
        t.diagnostic('Observed events: ' + events.join(' -> '));
        t.diagnostic('Streamed deltas: ' + JSON.stringify(deltas));

        unsubscribe();
        const eventCount = events.length;
        await session.prompt('SP-01: verify unsubscribe.');
        assert.equal(requests.length, 2);
        assert.equal(events.length, eventCount);
        assert.equal(session.getLastAssistantText(), chunks.join(''));
        t.diagnostic('Subscription removed; session can run again.');
      } finally {
        unsubscribe();
        session.dispose();
      }
    } finally {
      server.closeAllConnections();
      await new Promise<void>((resolve, reject) => {
        server.close((error) => (error ? reject(error) : resolve()));
      });
      await rm(root, { recursive: true, force: true });
    }
  },
);
