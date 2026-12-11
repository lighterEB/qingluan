import assert from 'node:assert/strict';
import { once } from 'node:events';
import { mkdir, mkdtemp, rm } from 'node:fs/promises';
import { createServer, type ServerResponse } from 'node:http';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import type { TestContext } from 'node:test';
import { setTimeout as delay } from 'node:timers/promises';

import { PI_SDK_VERSION, type RuntimeConfig } from '../src/config.js';
import { buildRuntimeServer } from '../src/server.js';
import type { RuntimeWsEvent } from '../src/transport/events.js';

const TEST_DIRECTORY_REMOVAL_RETRIES = 5;

export type FakeModelHandler = (
  response: ServerResponse,
  requestNumber: number,
  body: string,
) => void | Promise<void>;

export function writeSseChunk(
  response: ServerResponse,
  delta: object,
  finishReason: string | null = null,
): void {
  response.write(
    `data: ${JSON.stringify({
      id: 'fake-resp',
      object: 'chat.completion.chunk',
      created: 1,
      model: 'fake-text',
      choices: [{ index: 0, delta, finish_reason: finishReason }],
    })}\n\n`,
  );
}

export async function streamFakeText(
  response: ServerResponse,
  chunks: readonly string[] = ['你好，', '青鸾。'],
): Promise<void> {
  response.writeHead(200, { 'Content-Type': 'text/event-stream' });
  writeSseChunk(response, { role: 'assistant' });
  for (const text of chunks) {
    writeSseChunk(response, { content: text });
    await delay(10);
  }
  writeSseChunk(response, {}, 'stop');
  response.write(
    `data: ${JSON.stringify({
      id: 'fake-resp',
      object: 'chat.completion.chunk',
      created: 1,
      model: 'fake-text',
      choices: [],
      usage: { prompt_tokens: 20, completion_tokens: 5, total_tokens: 25 },
    })}\n\n`,
  );
  response.end('data: [DONE]\n\n');
}

export function streamFakeToolCall(
  response: ServerResponse,
  name: string,
  input: object,
  id: string,
): void {
  response.writeHead(200, { 'Content-Type': 'text/event-stream' });
  writeSseChunk(response, { role: 'assistant' });
  writeSseChunk(response, {
    tool_calls: [
      {
        index: 0,
        id,
        type: 'function',
        function: { name, arguments: JSON.stringify(input) },
      },
    ],
  });
  writeSseChunk(response, {}, 'tool_calls');
  response.end('data: [DONE]\n\n');
}

export async function startFakeModelServer(
  t: TestContext,
  handler: FakeModelHandler = (res) => streamFakeText(res),
) {
  const requests: string[] = [];
  let modelsStatus = 200;
  const server = createServer(async (request, response) => {
    if (request.method === 'GET' && request.url === '/v1/models') {
      response.writeHead(modelsStatus, { 'Content-Type': 'application/json' });
      response.end(JSON.stringify({ object: 'list', data: [] }));
      return;
    }
    if (request.method !== 'POST' || request.url !== '/v1/chat/completions') {
      response.writeHead(404).end();
      return;
    }
    request.setEncoding('utf8');
    let body = '';
    for await (const chunk of request) body += String(chunk);
    requests.push(body);
    await handler(response, requests.length, body);
  });

  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const address = server.address();
  assert.ok(address && typeof address !== 'string');
  t.after(async () => {
    server.closeAllConnections();
    await new Promise<void>((resolve, reject) => {
      server.close((err) => (err ? reject(err) : resolve()));
    });
  });

  return {
    baseUrl: `http://127.0.0.1:${address.port}/v1`,
    requests,
    setModelsStatus(code: number) {
      modelsStatus = code;
    },
  };
}

export interface WsCollector {
  readonly events: RuntimeWsEvent[];
  waitFor(
    predicate: (event: RuntimeWsEvent) => boolean,
    timeoutMs?: number,
  ): Promise<RuntimeWsEvent>;
  close(): void;
}

export async function connectTestWs(
  wsUrl: string,
  token: string,
): Promise<WsCollector> {
  const events: RuntimeWsEvent[] = [];
  const waiters: Array<{
    predicate: (e: RuntimeWsEvent) => boolean;
    resolve: (e: RuntimeWsEvent) => void;
  }> = [];
  const ws = new WebSocket(wsUrl, {
    headers: { authorization: `Bearer ${token}` },
  } as unknown as string[]);

  ws.addEventListener('message', (msg) => {
    const event = JSON.parse(String(msg.data)) as RuntimeWsEvent;
    events.push(event);
    for (let i = waiters.length - 1; i >= 0; i--) {
      if (waiters[i].predicate(event)) {
        const waiter = waiters[i];
        waiters.splice(i, 1);
        waiter.resolve(event);
      }
    }
  });

  await new Promise<void>((resolve, reject) => {
    ws.addEventListener('open', () => resolve(), { once: true });
    ws.addEventListener('error', () => reject(new Error('WS failed')), {
      once: true,
    });
  });

  return {
    events,
    waitFor(predicate, timeoutMs = 10_000) {
      const existing = events.find(predicate);
      if (existing) return Promise.resolve(existing);
      return new Promise<RuntimeWsEvent>((resolve, reject) => {
        const timer = setTimeout(() => {
          reject(new Error('Timed out waiting for WS event'));
        }, timeoutMs);
        waiters.push({
          predicate,
          resolve: (e) => {
            clearTimeout(timer);
            resolve(e);
          },
        });
      });
    },
    close() {
      ws.close();
    },
  };
}

export async function createTestRuntime(t: TestContext) {
  const root = await mkdtemp(join(tmpdir(), 'qingluan-rt-test-'));
  const dataDir = join(root, 'data');
  const workspaceDir = join(root, 'workspace');
  await mkdir(workspaceDir, { recursive: true });
  const token = 'test-runtime-token-123456';
  const config: RuntimeConfig = {
    token,
    dataDir,
    agentDir: join(dataDir, 'agent'),
    sessionsDir: join(dataDir, 'sessions'),
    freeChatDir: join(dataDir, 'free-chat'),
    dbPath: join(dataDir, 'qingluan.sqlite'),
    port: 0,
    appVersion: '1.0.0-test',
    piVersion: PI_SDK_VERSION,
  };

  process.env.QINGLUAN_LOG_LEVEL = 'silent';
  const server = await buildRuntimeServer(config);
  const address = await server.app.listen({ host: '127.0.0.1', port: 0 });
  const parsed = new URL(address);
  const baseUrl = `http://127.0.0.1:${parsed.port}`;
  const wsUrl = `ws://127.0.0.1:${parsed.port}/ws`;

  t.after(async () => {
    await server.close();
    // Windows can briefly lock SQLite's temporary files after the database closes.
    await rm(root, {
      recursive: true,
      force: true,
      maxRetries: TEST_DIRECTORY_REMOVAL_RETRIES,
    });
  });

  async function api<T = unknown>(
    path: string,
    init?: RequestInit,
  ): Promise<{ status: number; body: T }> {
    const response = await fetch(`${baseUrl}${path}`, {
      ...init,
      headers: {
        authorization: `Bearer ${token}`,
        ...(init?.body ? { 'content-type': 'application/json' } : {}),
        ...(init?.headers ?? {}),
      },
    });
    const text = await response.text();
    const body = text ? (JSON.parse(text) as T) : (undefined as T);
    return { status: response.status, body };
  }

  return { root, dataDir, workspaceDir, token, baseUrl, wsUrl, server, api };
}
