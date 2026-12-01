import type { SessionEntry } from '@earendil-works/pi-coding-agent';

import type { TimelineMessage } from '../transport/events.js';
import { ATTACHMENT_METADATA_TYPE } from './message-attachments.js';
import {
  imageAttachmentsFromContent,
  isAttachmentMetadata,
  mapMessageAttachments,
} from './message-attachment-history.js';
import {
  extractText,
  extractThinking,
  extractToolCalls,
} from './session-event-content.js';

export function mapBranchEntriesToTimeline(
  entries: readonly SessionEntry[],
  idForEntry?: (entryId: string) => string | undefined,
): TimelineMessage[] {
  const state: TimelineMappingState = {
    messages: [],
    messageIndexByEntryId: new Map(),
    messageContentByEntryId: new Map(),
    toolCallIndex: new Map(),
    idForEntry,
  };
  for (const entry of entries) mapEntryToTimeline(entry, state);
  return state.messages;
}

interface TimelineMappingState {
  readonly messages: TimelineMessage[];
  readonly messageIndexByEntryId: Map<string, number>;
  readonly messageContentByEntryId: Map<string, unknown>;
  readonly toolCallIndex: Map<
    string,
    { messageIndex: number; callIndex: number }
  >;
  readonly idForEntry?: (entryId: string) => string | undefined;
}

function mapEntryToTimeline(
  entry: SessionEntry,
  state: TimelineMappingState,
): void {
  if (entry.type === 'custom') {
    mapAttachmentMetadata(entry, state);
    return;
  }
  if (entry.type === 'compaction') {
    state.messages.push({
      id: entry.id,
      role: 'compaction',
      text: entry.summary,
      timestamp: entry.timestamp,
    });
    return;
  }
  if (entry.type !== 'message') return;
  const msg = entry.message as unknown as Record<string, unknown>;
  if (msg.role === 'user') appendUserMessage(entry, msg, state);
  if (msg.role === 'assistant') appendAssistantMessage(entry, msg, state);
  if (msg.role === 'toolResult') applyToolResult(msg, state);
}

function mapAttachmentMetadata(
  entry: Extract<SessionEntry, { type: 'custom' }>,
  state: TimelineMappingState,
): void {
  if (
    entry.customType !== ATTACHMENT_METADATA_TYPE ||
    !entry.data ||
    typeof entry.data !== 'object' ||
    !('targetEntryId' in entry.data) ||
    typeof entry.data.targetEntryId !== 'string' ||
    !isAttachmentMetadata(entry.data)
  ) {
    return;
  }
  const targetEntryId = entry.data.targetEntryId;
  const messageIndex = state.messageIndexByEntryId.get(targetEntryId);
  const message =
    messageIndex === undefined ? undefined : state.messages[messageIndex];
  if (messageIndex === undefined || message?.role !== 'user') return;
  state.messages[messageIndex] = {
    ...message,
    displayText: entry.data.displayText,
    attachments: mapMessageAttachments(
      entry.data,
      state.messageContentByEntryId.get(targetEntryId),
    ),
  };
}

function appendUserMessage(
  entry: Extract<SessionEntry, { type: 'message' }>,
  msg: Record<string, unknown>,
  state: TimelineMappingState,
): void {
  const attachments = imageAttachmentsFromContent(msg.content);
  const messageIndex = state.messages.length;
  state.messages.push({
    id: state.idForEntry?.(entry.id) ?? entry.id,
    role: 'user',
    text: extractText(msg.content),
    ...(attachments.length > 0 ? { attachments } : {}),
    timestamp: entry.timestamp,
  });
  state.messageIndexByEntryId.set(entry.id, messageIndex);
  state.messageContentByEntryId.set(entry.id, msg.content);
}

function appendAssistantMessage(
  entry: Extract<SessionEntry, { type: 'message' }>,
  msg: Record<string, unknown>,
  state: TimelineMappingState,
): void {
  const toolCalls = extractToolCalls(msg.content);
  const thinking = extractThinking(msg.content);
  const messageIndex = state.messages.length;
  toolCalls.forEach((toolCall, callIndex) => {
    state.toolCallIndex.set(toolCall.id, { messageIndex, callIndex });
  });
  state.messages.push({
    id: state.idForEntry?.(entry.id) ?? entry.id,
    role: 'assistant',
    text: extractText(msg.content),
    ...(thinking ? { thinking } : {}),
    timestamp: entry.timestamp,
    modelProvider: typeof msg.provider === 'string' ? msg.provider : undefined,
    modelId: typeof msg.model === 'string' ? msg.model : undefined,
    stopReason: typeof msg.stopReason === 'string' ? msg.stopReason : undefined,
    errorMessage:
      typeof msg.errorMessage === 'string' ? msg.errorMessage : undefined,
    ...(toolCalls.length > 0 ? { toolCalls } : {}),
  });
}

function applyToolResult(
  msg: Record<string, unknown>,
  state: TimelineMappingState,
): void {
  const toolCallId = typeof msg.toolCallId === 'string' ? msg.toolCallId : null;
  const loc = toolCallId ? state.toolCallIndex.get(toolCallId) : undefined;
  if (!loc) return;
  const targetMessage = state.messages[loc.messageIndex];
  const existingCalls = targetMessage.toolCalls;
  if (!existingCalls) return;
  const isError = Boolean(msg.isError);
  const output = extractText(msg.content);
  const updatedCalls = existingCalls.map((call, callIndex) =>
    callIndex === loc.callIndex
      ? {
          ...call,
          output,
          isError,
          status: isError ? ('failed' as const) : ('completed' as const),
        }
      : call,
  );
  state.messages[loc.messageIndex] = {
    ...targetMessage,
    toolCalls: updatedCalls,
  };
}
