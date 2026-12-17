import type { Usage } from '@earendil-works/pi-ai';

import type { TimelineMessageUsage } from '../transport/events.js';

function usageTokenCount(usage: Usage): number {
  return (
    (usage.input || 0) +
    (usage.output || 0) +
    (usage.cacheRead || 0) +
    (usage.cacheWrite || 0) +
    (usage.totalTokens || 0)
  );
}

export function hasUsage(usage: Usage | undefined): usage is Usage {
  return Boolean(usage && usageTokenCount(usage) > 0);
}

export function summarizeSessionUsage(messages: readonly unknown[]): {
  summary?: TimelineMessageUsage;
  costUsd?: number;
} {
  let input = 0;
  let output = 0;
  let cacheRead = 0;
  let cacheWrite = 0;
  let totalTokens = 0;
  let costUsd = 0;
  let costKnown = true;
  let hasAnyUsage = false;
  for (const msg of messages) {
    if (!msg || typeof msg !== 'object') continue;
    const rec = msg as { role?: string; usage?: Usage };
    if (rec.role !== 'assistant' || !hasUsage(rec.usage)) continue;
    hasAnyUsage = true;
    input += rec.usage.input || 0;
    output += rec.usage.output || 0;
    cacheRead += rec.usage.cacheRead || 0;
    cacheWrite += rec.usage.cacheWrite || 0;
    totalTokens += rec.usage.totalTokens || 0;
    const totalCost = rec.usage.cost?.total || 0;
    costUsd += totalCost;
    if (totalCost === 0 && rec.usage.cost?.totalFromProvider !== true) {
      costKnown = false;
    }
  }
  if (!hasAnyUsage) return {};
  return {
    summary: { input, output, cacheRead, cacheWrite, totalTokens },
    ...(costKnown ? { costUsd } : {}),
  };
}
