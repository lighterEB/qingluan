import assert from 'node:assert/strict';
import { writeFile } from 'node:fs/promises';
import type { ServerResponse } from 'node:http';
import { join } from 'node:path';
import { test } from 'node:test';

import type { AgentSessionEvent } from '@earendil-works/pi-coding-agent';
import {
  openLocalModel,
  streamCompletion,
  writeChunk,
  writeToolCall,
} from './local-model.js';

test(
  'SP-09: steer precedes follow-up after tool call; queued text can be reclaimed',
  { timeout: 20_000 },
  async (t) => {
    const held = Promise.withResolvers<ServerResponse>();
    const local = await openLocalModel(
      t,
      async (response, n) => {
        if (n === 1) {
          response.writeHead(200, { 'Content-Type': 'text/event-stream' });
          writeChunk(response, { role: 'assistant', content: 'Starting task' });
          held.resolve(response);
        } else await streamCompletion(response);
      },
      undefined,
      { tools: ['read'] },
    );
    await writeFile(join(local.cwd, 'fixture.txt'), 'TOOL_FIXTURE_CONTENT');
    const { session } = await local.openRuntime();
    const events: AgentSessionEvent[] = [];
    session.subscribe((event) => events.push(event));
    const running = session.prompt('SP-09 initial');
    const response = await held.promise;
    try {
      assert.equal(session.isStreaming, true);
      await assert.rejects(
        session.prompt('unqualified input'),
        /already processing/i,
      );
      assert.equal(await session.steer('discard steering'), 'queued');
      assert.equal(await session.followUp('discard follow-up'), 'queued');
      assert.deepEqual(session.clearQueue(), {
        steering: ['discard steering'],
        followUp: ['discard follow-up'],
      });
      assert.equal(session.pendingMessageCount, 0);
      assert.equal(await session.steer('STEER_UNIQUE'), 'queued');
      assert.equal(await session.followUp('FOLLOWUP_UNIQUE'), 'queued');
      assert.deepEqual(session.getSteeringMessages(), ['STEER_UNIQUE']);
      assert.deepEqual(session.getFollowUpMessages(), ['FOLLOWUP_UNIQUE']);
      assert.equal(session.pendingMessageCount, 2);
    } finally {
      writeToolCall(response, 'read', { path: 'fixture.txt' }, 'queue-read');
    }
    await running;
    assert.equal(local.requests.length, 3);
    assert.ok(local.requests[1].includes('TOOL_FIXTURE_CONTENT'));
    assert.ok(local.requests[1].includes('STEER_UNIQUE'));
    assert.ok(!local.requests[1].includes('FOLLOWUP_UNIQUE'));
    assert.ok(local.requests[2].includes('FOLLOWUP_UNIQUE'));
    assert.ok(
      !local.requests.some(
        (r) =>
          r.includes('discard steering') || r.includes('discard follow-up'),
      ),
    );
    assert.equal(session.pendingMessageCount, 0);
    assert.equal(events.filter((e) => e.type === 'agent_settled').length, 1);
    assert.equal(session.isIdle, true);
    t.diagnostic(
      'Steering delivered with tool result before follow-up; three actual model requests and one final settle; queue cleared and text reclaimed',
    );
  },
);
