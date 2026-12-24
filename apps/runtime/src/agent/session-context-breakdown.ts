import type { AgentMessage } from '@earendil-works/pi-agent-core';
import { getCurrentSystemMessage } from '@earendil-works/pi-ai';
import {
  calculateContextTokens,
  estimateTokens,
  type SessionEntry,
} from '@earendil-works/pi-coding-agent';
import type {
  ContextBreakdownCategoryId as Category,
  SessionContextBreakdownDto,
  SessionContextTimelinePointDto,
} from './session-types.js';

const MAX_POINTS = 200;
const MAX_DETAILS = 12;
const MAX_LABEL = 72;
const CONFIG = new Set<Category>([
  'system',
  'tools',
  'skills',
  'mcp',
  'unclassified',
]);
interface Part {
  label: string;
  tokens: number;
  source: number;
  messageId?: string;
  toolCallId?: string;
}
type Source = { entryId: string; messageId: string } | undefined;
function toolCategory(name: string): Category {
  switch (name) {
    case 'bash':
    case 'powershell':
      return 'terminal';
    case 'read':
    case 'edit':
    case 'write':
    case 'grep':
    case 'find':
    case 'ls':
      return 'files';
    case 'codemode':
    case 'code_mode':
      return 'code';
    default:
      return 'otherTools';
  }
}
function preview(text: string) {
  return (
    text.slice(0, MAX_LABEL).replace(/\s+/g, ' ').trim() +
    (text.length > MAX_LABEL ? '…' : '')
  );
}

// 仅使用当前投影。source 是投影中的消息序号，0 表示生效的系统配置。
function estimateParts(messages: AgentMessage[], refs: Source[]) {
  const parts = new Map<Category, Part[]>();
  const calls = new Map<string, Part>();
  function add(id: Category, source: number, label: string, tokens: number) {
    const part: Part = { source, label, tokens };
    if (id === 'messages' || id === 'thinking')
      part.messageId = refs[source - 1]?.messageId;
    const list = parts.get(id) ?? [];
    list.push(part);
    parts.set(id, list);
    return part;
  }
  const system = getCurrentSystemMessage(messages);
  if (system) {
    const base = { ...system, toolsAdded: undefined, sections: undefined };
    add('system', 0, '', estimateTokens(base));
    for (const [name, text] of Object.entries(system.sections ?? {})) {
      if (text)
        add(
          /skill/i.test(name) ? 'skills' : /mcp/i.test(name) ? 'mcp' : 'system',
          0,
          preview(name),
          estimateTokens({ ...base, content: text }),
        );
    }
    for (const tool of system.toolsAdded ?? []) {
      add(
        'tools',
        0,
        preview(tool.name),
        estimateTokens({ ...base, content: '', toolsAdded: [tool] }),
      );
    }
  }
  for (const [index, msg] of messages.entries()) {
    const n = index + 1;
    if (msg.role === 'system') continue;
    if (msg.role === 'assistant') {
      for (const block of msg.content) {
        const tokens = estimateTokens({ ...msg, content: [block] });
        if (block.type === 'toolCall') {
          const id = toolCategory(block.name);
          const target =
            id === 'terminal'
              ? block.arguments.command
              : id === 'files'
                ? block.arguments.path
                : undefined;
          const label = typeof target === 'string' ? target : block.name;
          const part = add(id, n, preview(label), tokens);
          calls.set(block.id, part);
        } else if (block.type === 'thinking') add('thinking', n, '', tokens);
        else add('messages', n, preview(block.text), tokens);
      }
    } else if (msg.role === 'toolResult') {
      const call = calls.get(msg.toolCallId);
      if (call) {
        call.tokens += estimateTokens(msg);
        const origin = refs[call.source - 1];
        if (origin && refs[index]) {
          call.messageId = origin.messageId;
          call.toolCallId = msg.toolCallId;
        }
        calls.delete(msg.toolCallId);
      } else
        add(
          toolCategory(msg.toolName),
          n,
          preview(msg.toolName),
          estimateTokens(msg),
        );
    } else if (msg.role === 'bashExecution')
      add('terminal', n, preview(msg.command), estimateTokens(msg));
    else if (msg.role === 'user') {
      const text =
        typeof msg.content === 'string'
          ? msg.content
          : msg.content.find((b) => b.type === 'text')?.text;
      add('messages', n, preview(text ?? ''), estimateTokens(msg));
    } else add('notices', n, '', estimateTokens(msg));
  }
  return parts;
}

