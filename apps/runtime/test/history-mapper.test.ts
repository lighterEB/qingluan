import assert from 'node:assert/strict';
import { test } from 'node:test';

import type { SessionEntry } from '@earendil-works/pi-coding-agent';

import {
  ABORTED_MESSAGE_METADATA_TYPE,
  APPROVAL_RESOLUTION_METADATA_TYPE,
  mapBranchEntriesToTimeline,
} from '../src/agent/history-mapper.js';

void test('aborted metadata normalizes stopReason without matching error text', () => {
  const entries = [
    {
      type: 'message',
      id: 'entry-a1',
      parentId: null,
      timestamp: '2026-12-08T00:00:00Z',
      message: {
        role: 'assistant',
        content: [{ type: 'text', text: '部分回复' }],
        stopReason: 'error',
        errorMessage: 'upstream transport closed with code 499',
      },
    },
    {
      type: 'custom',
      id: 'entry-c1',
      parentId: 'entry-a1',
      timestamp: '2026-12-08T00:00:01Z',
      customType: ABORTED_MESSAGE_METADATA_TYPE,
      data: { targetEntryId: 'entry-a1' },
    },
  ] as unknown as SessionEntry[];

  const timeline = mapBranchEntriesToTimeline(entries);
  assert.equal(timeline.length, 1);
  assert.equal(timeline[0].stopReason, 'aborted');
  assert.equal(timeline[0].text, '部分回复');
  assert.equal(
    timeline[0].errorMessage,
    'upstream transport closed with code 499',
  );
});

void test('approval resolution metadata distinguishes denied, cancelled, failed, and pending calls', () => {
  const entries = [
    {
      type: 'message',
      id: 'entry-a2',
      parentId: null,
      timestamp: '2026-12-08T00:00:00Z',
      message: {
        role: 'assistant',
        content: [
          { type: 'toolCall', id: 't-deny', name: 'bash', arguments: {} },
          { type: 'toolCall', id: 't-cancel', name: 'write', arguments: {} },
          { type: 'toolCall', id: 't-fail', name: 'bash', arguments: {} },
          { type: 'toolCall', id: 't-wait', name: 'write', arguments: {} },
        ],
        stopReason: 'toolUse',
      },
    },
    {
      type: 'custom',
      id: 'entry-r1',
      parentId: 'entry-a2',
      timestamp: '2026-12-08T00:00:01Z',
      customType: APPROVAL_RESOLUTION_METADATA_TYPE,
      data: { toolCallId: 't-deny', decision: 'deny' },
    },
    {
      type: 'message',
      id: 'entry-tr1',
      parentId: 'entry-r1',
      timestamp: '2026-12-08T00:00:02Z',
      message: {
        role: 'toolResult',
        toolCallId: 't-deny',
        isError: true,
        content: [{ type: 'text', text: '用户拒绝执行该操作' }],
      },
    },
    {
      type: 'message',
      id: 'entry-tr2',
      parentId: 'entry-tr1',
      timestamp: '2026-12-08T00:00:03Z',
      message: {
        role: 'toolResult',
        toolCallId: 't-cancel',
        isError: true,
        content: [{ type: 'text', text: '任务已停止' }],
      },
    },
    {
      type: 'custom',
      id: 'entry-r2',
      parentId: 'entry-tr2',
      timestamp: '2026-12-08T00:00:04Z',
      customType: APPROVAL_RESOLUTION_METADATA_TYPE,
      data: { toolCallId: 't-cancel', decision: 'cancelled' },
    },
    {
      type: 'message',
      id: 'entry-tr3',
      parentId: 'entry-r2',
      timestamp: '2026-12-08T00:00:05Z',
      message: {
        role: 'toolResult',
        toolCallId: 't-fail',
        isError: true,
        content: [{ type: 'text', text: 'exit code 1' }],
      },
    },
  ] as unknown as SessionEntry[];

  const timeline = mapBranchEntriesToTimeline(
    entries,
    undefined,
    new Set(['t-wait']),
  );
  const byId = new Map(
    (timeline[0].toolCalls ?? []).map((call) => [call.id, call]),
  );
  assert.equal(byId.get('t-deny')?.status, 'denied');
  assert.equal(byId.get('t-deny')?.output, '用户拒绝执行该操作');
  assert.equal(byId.get('t-cancel')?.status, 'cancelled');
  assert.equal(byId.get('t-cancel')?.output, '任务已停止');
  assert.equal(byId.get('t-fail')?.status, 'failed');
  assert.equal(byId.get('t-wait')?.status, 'pending_approval');
});
