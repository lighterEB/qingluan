import assert from 'node:assert/strict';
import type { ServerResponse } from 'node:http';
import { test } from 'node:test';

import type {
  AgentSession,
  AgentSessionEvent,
} from '@earendil-works/pi-coding-agent';

import {
  openLocalSession,
  replyChunks,
  streamCompletion,
  writeChunk,
} from './local-model.js';

const retry = { enabled: true, maxRetries: 1, baseDelayMs: 20 };
const timeout = { timeout: 20_000 };

function captureEvents(session: AgentSession): AgentSessionEvent[] {
  const events: AgentSessionEvent[] = [];
  session.subscribe((event) => events.push(event));
  return events;
}

function summary(events: AgentSessionEvent[]) {
  return {
    reasons: events.flatMap((event) =>
      event.type === 'message_end' && event.message.role === 'assistant'
        ? [event.message.stopReason]
        : [],
    ),
    willRetry: events.flatMap((event) =>
      event.type === 'agent_end' ? [event.willRetry] : [],
    ),
    aborted: events.flatMap((event) =>
      event.type === 'agent_settled' ? [event.aborted] : [],
    ),
    retryResult: events.flatMap((event) =>
      event.type === 'auto_retry_end' ? [event.success] : [],
    ),
  };
}

function providerError(response: ServerResponse, status: number): void {
  response.writeHead(status, { 'Content-Type': 'application/json' });
  response.end(
    JSON.stringify({
      error: {
        message: status === 503 ? 'Service unavailable' : 'Invalid API key',
        type: status === 503 ? 'server_error' : 'invalid_request_error',
      },
    }),
  );
}

test(
  'SP-02: stop an active stream and reuse the same session',
  timeout,
  async (t) => {
    const disconnected = Promise.withResolvers<boolean>();
    const firstDelta = Promise.withResolvers<void>();
    const { session, requests } = await openLocalSession(
      t,
      async (response, n) => {
        if (n !== 1) {
          await streamCompletion(response);
          return;
        }
        response.once('close', () =>
          disconnected.resolve(!response.writableEnded),
        );
        response.writeHead(200, { 'Content-Type': 'text/event-stream' });
        writeChunk(response, { role: 'assistant' });
        writeChunk(response, { content: 'Partial reply' });
        // Leave the stream open until Pi aborts the HTTP request.
      },
    );
    const events = captureEvents(session);
    session.subscribe((event) => {
      if (
        event.type === 'message_update' &&
        event.assistantMessageEvent.type === 'text_delta'
      ) {
        firstDelta.resolve();
      }
    });
    const running = session.prompt('SP-02: stop the stream.');
    await firstDelta.promise;
    assert.equal(session.isStreaming, true);
    assert.equal(session.isIdle, false);
    await session.abort();
    await running;
    assert.equal(await disconnected.promise, true);
    assert.equal(session.isIdle, true);
    assert.equal(session.isStreaming, false);
    assert.equal(requests.length, 1);
    const stopped = summary(events);
    assert.deepEqual(stopped.reasons, ['aborted']);
    assert.deepEqual(stopped.aborted, [true]);
    assert.deepEqual(stopped.willRetry, [false]);
    const id = session.sessionId;
    events.length = 0;
    await session.prompt('SP-02: continue after stop.');
    assert.equal(session.sessionId, id);
    assert.equal(session.getLastAssistantText(), replyChunks.join(''));
    assert.equal(requests.length, 2);
    assert.deepEqual(summary(events).aborted, [false]);
    t.diagnostic(
      'abort and original prompt resolved; HTTP closed before normal EOF; reused same session',
    );
    t.diagnostic(JSON.stringify(stopped));
  },
);

test(
  'SP-02: non-retryable model failure settles without rejecting prompt',
  timeout,
  async (t) => {
    const { session, requests } = await openLocalSession(
      t,
      (response) => providerError(response, 401),
      retry,
    );
    const events = captureEvents(session);
    await session.prompt('SP-02: authentication error.');
    const result = summary(events);
    assert.equal(requests.length, 1);
    assert.equal(session.isIdle, true);
    assert.deepEqual(result.reasons, ['error']);
    assert.deepEqual(result.willRetry, [false]);
    assert.deepEqual(result.aborted, [false]);
    assert.deepEqual(result.retryResult, []);
    const last = session.messages.at(-1);
    assert.ok(last?.role === 'assistant');
    assert.match(last.errorMessage ?? '', /401|invalid api key/i);
    t.diagnostic(
      'prompt resolved with assistant error: ' + JSON.stringify(result),
    );
  },
);

test(
  'SP-02: transient failure retries and succeeds before settlement',
  timeout,
  async (t) => {
    const { session, requests } = await openLocalSession(
      t,
      async (response, n) => {
        if (n === 1) providerError(response, 503);
        else await streamCompletion(response);
      },
      retry,
    );
    const events = captureEvents(session);
    await session.prompt('SP-02: retry succeeds.');
    const result = summary(events);
    assert.equal(requests.length, 2);
    assert.deepEqual(result.reasons, ['error', 'stop']);
    assert.deepEqual(result.willRetry, [true, false]);
    assert.deepEqual(result.aborted, [false]);
    assert.deepEqual(result.retryResult, [true]);
    assert.equal(session.getLastAssistantText(), replyChunks.join(''));
    assert.equal(session.isIdle, true);
    assert.equal(
      events.filter((event) => event.type === 'auto_retry_start').length,
      1,
    );
    assert.equal(events.at(-1)?.type, 'agent_settled');
    t.diagnostic('prompt resolved after recovery: ' + JSON.stringify(result));
  },
);

test(
  'SP-02: retry budget exhausted ends as failure, not cancellation',
  timeout,
  async (t) => {
    const { session, requests } = await openLocalSession(
      t,
      (response) => providerError(response, 503),
      retry,
    );
    const events = captureEvents(session);
    await session.prompt('SP-02: retry exhausted.');
    const result = summary(events);
    assert.equal(requests.length, 2);
    assert.deepEqual(result.reasons, ['error', 'error']);
    assert.deepEqual(result.willRetry, [true, false]);
    assert.deepEqual(result.aborted, [false]);
    assert.deepEqual(result.retryResult, [false]);
    assert.equal(session.isIdle, true);
    t.diagnostic(
      'prompt resolved after retry exhaustion: ' + JSON.stringify(result),
    );
  },
);

test(
  'SP-02: abort during retry backoff prevents next request',
  timeout,
  async (t) => {
    const retryStarted = Promise.withResolvers<void>();
    const { session, requests } = await openLocalSession(
      t,
      (response) => providerError(response, 503),
      { ...retry, baseDelayMs: 2000 },
    );
    const events = captureEvents(session);
    session.subscribe((event) => {
      if (event.type === 'auto_retry_start') retryStarted.resolve();
    });
    const running = session.prompt('SP-02: cancel retry.');
    await retryStarted.promise;
    assert.equal(session.isStreaming, true);
    await session.abort();
    await running;
    const result = summary(events);
    assert.equal(requests.length, 1);
    assert.equal(session.isIdle, true);
    assert.deepEqual(result.reasons, ['error']);
    assert.deepEqual(result.willRetry, [true]);
    assert.deepEqual(result.aborted, [true]);
    assert.deepEqual(result.retryResult, [false]);
    t.diagnostic(
      'retry cancellation retained previous error reason: ' +
        JSON.stringify(result),
    );
  },
);
