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

/** Pi tool details describe actual output limits; text length alone does not. */
export function isToolResultTruncated(details: unknown): boolean {
  if (!details || typeof details !== 'object') return false;
  const data = details as Record<string, unknown>;
  const truncation = data.truncation as { truncated?: unknown } | undefined;
  return (
    truncation?.truncated === true ||
    data.linesTruncated === true ||
    [
      data.matchLimitReached,
      data.resultLimitReached,
      data.entryLimitReached,
    ].some((limit) => typeof limit === 'number' && limit > 0)
  );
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
      !('name' in block)
    ) {
      return [];
    }
    const input =
      'arguments' in block &&
      block.arguments &&
      typeof block.arguments === 'object'
        ? (block.arguments as Record<string, unknown>)
        : {};
    return [
      {
        id: String(block.id),
        name: String(block.name),
        input,
        status: 'running',
      },
    ];
  });
}
