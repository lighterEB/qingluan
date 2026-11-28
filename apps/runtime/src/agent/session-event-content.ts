import type { TimelineToolCall } from '../transport/events.js';

export function extractText(content: unknown): string {
  if (typeof content === 'string') return content;
  if (!Array.isArray(content)) return '';
  let result = '';
  for (const block of content) {
    if (
      block &&
      typeof block === 'object' &&
      'type' in block &&
      block.type === 'text' &&
      'text' in block &&
      typeof block.text === 'string'
    ) {
      result += block.text;
    }
  }
  return result;
}

export function extractThinking(content: unknown): string {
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

export function extractToolCalls(content: unknown): TimelineToolCall[] {
  if (!Array.isArray(content)) return [];
  return content.flatMap((block): TimelineToolCall[] => {
    if (
      !block ||
      typeof block !== 'object' ||
      !('type' in block) ||
      block.type !== 'toolCall' ||
      !('id' in block) ||
      !('name' in block) ||
      typeof block.id !== 'string' ||
      typeof block.name !== 'string'
    ) {
      return [];
    }
    const input =
      'arguments' in block &&
      block.arguments &&
      typeof block.arguments === 'object'
        ? (block.arguments as Record<string, unknown>)
        : {};
    return [{ id: block.id, name: block.name, input, status: 'running' }];
  });
}