// 关联相邻有效响应之间的活动，不将用量差值全部归给最后一个工具。
function requestHistory(branch: SessionEntry[]) {
  const points: SessionContextTimelinePointDto[] = [];
  let previous: number | undefined;
  let reset = false;
  let model: string | undefined;
  const categories = new Set<Category>();
  for (const entry of branch) {
    if (entry.type === 'compaction' || entry.type === 'context_edit') {
      previous = undefined;
      reset = true;
      categories.clear();
      continue;
    }
    if (entry.type !== 'message') continue;
    const msg = entry.message;
    if (msg.role === 'toolResult') categories.add(toolCategory(msg.toolName));
    if (msg.role === 'user') categories.add('messages');
    if (msg.role === 'bashExecution' && !msg.excludeFromContext)
      categories.add('terminal');
    if (
      msg.role !== 'assistant' ||
      msg.stopReason === 'error' ||
      msg.stopReason === 'aborted'
    )
      continue;
    for (const block of msg.content)
      categories.add(
        block.type === 'thinking'
          ? 'thinking'
          : block.type === 'toolCall'
            ? toolCategory(block.name)
            : 'messages',
      );
    const cumulative = calculateContextTokens(msg.usage);
    if (cumulative <= 0) continue;
    const currentModel = JSON.stringify([msg.provider, msg.model]);
    if (model !== undefined && model !== currentModel) {
      reset = true;
      previous = undefined;
    }
    model = currentModel;
    const ids = [...categories];
    points.push({
      index: points.length + 1,
      tokens: previous === undefined ? null : cumulative - previous,
      cumulative,
      cache: msg.usage.cacheRead,
      input: msg.usage.input + msg.usage.cacheRead + msg.usage.cacheWrite,
      reset,
      category: ids[0] ?? 'messages',
      categories: ids,
    });
    previous = cumulative;
    reset = false;
    categories.clear();
  }
  return points.slice(-MAX_POINTS);
}

export function buildContextBreakdown(
  messages: AgentMessage[],
  branch: SessionEntry[],
  total: number | null,
  compactAt: number | null = null,
  sources: Source[] = [],
): SessionContextBreakdownDto | null {
  if (total === null || total <= 0) return null;
  // 编辑后的投影不再对应原始历史，不能链接到已替换的正文或工具输出。
  const edited = new Set(
    branch.flatMap((e) => (e.type === 'context_edit' ? [e.targetId] : [])),
  );
  const parts = estimateParts(
    messages,
    sources.map((ref) => (ref && edited.has(ref.entryId) ? undefined : ref)),
  );
  let estimated = 0;
  for (const list of parts.values())
    for (const part of list) estimated += part.tokens;
  const accuracy =
    estimated > total * 1.15
      ? 'mismatch'
      : estimated > total * 1.05
        ? 'adjusted'
        : 'estimate';
  const scale = accuracy === 'mismatch' ? 1 : Math.min(1, total / estimated);
  let raw = 0,
    assigned = 0;
  const items: SessionContextBreakdownDto['items'][number][] = [];
  for (const [id, list] of parts) {
    const details: Part[] = [];
    let tokens = 0,
      count = 0;
    for (const part of list.sort((a, b) => b.tokens - a.tokens)) {
      raw += part.tokens;
      const boundary = Math.round(raw * scale);
      const value = boundary - assigned;
      assigned = boundary;
      if (!value) continue;
      tokens += value;
      count++;
      if (details.length < MAX_DETAILS)
        details.push({ ...part, tokens: value });
    }
    if (tokens)
      items.push({
        id,
        tokens,
        count,
        details,
        group: CONFIG.has(id) ? 'config' : 'session',
      });
  }
  if (estimated < total)
    items.push({
      id: 'unclassified',
      tokens: total - estimated,
      count: 0,
      details: [],
      group: 'config',
    });
  return {
    total,
    estimated,
    accuracy,
    compactAt,
    items: items.sort((a, b) => b.tokens - a.tokens),
    timeline: requestHistory(branch),
  };
}
