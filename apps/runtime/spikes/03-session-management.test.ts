import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
import { readFile } from 'node:fs/promises';
import type { ServerResponse } from 'node:http';
import { test } from 'node:test';

import { SessionManager } from '@earendil-works/pi-coding-agent';
import type {
  AgentSession,
  AgentSessionEvent,
} from '@earendil-works/pi-coding-agent';

import {
  openLocalModel,
  replyChunks,
  streamCompletion,
  writeChunk,
} from './local-model.js';

const timeout = { timeout: 20_000 };

function waitForText(session: AgentSession): Promise<void> {
  const pending = Promise.withResolvers<void>();
  const unsubscribe = session.subscribe((event) => {
    if (
      event.type === 'message_update' &&
      event.assistantMessageEvent.type === 'text_delta'
    ) {
      unsubscribe();
      pending.resolve();
    }
  });
  return pending.promise;
}

function holdStream(response: ServerResponse, text: string): void {
  response.writeHead(200, { 'Content-Type': 'text/event-stream' });
  writeChunk(response, { role: 'assistant' });
  writeChunk(response, { content: text });
}

function finishStream(response: ServerResponse): void {
  writeChunk(response, {}, 'stop');
  response.end('data: [DONE]\n\n');
}

test(
  'SP-03: native JSONL is lazy-created, listed and reopened with history',
  timeout,
  async (t) => {
    const held = Promise.withResolvers<ServerResponse>();
    const local = await openLocalModel(t, async (response, n) => {
      if (n === 1) {
        holdStream(response, 'First reply');
        held.resolve(response);
      } else {
        await streamCompletion(response);
      }
    });
    const manager = SessionManager.create(local.cwd, local.sessionDir);
    const runtime = await local.openRuntime(manager);
    const session = runtime.session;
    const id = session.sessionId;
    const file = session.sessionFile;
    assert.ok(file);
    assert.equal(existsSync(file), false, 'No file for an unused draft');
    assert.deepEqual(
      await SessionManager.list(local.cwd, local.sessionDir),
      [],
    );

    const firstText = waitForText(session);
    const running = session.prompt('SP-03 first historical question');
    await firstText;
    assert.equal(
      existsSync(file),
      true,
      'User message persisted before reply finishes',
    );
    const midRun = await readFile(file, 'utf8');
    assert.match(midRun, /SP-03 first historical question/);
    finishStream(await held.promise);
    await running;
    session.setSessionName('SP-03 persisted');
    const leaf = manager.getLeafId();
    const originalMessages = structuredClone(session.messages);
    await local.closeRuntime(runtime);

    const infos = await SessionManager.list(local.cwd, local.sessionDir);
    assert.equal(infos.length, 1);
    assert.equal(infos[0].id, id);
    assert.equal(infos[0].path, file);
    assert.equal(infos[0].name, 'SP-03 persisted');
    assert.equal(infos[0].cwd, local.cwd);

    const restored = SessionManager.open(file);
    const reopened = await local.openRuntime(restored);
    assert.equal(reopened.session.sessionId, id);
    assert.equal(reopened.cwd, local.cwd);
    assert.equal(restored.getLeafId(), leaf);
    assert.equal(restored.getSessionName(), 'SP-03 persisted');
    assert.deepEqual(reopened.session.messages, originalMessages);
    await reopened.session.prompt('SP-03 second historical question');
    assert.equal(reopened.session.getLastAssistantText(), replyChunks.join(''));
    assert.equal(local.requests.length, 2);
    for (const text of [
      'SP-03 first historical question',
      'First reply',
      'SP-03 second historical question',
    ]) {
      assert.ok(
        local.requests[1].includes(text),
        'Restored model context includes ' + text,
      );
    }
    assert.equal(SessionManager.open(file).getSessionId(), id);
    assert.equal(
      (await SessionManager.list(local.cwd, local.sessionDir)).length,
      1,
    );
    t.diagnostic(
      'JSONL absent before prompt, present during first stream; reopened same ID, leaf, name and complete messages; second HTTP request included history',
    );
  },
);

