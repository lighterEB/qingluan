import assert from 'node:assert/strict';
import { test } from 'node:test';

import type {
  AgentSession,
  AgentSessionEvent,
} from '@earendil-works/pi-coding-agent';

import { attachSessionEventBridge } from '../src/agent/session-events.js';
import type {
  RuntimeWsEvent,
  SessionRunStatus,
} from '../src/transport/events.js';
import type { WsHub } from '../src/transport/ws-hub.js';

function createBridgeHarness() {
  let listener: ((event: AgentSessionEvent) => void) | undefined;
  const session = {
    model: { provider: 'openai', id: 'gpt-4o-mini' },
    thinkingLevel: 'medium',
    subscribe(fn: (event: AgentSessionEvent) => void) {
      listener = fn;
      return () => {
        listener = undefined;
      };
    },
  } as unknown as AgentSession;
  const events: RuntimeWsEvent[] = [];
  const wsHub = {
    broadcast: (event: RuntimeWsEvent) => events.push(event),
  } as unknown as WsHub;
  let status: SessionRunStatus = 'idle';
  attachSessionEventBridge('s1', session, wsHub, {
    getStatus: () => status,
    setStatus: (next) => {
      status = next;
    },
    onSettled: (next) => {
      status = next;
    },
    onQueueUpdate: () => {},
    takePendingMessageMetadata: () => undefined,
    onMessagePersisted: () => {},
    onUserMessagePersisted: () => {},
  });
  return {
    events,
    emit: (event: unknown) => listener?.(event as AgentSessionEvent),
  };
}

function replaySampleTurn(emit: (event: unknown) => void, startedAt: number) {
  const baseMsg = {
    role: 'assistant',
    provider: 'openai',
    model: 'gpt-4o-mini',
    thinkingLevel: 'medium',
    timestamp: startedAt,
  };
  emit({ type: 'agent_start' });
  emit({ type: 'message_start', message: { ...baseMsg, content: [] } });
  emit({
    type: 'message_update',
    assistantMessageEvent: { type: 'thinking_start', contentIndex: 0 },
  });
  emit({
    type: 'message_update',
    assistantMessageEvent: {
      type: 'thinking_delta',
      contentIndex: 0,
      delta: 'plan',
    },
  });
  emit({
    type: 'message_update',
    assistantMessageEvent: {
      type: 'toolcall_start',
      contentIndex: 1,
      partial: { content: [{ type: 'thinking' }, { name: 'read' }] },
    },
  });
  emit({
    type: 'tool_execution_start',
    toolCallId: 'tc-1',
    toolName: 'read',
    args: { path: 'README.md' },
  });
  emit({
    type: 'tool_execution_end',
    toolCallId: 'tc-1',
    toolName: 'read',
    result: { content: [{ type: 'text', text: 'hello' }] },
    isError: false,
    durationMs: 42.4,
  });
  emit({ type: 'turn_start' });
  emit({
    type: 'message_update',
    assistantMessageEvent: {
      type: 'text_delta',
      contentIndex: 0,
      delta: 'done',
    },
  });
  emit({
    type: 'message_end',
    message: {
      ...baseMsg,
      durationMs: 910.2,
      usage: {
        input: 50,
        output: 20,
        cacheRead: 0,
        cacheWrite: 0,
        totalTokens: 70,
      },
      content: [{ type: 'text', text: 'done' }],
      stopReason: 'stop',
    },
  });
  emit({ type: 'agent_settled', aborted: false });
}

void test('event bridge emits deduplicated session.activity phases and forwards native metadata', () => {
  const { events, emit } = createBridgeHarness();
  replaySampleTurn(emit, Date.parse('2026-12-09T02:00:00.500Z'));

  const activities = events.filter(
    (event) => event.type === 'session.activity',
  );
  assert.deepEqual(
    activities.map((item) => [item.phase, item.toolName, item.modelId]),
    [
      ['requesting', undefined, 'gpt-4o-mini'],
      ['thinking', undefined, 'gpt-4o-mini'],
      ['preparing_tool', 'read', 'gpt-4o-mini'],
      ['requesting', undefined, 'gpt-4o-mini'],
      ['responding', undefined, 'gpt-4o-mini'],
    ],
  );
  assert.equal(
    events.find((event) => event.type === 'tool.end')?.durationMs,
    42,
  );
  const completed = events.find((event) => event.type === 'message.complete');
  assert.equal(completed?.message.timestamp, '2026-12-09T02:00:00.500Z');
  assert.equal(completed?.message.durationMs, 910);
  assert.equal(completed?.message.thinkingLevel, 'medium');
  assert.equal(completed?.message.usage?.totalTokens, 70);
});
