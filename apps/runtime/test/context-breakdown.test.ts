import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SessionEntry } from '@earendil-works/pi-coding-agent';
import { buildContextBreakdown } from '../src/agent/session-context-breakdown.js';

const meta = { id: 'm', timestamp: '2026-12-23', parentId: null };
function response(totalTokens: number): SessionEntry {
  return {
    ...meta,
    type: 'message',
    message: {
      role: 'assistant',
      timestamp: 1,
      api: 'openai-completions',
      provider: 'openai',
      model: 'test',
      stopReason: 'stop',
      content: [],
      usage: {
        input: totalTokens - 3,
        cacheRead: 2,
        cacheWrite: 0,
        output: 1,
        totalTokens,
        cost: { input: 0, output: 0, cacheRead: 0, cacheWrite: 0, total: 0 },
      },
    },
  };
}
void test('请求用量独立于内容估算，压缩后重建基线', () => {
  const result = buildContextBreakdown(
    [
      { role: 'user', content: 'hello', timestamp: 1 },
      { role: 'system', content: 'system', timestamp: 0 },
    ],
    [
      response(30),
      response(44),
      {
        ...meta,
        type: 'compaction',
        summary: 'test',
        firstKeptEntryId: 'm',
        tokensBefore: 44,
      },
      response(10),
      response(8),
    ],
    1,
  );
  assert.ok(result);
  assert.deepEqual(
    result.timeline.map((p) => p.tokens),
    [null, 14, null, -2],
  );
  assert.equal(result.timeline[2].reset, true);
  assert.equal(result.timeline[3].cache, 2);
  assert.equal(result.accuracy, 'mismatch');
  assert.ok(result.estimated > result.total);
});
void test('已编辑的投影不再链接历史正文', () => {
  const result = buildContextBreakdown(
    [{ role: 'user', content: 'replacement', timestamp: 1 }],
    [
      {
        ...meta,
        type: 'context_edit',
        targetId: 'original',
        replacement: { content: 'replacement' },
      },
    ],
    100,
    null,
    [{ entryId: 'original', messageId: 'old' }],
  );
  const detail = result?.items.find((i) => i.id === 'messages')?.details[0];
  assert.equal(detail?.label, 'replacement');
  assert.equal(detail?.messageId, undefined);
});
void test('未知用量不估算，历史截取保留原序号', () => {
  assert.equal(buildContextBreakdown([], [], null), null);
  const points = buildContextBreakdown(
    [],
    Array.from({ length: 205 }, (_, i) => response(i + 4)),
    48,
  )?.timeline;
  assert.equal(points?.[0].index, 6);
  assert.equal(points?.[0].tokens, 1);
});
void test('明细仅来自当前投影，按大小排序并限制返回量', () => {
  const data = buildContextBreakdown(
    Array.from({ length: 15 }, (_, i) => ({
      role: 'user',
      content: 'test'.repeat(i + 1),
      timestamp: i,
    })),
    [response(300)],
    300,
  );
  assert.ok(data);
  const bucket = data.items.find((i) => i.id === 'messages');
  assert.ok(bucket);
  assert.equal(bucket.count, 15);
  assert.equal(bucket.details.length, 12);
  assert.equal(bucket.details[0].source, 15);
  assert.equal(bucket.details[0].tokens, 15);
  assert.equal(
    data.items.reduce((sum, i) => sum + i.tokens, 0),
    300,
  );
});