test(
  'SP-03: concurrent persistent sessions are isolated; stopping A leaves B running',
  timeout,
  async (t) => {
    const second = Promise.withResolvers<ServerResponse>();
    const local = await openLocalModel(t, (response, n) => {
      holdStream(response, n === 1 ? 'Response A' : 'Response B');
      if (n === 2) second.resolve(response);
    });
    const a = await local.openRuntime(
      SessionManager.create(local.cwd, local.sessionDir),
    );
    const b = await local.openRuntime(
      SessionManager.create(local.cwd, local.sessionDir),
    );
    assert.notEqual(a.session.sessionId, b.session.sessionId);
    const aEvents: AgentSessionEvent[] = [];
    const bEvents: AgentSessionEvent[] = [];
    a.session.subscribe((event) => aEvents.push(event));
    b.session.subscribe((event) => bEvents.push(event));
    const aText = waitForText(a.session);
    const aRun = a.session.prompt('SP-03 exclusive A');
    await aText;
    const bText = waitForText(b.session);
    const bRun = b.session.prompt('SP-03 exclusive B');
    await bText;
    assert.equal(a.session.isStreaming, true);
    assert.equal(b.session.isStreaming, true);
    await a.session.abort();
    await aRun;
    assert.equal(a.session.isIdle, true);
    assert.equal(b.session.isStreaming, true);
    assert.equal(
      bEvents.some((event) => event.type === 'agent_settled'),
      false,
    );
    finishStream(await second.promise);
    await bRun;
    assert.equal(b.session.isIdle, true);
    assert.equal(b.session.getLastAssistantText(), 'Response B');
    assert.deepEqual(
      aEvents.flatMap((event) =>
        event.type === 'agent_settled' ? [event.aborted] : [],
      ),
      [true],
    );
    assert.deepEqual(
      bEvents.flatMap((event) =>
        event.type === 'agent_settled' ? [event.aborted] : [],
      ),
      [false],
    );
    assert.ok(local.requests[0].includes('exclusive A'));
    assert.ok(!local.requests[0].includes('exclusive B'));
    assert.ok(local.requests[1].includes('exclusive B'));
    assert.ok(!local.requests[1].includes('exclusive A'));
    const fileA = a.session.sessionFile;
    const fileB = b.session.sessionFile;
    assert.ok(fileA && fileB);
    assert.notEqual(fileA, fileB);
    assert.ok(!(await readFile(fileA, 'utf8')).includes('exclusive B'));
    assert.ok(!(await readFile(fileB, 'utf8')).includes('exclusive A'));
    assert.equal(
      (await SessionManager.list(local.cwd, local.sessionDir)).length,
      2,
    );
    t.diagnostic(
      'Both sessions streaming simultaneously; abort A, B remained active and completed; separate requests, IDs, JSONL and settlement events',
    );
  },
);

test(
  'SP-03: native runtime replacement aborts old session and rebinds new session',
  timeout,
  async (t) => {
    const disconnected = Promise.withResolvers<boolean>();
    const local = await openLocalModel(t, async (response, n) => {
      if (n === 1) {
        response.once('close', () =>
          disconnected.resolve(!response.writableEnded),
        );
        holdStream(response, 'Interrupted old reply');
      } else {
        await streamCompletion(response);
      }
    });
    const runtime = await local.openRuntime(
      SessionManager.create(local.cwd, local.sessionDir),
    );
    const old = runtime.session;
    const oldId = old.sessionId;
    const oldFile = old.sessionFile;
    assert.ok(oldFile);
    const oldEvents: AgentSessionEvent[] = [];
    const newEvents: AgentSessionEvent[] = [];
    const bindings: string[] = [];
    const invalidated: string[] = [];
    old.subscribe((event) => oldEvents.push(event));
    runtime.setBeforeSessionInvalidate(() => {
      invalidated.push(runtime.session.sessionId);
    });
    runtime.setRebindSession(async (session) => {
      bindings.push(session.sessionId);
      session.subscribe((event) => newEvents.push(event));
    });
    const firstText = waitForText(old);
    const running = old.prompt('SP-03 old session');
    await firstText;
    assert.equal(old.isStreaming, true);

    assert.deepEqual(await runtime.newSession(), { cancelled: false });
    await running;
    assert.equal(await disconnected.promise, true);
    const replacement = runtime.session;
    assert.notEqual(replacement, old);
    assert.notEqual(replacement.sessionId, oldId);
    assert.equal(old.isIdle, true);
    assert.deepEqual(
      oldEvents.flatMap((event) =>
        event.type === 'agent_settled' ? [event.aborted] : [],
      ),
      [true],
    );
    assert.deepEqual(invalidated, [oldId]);
    assert.deepEqual(bindings, [replacement.sessionId]);

    const oldEventCount = oldEvents.length;
    await replacement.prompt('SP-03 new session');
    assert.equal(oldEvents.length, oldEventCount);
    assert.ok(
      newEvents.some(
        (event) => event.type === 'agent_settled' && !event.aborted,
      ),
    );
    assert.deepEqual(await runtime.switchSession(oldFile), {
      cancelled: false,
    });
    assert.equal(runtime.session.sessionId, oldId);
    assert.notEqual(runtime.session, old);
    assert.deepEqual(invalidated, [oldId, replacement.sessionId]);
    assert.deepEqual(bindings, [replacement.sessionId, oldId]);
    assert.ok(
      runtime.session.messages.some((message) => message.role === 'user'),
    );
    const reloaded = runtime.session.messages.at(-1);
    assert.ok(
      reloaded?.role === 'assistant' && reloaded.stopReason === 'aborted',
    );
    await runtime.session.prompt('SP-03 resume old session');
    assert.equal(runtime.session.getLastAssistantText(), replyChunks.join(''));
    assert.equal(local.requests.length, 3);
    assert.ok(local.requests[2].includes('SP-03 old session'));
    assert.ok(!local.requests[2].includes('SP-03 new session'));
    t.diagnostic(
      'newSession aborts and invalidates active old session; rebind fires for replacement and resume; aborted history persists; reopened session object is different but ID stable',
    );
  },
);
