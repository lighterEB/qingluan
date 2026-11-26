import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
import { readFile } from 'node:fs/promises';
import type { ServerResponse } from 'node:http';
import { join } from 'node:path';
import { test } from 'node:test';

import type {
  AgentSessionEvent,
  ExtensionFactory,
} from '@earendil-works/pi-coding-agent';

import { openLocalModel, streamCompletion, writeChunk } from './local-model.js';

export function streamTool(
  response: ServerResponse,
  name: string,
  input: object,
  id: string,
): void {
  response.writeHead(200, { 'Content-Type': 'text/event-stream' });
  writeChunk(response, { role: 'assistant' });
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

const timeout = { timeout: 20_000 };

test(
  'SP-05: actual write, read, edit, shell and async approval denial',
  timeout,
  async (t) => {
    const pending = Promise.withResolvers<string>();
    const decision = Promise.withResolvers<void>();
    const calls = [
      ['write', { path: 'note.txt', content: 'original' }],
      ['read', { path: 'note.txt' }],
      [
        'edit',
        {
          path: 'note.txt',
          edits: [{ oldText: 'original', newText: 'edited' }],
        },
      ],
      ['bash', { command: 'printf fixture-shell' }],
      ['write', { path: 'denied.txt', content: 'must not exist' }],
    ] as const;
    const extension: ExtensionFactory = (pi) => {
      pi.on('tool_call', async (event) => {
        if (event.toolCallId === 'call-1') {
          pending.resolve(event.toolCallId);
          await decision.promise;
        }
        if (event.toolCallId === 'call-5')
          return { block: true, reason: 'Fixture approval denied' };
      });
    };
    const local = await openLocalModel(
      t,
      async (response, n) => {
        const call = calls[n - 1];
        if (call) streamTool(response, call[0], call[1], 'call-' + n);
        else await streamCompletion(response);
      },
      undefined,
      {
        tools: ['write', 'read', 'edit', 'bash'],
        resources: { extensionFactories: [extension] },
      },
    );
    const runtime = await local.openRuntime();
    const events: AgentSessionEvent[] = [];
    runtime.session.subscribe((event) => events.push(event));
    const running = runtime.session.prompt('SP-05 tools');
    try {
      assert.equal(await pending.promise, 'call-1');
      assert.equal(existsSync(join(local.cwd, 'note.txt')), false);
      assert.equal(runtime.session.isIdle, false);
    } finally {
      decision.resolve();
    }
    await running;
    assert.equal(await readFile(join(local.cwd, 'note.txt'), 'utf8'), 'edited');
    assert.equal(existsSync(join(local.cwd, 'denied.txt')), false);
    assert.equal(local.requests.length, 6);
    assert.ok(local.requests[2].includes('original'));
    assert.ok(local.requests[4].includes('fixture-shell'));
    assert.ok(local.requests[5].includes('Fixture approval denied'));
    assert.ok(
      events.some(
        (event) => event.type === 'tool_execution_end' && event.isError,
      ),
    );
    assert.ok(
      events.some((event) => event.type === 'agent_settled' && !event.aborted),
    );
    t.diagnostic(
      'Approval awaited before write; real read/edit/bash results; denied tool result sent to model, agent continued',
    );
  },
);

test(
  'SP-05: abort while approval is pending requires hook cancellation',
  timeout,
  async (t) => {
    const waiting = Promise.withResolvers<void>();
    const extension: ExtensionFactory = (pi) => {
      pi.on('tool_call', async (_event, ctx) => {
        const signal = ctx.signal;
        assert.ok(signal);
        const cancelled = new Promise<void>((resolve) => {
          if (signal.aborted) resolve();
          else
            signal.addEventListener('abort', () => resolve(), { once: true });
        });
        waiting.resolve();
        await cancelled;
        return { block: true, reason: 'Approval cancelled' };
      });
    };
    const local = await openLocalModel(
      t,
      (response) => {
        streamTool(
          response,
          'write',
          { path: 'cancelled.txt', content: 'no' },
          'call-cancel',
        );
      },
      undefined,
      { tools: ['write'], resources: { extensionFactories: [extension] } },
    );
    const { session } = await local.openRuntime();
    const events: AgentSessionEvent[] = [];
    session.subscribe((event) => events.push(event));
    const running = session.prompt('SP-05 cancel approval');
    await waiting.promise;
    await session.abort();
    await running;
    assert.equal(existsSync(join(local.cwd, 'cancelled.txt')), false);
    assert.equal(session.isIdle, true);
    assert.equal(local.requests.length, 1);
    assert.ok(
      events.some((event) => event.type === 'agent_settled' && event.aborted),
    );
    t.diagnostic(
      'ctx.signal abort released the asynchronous approval hook; tool never wrote',
    );
  },
);

test('SP-05: cancel actual running shell tool', timeout, async (t) => {
  const local = await openLocalModel(
    t,
    (response) => {
      streamTool(
        response,
        'bash',
        {
          command:
            'printf started > started.txt; sleep 30; printf finished > finished.txt',
        },
        'call-shell',
      );
    },
    undefined,
    { tools: ['bash'] },
  );
  const { session } = await local.openRuntime();
  const events: AgentSessionEvent[] = [];
  session.subscribe((event) => events.push(event));
  const running = session.prompt('SP-05 cancel shell');
  const deadline = Date.now() + 5000;
  while (!existsSync(join(local.cwd, 'started.txt')) && Date.now() < deadline) {
    await new Promise((resolve) => setTimeout(resolve, 20));
  }
  try {
    assert.equal(
      await readFile(join(local.cwd, 'started.txt'), 'utf8'),
      'started',
    );
  } finally {
    await session.abort();
    await running;
  }
  assert.equal(existsSync(join(local.cwd, 'finished.txt')), false);
  assert.equal(session.isIdle, true);
  assert.ok(
    events.some((event) => event.type === 'agent_settled' && event.aborted),
  );
  t.diagnostic(
    'Actual shell started; abort prevents remaining command, already-written file remains',
  );
});
