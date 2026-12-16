import type { SessionEntry } from '@earendil-works/pi-coding-agent';

import type { TimelineMessage } from '../transport/events.js';
import { ATTACHMENT_METADATA_TYPE } from './message-attachments.js';
import {
  imageAttachmentsFromContent,
  isAttachmentMetadata,
  mapMessageAttachments,
} from './message-attachment-history.js';
import {
  extractAssistantMeta,
  extractDurationMs,
  extractText,
  extractThinking,
  extractToolCalls,
  isToolResultTruncated,
  toIsoTimestamp,
} from './session-event-content.js';

export const TURN_ASSISTANT_METADATA_TYPE = 'qingluan:turn-assistant';
export const ABORTED_MESSAGE_METADATA_TYPE = 'qingluan:message-aborted';
export const APPROVAL_RESOLUTION_METADATA_TYPE = 'qingluan:approval-resolution';
export const AUTO_APPROVED_METADATA_TYPE = 'qingluan:tool-auto-approved';

type BlockedApprovalDecision = 'deny' | 'cancelled';

export function mapBranchEntriesToTimeline(
  entries: readonly SessionEntry[],
  idForEntry?: (entryId: string) => string | undefined,
  pendingApprovalToolCallIds?: ReadonlySet<string>,
): TimelineMessage[] {
  const state: TimelineMappingState = {
    messages: [],
    messageIndexByEntryId: new Map(),
    messageContentByEntryId: new Map(),
    toolCallIndex: new Map(),
    blockedApprovals: new Map(),
    autoApprovals: new Map(),
    pendingApprovalToolCallIds,
    idForEntry,
  };
  for (const entry of entries) mapEntryToTimeline(entry, state);
  return state.messages;
}

interface TimelineMappingState {
  turnAssistant?: { assistantId: string; assistantName: string };
  readonly messages: TimelineMessage[];
  readonly messageIndexByEntryId: Map<string, number>;
  readonly messageContentByEntryId: Map<string, unknown>;
  readonly toolCallIndex: Map<
    string,
    { messageIndex: number; callIndex: number }
  >;
  readonly blockedApprovals: Map<string, BlockedApprovalDecision>;
  readonly autoApprovals: Map<string, string>;
  readonly pendingApprovalToolCallIds?: ReadonlySet<string>;
  readonly idForEntry?: (entryId: string) => string | undefined;
}

function mapEntryToTimeline(
  entry: SessionEntry,
  state: TimelineMappingState,
): void {
  if (entry.type === 'custom') {
    mapCustomEntry(entry, state);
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

function mapCustomEntry(
  entry: Extract<SessionEntry, { type: 'custom' }>,
  state: TimelineMappingState,
): void {
  if (entry.customType === TURN_ASSISTANT_METADATA_TYPE) {
    const data = entry.data as Record<string, unknown> | undefined;
    if (
      typeof data?.assistantId === 'string' &&
      typeof data.assistantName === 'string'
    ) {
      state.turnAssistant = {
        assistantId: data.assistantId,
        assistantName: data.assistantName,
      };
    }
  } else if (entry.customType === ATTACHMENT_METADATA_TYPE) {
    mapAttachmentMetadata(entry, state);
  } else if (entry.customType === ABORTED_MESSAGE_METADATA_TYPE) {
    mapAbortedMessageMetadata(entry, state);
  } else if (entry.customType === APPROVAL_RESOLUTION_METADATA_TYPE) {
    mapApprovalResolutionMetadata(entry, state);
  } else if (entry.customType === AUTO_APPROVED_METADATA_TYPE) {
    mapAutoApprovedMetadata(entry, state);
  }
}

function mapAutoApprovedMetadata(
  entry: Extract<SessionEntry, { type: 'custom' }>,
  state: TimelineMappingState,
): void {
  const data = entry.data as Record<string, unknown> | undefined;
  const toolCallId =
    data && typeof data.toolCallId === 'string' ? data.toolCallId : null;
  const reason = data && typeof data.reason === 'string' ? data.reason : '';
  if (!toolCallId) return;
  state.autoApprovals.set(toolCallId, reason);
  const loc = state.toolCallIndex.get(toolCallId);
  if (!loc) return;
  const target = state.messages[loc.messageIndex];
  if (!target.toolCalls) return;
  state.messages[loc.messageIndex] = {
    ...target,
    toolCalls: target.toolCalls.map((call, idx) =>
      idx === loc.callIndex
        ? { ...call, autoApproved: true, autoApprovalReason: reason }
        : call,
    ),
  };
}

function mapAbortedMessageMetadata(
  entry: Extract<SessionEntry, { type: 'custom' }>,
  state: TimelineMappingState,
): void {
  const data = entry.data as Record<string, unknown> | undefined;
  const targetEntryId =
    data && typeof data.targetEntryId === 'string' ? data.targetEntryId : null;
  if (!targetEntryId) return;
  const messageIndex = state.messageIndexByEntryId.get(targetEntryId);
  const message =
    messageIndex === undefined ? undefined : state.messages[messageIndex];
  if (messageIndex === undefined || message?.role !== 'assistant') return;
  state.messages[messageIndex] = { ...message, stopReason: 'aborted' };
}

function mapApprovalResolutionMetadata(
  entry: Extract<SessionEntry, { type: 'custom' }>,
  state: TimelineMappingState,
): void {
  const data = entry.data as Record<string, unknown> | undefined;
  const toolCallId =
    data && typeof data.toolCallId === 'string' ? data.toolCallId : null;
  const decision = data?.decision;
  if (!toolCallId || (decision !== 'deny' && decision !== 'cancelled')) return;
  state.blockedApprovals.set(toolCallId, decision);
  const loc = state.toolCallIndex.get(toolCallId);
  if (!loc) return;
  const target = state.messages[loc.messageIndex];
  if (!target.toolCalls) return;
  const status = decision === 'deny' ? 'denied' : 'cancelled';
  state.messages[loc.messageIndex] = {
    ...target,
    toolCalls: target.toolCalls.map((call, idx) =>
      idx === loc.callIndex ? { ...call, status } : call,
    ),
  };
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
    timestamp: toIsoTimestamp(msg.timestamp ?? entry.timestamp),
  });
  state.messageIndexByEntryId.set(entry.id, messageIndex);
  state.messageContentByEntryId.set(entry.id, msg.content);
}

