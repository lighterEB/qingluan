import type {
  TimelineMessageUsage,
  TimelineToolCall,
} from '../transport/events.js';

export function toIsoTimestamp(raw: unknown): string {
  if (typeof raw === 'number' && Number.isFinite(raw)) {
    return new Date(raw).toISOString();
  }
  if (typeof raw === 'string' && raw.length > 0) return raw;
  return new Date().toISOString();
}

export function extractDurationMs(raw: unknown): number | undefined {
  return typeof raw === 'number' && Number.isFinite(raw) && raw >= 0
    ? Math.round(raw)
    : undefined;
}

function nonNegativeNumber(raw: unknown): number | undefined {
  return typeof raw === 'number' && Number.isFinite(raw) && raw >= 0
    ? raw
    : undefined;
}

export function extractMessageUsage(
  raw: unknown,
): TimelineMessageUsage | undefined {
  if (!raw || typeof raw !== 'object') return undefined;
  const data = raw as Record<string, unknown>;
  const input = nonNegativeNumber(data.input);
  const output = nonNegativeNumber(data.output);
  const totalTokens = nonNegativeNumber(data.totalTokens);
  if (
    input === undefined ||
    output === undefined ||
    totalTokens === undefined
  ) {
    return undefined;
  }
  const cacheRead = nonNegativeNumber(data.cacheRead) ?? 0;
  const cacheWrite = nonNegativeNumber(data.cacheWrite) ?? 0;
  const reasoning = nonNegativeNumber(data.reasoning);
  if (
    input === 0 &&
    output === 0 &&
    cacheRead === 0 &&
    cacheWrite === 0 &&
    totalTokens === 0
  ) {
    return undefined;
  }
  return {
    input,
    output,
    cacheRead,
    cacheWrite,
    ...(reasoning !== undefined ? { reasoning } : {}),
    totalTokens,
  };
}

export function extractAssistantMeta(msg: Record<string, unknown>): {
  modelProvider?: string;
  modelId?: string;
  thinkingLevel?: string;
  durationMs?: number;
  usage?: TimelineMessageUsage;
} {
  const thinkingLevel =
    typeof msg.thinkingLevel === 'string' && msg.thinkingLevel.length > 0
      ? msg.thinkingLevel
      : undefined;
  const durationMs = extractDurationMs(msg.durationMs);
  const usage = extractMessageUsage(msg.usage);
  return {
    modelProvider: typeof msg.provider === 'string' ? msg.provider : undefined,
    modelId: typeof msg.model === 'string' ? msg.model : undefined,
    ...(thinkingLevel ? { thinkingLevel } : {}),
    ...(durationMs !== undefined ? { durationMs } : {}),
    ...(usage ? { usage } : {}),
  };
}

export function extractToolCallStartName(
  sub: Record<string, unknown>,
): string | undefined {
  const index = sub.contentIndex;
  const partial = sub.partial as { content?: unknown } | undefined;
  if (typeof index !== 'number' || !Array.isArray(partial?.content)) {
    return undefined;
  }
  const block = partial.content[index] as { name?: unknown } | undefined;
  return typeof block?.name === 'string' && block.name.length > 0
    ? block.name
    : undefined;
}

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
