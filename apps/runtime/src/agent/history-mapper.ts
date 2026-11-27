import type { SessionEntry } from '@earendil-works/pi-coding-agent';

import type { TimelineMessage, TimelineToolCall } from '../transport/events.js';

function extractTextParts(content: unknown): string {
  if (typeof content === 'string') return content;
  if (!Array.isArray(content)) return '';
  const parts: string[] = [];
  for (const block of content) {
    if (
      block &&
      typeof block === 'object' &&
      'type' in block &&
      block.type === 'text' &&
      'text' in block &&
      typeof block.text === 'string'
    ) {
      parts.push(block.text);
    }
  }
  return parts.join('');
}

function extractThinkingParts(content: unknown): string {
  if (!Array.isArray(content)) return '';
  const parts: string[] = [];
  for (const block of content) {
    if (
      block &&
      typeof block === 'object' &&
      'type' in block &&
      block.type === 'thinking' &&
      'thinking' in block &&
      typeof block.thinking === 'string'
    ) {
      parts.push(block.thinking);
    }
  }
  return parts.join('\n');
}

function extractToolCalls(content: unknown): TimelineToolCall[] {
  if (!Array.isArray(content)) return [];
  const calls: TimelineToolCall[] = [];
  for (const block of content) {
    if (
      block &&
      typeof block === 'object' &&
      'type' in block &&
      block.type === 'toolCall' &&
      'id' in block &&
      'name' in block
    ) {
      const id = String(block.id);
      const name = String(block.name);
      const args =
        'arguments' in block &&
        block.arguments &&
        typeof block.arguments === 'object'
          ? (block.arguments as Record<string, unknown>)
          : {};
      calls.push({
        id,
        name,
        input: args,
        status: 'completed',
      });
    }
  }
  return calls;
}

export function mapBranchEntriesToTimeline(
  entries: readonly SessionEntry[],
): TimelineMessage[] {
  const messages: TimelineMessage[] = [];
  const toolCallIndex = new Map<
    string,
    { messageIndex: number; callIndex: number }
  >();

  for (const entry of entries) {
    if (entry.type === 'compaction') {
      messages.push({
        id: entry.id,
        role: 'compaction',
        text: entry.summary,
        timestamp: entry.timestamp,
      });
      continue;
    }

    if (entry.type !== 'message') continue;
    const msg = entry.message as unknown as Record<string, unknown>;
    const role = msg.role;

    if (role === 'user') {
      messages.push({
        id: entry.id,
        role: 'user',
        text: extractTextParts(msg.content),
        timestamp: entry.timestamp,
      });
      continue;
    }

    if (role === 'assistant') {
      const toolCalls = extractToolCalls(msg.content);
      const thinking = extractThinkingParts(msg.content);
      const msgIndex = messages.length;
      for (let i = 0; i < toolCalls.length; i++) {
        toolCallIndex.set(toolCalls[i].id, {
          messageIndex: msgIndex,
          callIndex: i,
        });
      }
      messages.push({
        id: entry.id,
        role: 'assistant',
        text: extractTextParts(msg.content),
        ...(thinking ? { thinking } : {}),
        timestamp: entry.timestamp,
        modelProvider:
          typeof msg.provider === 'string' ? msg.provider : undefined,
        modelId: typeof msg.model === 'string' ? msg.model : undefined,
        stopReason:
          typeof msg.stopReason === 'string' ? msg.stopReason : undefined,
        errorMessage:
          typeof msg.errorMessage === 'string' ? msg.errorMessage : undefined,
        ...(toolCalls.length > 0 ? { toolCalls } : {}),
      });
      continue;
    }

    if (role === 'toolResult') {
      const toolCallId =
        typeof msg.toolCallId === 'string' ? msg.toolCallId : null;
      if (!toolCallId) continue;
      const loc = toolCallIndex.get(toolCallId);
      if (!loc) continue;
      const targetMsg = messages[loc.messageIndex];
      const existingCalls = targetMsg.toolCalls;
      if (!existingCalls) continue;
      const isError = Boolean(msg.isError);
      const output = extractTextParts(msg.content);
      const updatedCalls = existingCalls.map((call, idx) =>
        idx === loc.callIndex
          ? {
              ...call,
              output,
              isError,
              status: isError ? ('failed' as const) : ('completed' as const),
            }
          : call,
      );
      messages[loc.messageIndex] = { ...targetMsg, toolCalls: updatedCalls };
    }
  }

  return messages;
}