function appendAssistantMessage(
  entry: Extract<SessionEntry, { type: 'message' }>,
  msg: Record<string, unknown>,
  state: TimelineMappingState,
): void {
  const toolCalls = extractToolCalls(msg.content).map((call) => {
    const autoReason = state.autoApprovals.get(call.id);
    const withAuto =
      autoReason !== undefined
        ? { ...call, autoApproved: true, autoApprovalReason: autoReason }
        : call;
    const blocked = state.blockedApprovals.get(call.id);
    if (blocked) {
      return {
        ...withAuto,
        status:
          blocked === 'deny' ? ('denied' as const) : ('cancelled' as const),
      };
    }
    if (state.pendingApprovalToolCallIds?.has(call.id)) {
      return { ...withAuto, status: 'pending_approval' as const };
    }
    return withAuto;
  });
  const thinking = extractThinking(msg.content);
  const messageIndex = state.messages.length;
  toolCalls.forEach((toolCall, callIndex) => {
    state.toolCallIndex.set(toolCall.id, { messageIndex, callIndex });
  });
  state.messages.push({
    id: state.idForEntry?.(entry.id) ?? entry.id,
    role: 'assistant',
    ...state.turnAssistant,
    text: extractText(msg.content),
    ...(thinking ? { thinking } : {}),
    timestamp: toIsoTimestamp(msg.timestamp ?? entry.timestamp),
    ...extractAssistantMeta(msg),
    stopReason: typeof msg.stopReason === 'string' ? msg.stopReason : undefined,
    errorMessage:
      typeof msg.errorMessage === 'string' ? msg.errorMessage : undefined,
    ...(toolCalls.length > 0 ? { toolCalls } : {}),
  });
  state.messageIndexByEntryId.set(entry.id, messageIndex);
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
  const blocked = toolCallId
    ? state.blockedApprovals.get(toolCallId)
    : undefined;
  const status =
    blocked === 'deny'
      ? ('denied' as const)
      : blocked === 'cancelled'
        ? ('cancelled' as const)
        : isError
          ? ('failed' as const)
          : ('completed' as const);
  const durationMs = extractDurationMs(msg.durationMs);
  const updatedCalls = existingCalls.map((call, callIndex) =>
    callIndex === loc.callIndex
      ? {
          ...call,
          output,
          isError,
          truncated: isToolResultTruncated(msg.details),
          ...(durationMs !== undefined ? { durationMs } : {}),
          status,
        }
      : call,
  );
  state.messages[loc.messageIndex] = {
    ...targetMessage,
    toolCalls: updatedCalls,
  };
}
