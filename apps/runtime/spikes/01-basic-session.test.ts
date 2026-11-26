import assert from 'node:assert/strict';
import { test } from 'node:test';

import { openLocalSession, replyChunks } from './local-model.js';

test(
  'SP-01: real Pi SDK session with a local streaming model',
  { timeout: 20_000 },
  async (t) => {
    const { session, requests } = await openLocalSession(t);
    const prompt = 'SP-01: return the local fixture response.';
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
    t.after(unsubscribe);

    assert.equal(session.messages.length, 0);
    assert.equal(session.isStreaming, false);
    await session.prompt(prompt);
    assert.equal(requests.length, 1);
    assert.ok(requests[0].includes(JSON.stringify(prompt)));
    assert.match(requests[0], /"stream":\s*true/);
    assert.equal(deltas.join(''), replyChunks.join(''));
    assert.ok(deltas.length >= 2, 'Text is delivered incrementally');
    assert.equal(session.getLastAssistantText(), replyChunks.join(''));
    assert.deepEqual(
      session.messages.map((message) => message.role),
      ['system', 'user', 'assistant'],
    );
    assert.equal(session.isStreaming, false);
    assert.ok(events.includes('agent_start'));
    assert.ok(events.includes('message_end'));
    assert.ok(events.indexOf('agent_end') > events.indexOf('agent_start'));
    assert.ok(events.indexOf('agent_settled') > events.indexOf('agent_end'));
    assert.deepEqual(settled, [false]);
    t.diagnostic('Observed events: ' + events.join(' -> '));
    t.diagnostic('Streamed deltas: ' + JSON.stringify(deltas));

    unsubscribe();
    const eventCount = events.length;
    await session.prompt('SP-01: verify unsubscribe.');
    assert.equal(requests.length, 2);
    assert.equal(events.length, eventCount);
    assert.equal(session.getLastAssistantText(), replyChunks.join(''));
    t.diagnostic('Subscription removed; session can run again.');
  },
);
