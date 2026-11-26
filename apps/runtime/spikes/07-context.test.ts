import assert from 'node:assert/strict';
import type { ServerResponse } from 'node:http';
import { test } from 'node:test';

import { SessionManager } from '@earendil-works/pi-coding-agent';
import type { AgentSessionEvent } from '@earendil-works/pi-coding-agent';

import { openLocalModel, streamCompletion, writeChunk } from './local-model.js';

const timeout = { timeout: 20_000 };
const oldPrompt = 'OLD_CONTEXT_UNIQUE ' + 'old detail '.repeat(80);
const recentPrompt = 'RECENT_CONTEXT_UNIQUE ' + 'recent detail '.repeat(40);

function highUsage(response: ServerResponse): void {
  response.writeHead(200, { 'Content-Type': 'text/event-stream' });
  writeChunk(response, { role: 'assistant', content: 'Long context reply' });
  writeChunk(response, {}, 'stop');
  response.write(
    'data: ' +
      JSON.stringify({
        id: 'usage-fixture',
        object: 'chat.completion.chunk',
        created: 1,
        model: 'spike-text',
        choices: [],
        usage: {
          prompt_tokens: 8000,
          completion_tokens: 4,
          total_tokens: 8004,
        },
      }) +
      '\n\n',
  );
  response.end('data: [DONE]\n\n');
}

test(
  'SP-07: usage statistics and manual compaction preserve history',
  timeout,
  async (t) => {
    const local = await openLocalModel(t);
    const manager = SessionManager.create(local.cwd, local.sessionDir);
    const runtime = await local.openRuntime(manager);
    const { session } = runtime;
    runtime.services.settingsManager.applyOverrides({
      compaction: { enabled: false, reserveTokens: 512, keepRecentTokens: 32 },
    });
    const events: AgentSessionEvent[] = [];
    session.subscribe((event) => events.push(event));
    await session.prompt(oldPrompt);
    const stats = session.getSessionStats();
    assert.equal(stats.tokens.input, 23);
    assert.equal(stats.tokens.output, 4);
    assert.equal(stats.tokens.total, 27);
    assert.equal(stats.cost, 0);
    assert.equal(session.getContextUsage()?.contextWindow, 8192);
    assert.equal(session.getContextUsage()?.tokens, 27);
    await session.prompt(recentPrompt);
    const originalIds = manager.getEntries().map((e) => e.id);
    const result = await session.compact('Keep important facts.');
    assert.ok(result.summary.includes('Qingluan.'));
    assert.ok(result.firstKeptEntryId);
    assert.ok(result.usage);
    assert.ok(
      events.some(
        (event) =>
          event.type === 'compaction_end' &&
          event.reason === 'manual' &&
          !event.aborted &&
          event.result,
      ),
    );
    assert.ok(originalIds.every((id) => manager.getEntry(id)));
    assert.ok(manager.getEntries().some((e) => e.type === 'compaction'));
    assert.equal(session.getContextUsage()?.tokens, null);
    assert.equal(session.getContextUsage()?.percent, null);
    assert.ok(session.getSessionStats().tokens.total > 54);
    await session.prompt('SP-07 after compaction');
    const request = local.requests.at(-1);
    assert.ok(request?.includes('Qingluan.'));
    assert.ok(request?.includes('RECENT_CONTEXT_UNIQUE'));
    assert.ok(!request?.includes('OLD_CONTEXT_UNIQUE'));
    assert.equal(session.getContextUsage()?.tokens, 27);
    const file = session.sessionFile;
    assert.ok(file);
    assert.ok(
      SessionManager.open(file)
        .getEntries()
        .some((e) => e.type === 'compaction'),
    );
    t.diagnostic(
      'Provider usage aggregated; manual compaction appended summary, retained original entries; context unknown until next response; actual next request uses summary and recent history',
    );
  },
);

test(
  'SP-07: automatic threshold compaction uses SDK lifecycle',
  timeout,
  async (t) => {
    const local = await openLocalModel(t, async (response, n) => {
      if (n === 2) highUsage(response);
      else await streamCompletion(response);
    });
    const runtime = await local.openRuntime();
    const { session } = runtime;
    runtime.services.settingsManager.applyOverrides({
      compaction: { enabled: true, reserveTokens: 512, keepRecentTokens: 32 },
    });
    const events: AgentSessionEvent[] = [];
    session.subscribe((event) => events.push(event));
    await session.prompt(oldPrompt);
    await session.prompt(recentPrompt);
    assert.ok(
      events.some(
        (e) => e.type === 'compaction_start' && e.reason === 'threshold',
      ),
    );
    assert.ok(
      events.some(
        (e) =>
          e.type === 'compaction_end' &&
          e.reason === 'threshold' &&
          e.result &&
          !e.aborted,
      ),
    );
    assert.ok(
      session.sessionManager.getEntries().some((e) => e.type === 'compaction'),
    );
    assert.ok(
      local.requests.length > 2,
      'SDK made an actual summarization request',
    );
    assert.equal(session.isIdle, true);
    t.diagnostic(
      'Fixture provider high usage triggered native automatic threshold compaction; actual summary request and successful event observed',
    );
  },
);

test(
  'SP-07: failed manual compaction does not write a false checkpoint',
  timeout,
  async (t) => {
    const local = await openLocalModel(t, async (response, n) => {
      if (n === 3) {
        response.writeHead(401, { 'Content-Type': 'application/json' });
        response.end(
          JSON.stringify({ error: { message: 'Fixture auth failure' } }),
        );
      } else await streamCompletion(response);
    });
    const runtime = await local.openRuntime();
    const { session } = runtime;
    runtime.services.settingsManager.applyOverrides({
      compaction: { enabled: false, reserveTokens: 512, keepRecentTokens: 32 },
    });
    await session.prompt(oldPrompt);
    await session.prompt(recentPrompt);
    const original = session.sessionManager.getEntries().map((e) => e.id);
    const events: AgentSessionEvent[] = [];
    session.subscribe((e) => events.push(e));
    await assert.rejects(session.compact());
    assert.ok(
      !session.sessionManager.getEntries().some((e) => e.type === 'compaction'),
    );
    assert.ok(original.every((id) => session.sessionManager.getEntry(id)));
    assert.ok(
      events.some((e) => e.type === 'compaction_end' && e.errorMessage),
    );
    assert.equal(session.isIdle, true);
    await session.prompt('SP-07 continue after summary failure');
    assert.ok(local.requests.at(-1)?.includes('OLD_CONTEXT_UNIQUE'));
    t.diagnostic(
      'Failed summary rejected without compaction checkpoint, preserved history and session reusable',
    );
  },
);
