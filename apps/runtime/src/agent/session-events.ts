import type {
  AgentSession,
  AgentSessionEvent,
} from '@earendil-works/pi-coding-agent';

import type { SessionRunStatus, TimelineMessage } from '../transport/events.js';
import type { WsHub } from '../transport/ws-hub.js';
import {
  SessionActivityTracker,
  handleCompactionEvent,
} from './session-event-activity.js';
import {
  extractAssistantMeta,
  extractDurationMs,
  extractText,
  extractThinking,
  extractToolCalls,
  extractToolCallStartName,
  isToolResultTruncated,
  toIsoTimestamp,
} from './session-event-content.js';
import { mapMessageAttachments } from './message-attachment-history.js';
import type { MessageAttachmentMetadata } from './message-attachment-history.js';

const STREAM_MESSAGE_ID_PREFIX = 'stream-';

export function formatStreamMessageId(sessionId: string, seq: number): string {
  return `${STREAM_MESSAGE_ID_PREFIX}${sessionId}-${seq}`;
}

export function parseStreamMessageSequence(
  sessionId: string,
  messageId: string,
): number | null {
  const prefix = `${STREAM_MESSAGE_ID_PREFIX}${sessionId}-`;
  if (!messageId.startsWith(prefix)) return null;
  const sequence = Number(messageId.slice(prefix.length));
  return Number.isInteger(sequence) ? sequence : null;
}

export interface SessionEventBridgeCallbacks {
  readonly getStatus: () => SessionRunStatus;
  readonly setStatus: (status: SessionRunStatus, errorMessage?: string) => void;
  readonly onSettled: (status: SessionRunStatus, errorMessage?: string) => void;
  readonly onQueueUpdate: () => void;
  readonly takePendingMessageMetadata: () =>
    MessageAttachmentMetadata | undefined;
  readonly getTurnAssistant?: () => {
    assistantId: string;
    assistantName: string;
  };
  readonly onMessagePersisted: (message: object, streamId: string) => void;
  readonly onUserMessagePersisted: (
    metadata: MessageAttachmentMetadata,
  ) => void;
  readonly onAssistantAborted?: (message: object) => void;
  readonly hasPendingApproval?: (toolCallId: string) => boolean;
}

interface BridgeState {
  msgSeq: number;
  activeMessageId: string | null;
  lastAssistantMessageId: string | null;
  activeRole: 'user' | 'assistant' | null;
  activeMessageMetadata?: MessageAttachmentMetadata;
  lastAssistantStopReason?: string;
  lastAssistantRawStopReason?: string;
  lastAssistantRawMessage?: object;
  lastAssistantError?: string;
  readonly activity: SessionActivityTracker;
}

function isNormalAssistantStopReason(reason: string | undefined): boolean {
  return reason === 'stop' || reason === 'length' || reason === 'toolUse';
}

function handleMessageLifecycleEvent(
  sessionId: string,
  event: AgentSessionEvent,
  wsHub: WsHub,
  state: BridgeState,
  callbacks: SessionEventBridgeCallbacks,
): boolean {
  if (event.type === 'message_start') {
    handleMessageStart(sessionId, event, wsHub, state, callbacks);
    return true;
  }
  if (event.type === 'message_update') {
    handleMessageUpdate(sessionId, event, wsHub, state);
    return true;
  }
  if (event.type !== 'message_end') return false;
  handleMessageEnd(sessionId, event, wsHub, state, callbacks);
  return true;
}

function handleMessageStart(
  sessionId: string,
  event: Extract<AgentSessionEvent, { type: 'message_start' }>,
  wsHub: WsHub,
  state: BridgeState,
  callbacks: SessionEventBridgeCallbacks,
): void {
  const msg = event.message as unknown as Record<string, unknown>;
  if (msg.role !== 'user' && msg.role !== 'assistant') {
    state.activeMessageId = null;
    state.activeRole = null;
    return;
  }
  state.msgSeq += 1;
  state.activeRole = msg.role;
  state.activeMessageId = formatStreamMessageId(sessionId, state.msgSeq);
  if (msg.role === 'user') state.lastAssistantMessageId = null;
  if (msg.role === 'assistant') {
    state.lastAssistantMessageId = state.activeMessageId;
  }
  state.activeMessageMetadata =
    msg.role === 'user' ? callbacks.takePendingMessageMetadata() : undefined;
  const attachments =
    msg.role === 'user'
      ? mapMessageAttachments(state.activeMessageMetadata, msg.content)
      : [];
  const assistantMeta =
    msg.role === 'assistant' ? extractAssistantMeta(msg) : undefined;
  if (assistantMeta) {
    state.activity.setModel({
      modelProvider: assistantMeta.modelProvider,
      modelId: assistantMeta.modelId,
      thinkingLevel: assistantMeta.thinkingLevel,
    });
    state.activity.emit(sessionId, wsHub, 'requesting');
  }
  const payload: TimelineMessage = {
    id: state.activeMessageId,
    role: msg.role,
    ...(msg.role === 'assistant' ? callbacks.getTurnAssistant?.() : {}),
    text: extractText(msg.content),
    timestamp: toIsoTimestamp(msg.timestamp),
    ...assistantMeta,
    ...(state.activeMessageMetadata
      ? { displayText: state.activeMessageMetadata.displayText }
      : {}),
    ...(attachments.length > 0 ? { attachments } : {}),
  };
  wsHub.broadcast({ type: 'message.start', sessionId, message: payload });
}

function handleMessageUpdate(
  sessionId: string,
  event: Extract<AgentSessionEvent, { type: 'message_update' }>,
  wsHub: WsHub,
  state: BridgeState,
): void {
  if (!state.activeMessageId || state.activeRole !== 'assistant') return;
  const sub = event.assistantMessageEvent;
  if (sub.type === 'thinking_start' || sub.type === 'thinking_delta') {
    state.activity.emit(sessionId, wsHub, 'thinking');
  } else if (sub.type === 'text_start' || sub.type === 'text_delta') {
    state.activity.emit(sessionId, wsHub, 'responding');
  } else if (sub.type === 'toolcall_start') {
    const toolName = extractToolCallStartName(
      sub as unknown as Record<string, unknown>,
    );
    state.activity.emit(sessionId, wsHub, 'preparing_tool', toolName);
  }
  if (sub.type !== 'text_delta' && sub.type !== 'thinking_delta') return;
  wsHub.broadcast({
    type: 'message.delta',
    sessionId,
    messageId: state.activeMessageId,
    kind: sub.type === 'text_delta' ? 'text' : 'thinking',
    delta: sub.delta,
  });
}

function handleMessageEnd(
  sessionId: string,
  event: Extract<AgentSessionEvent, { type: 'message_end' }>,
  wsHub: WsHub,
  state: BridgeState,
  callbacks: SessionEventBridgeCallbacks,
): void {
  const msg = event.message as unknown as Record<string, unknown>;
  if (msg.role !== 'user' && msg.role !== 'assistant') return;
  const messageId =
    state.activeMessageId ?? `msg-${sessionId}-${++state.msgSeq}`;
  const rawStopReason =
    typeof msg.stopReason === 'string' ? msg.stopReason : undefined;
  const errorMessage =
    typeof msg.errorMessage === 'string' ? msg.errorMessage : undefined;
  const stopReason =
    msg.role === 'assistant' &&
    callbacks.getStatus() === 'stopping' &&
    !isNormalAssistantStopReason(rawStopReason)
      ? 'aborted'
      : rawStopReason;
  if (msg.role === 'assistant') {
    state.lastAssistantStopReason = stopReason;
    state.lastAssistantRawStopReason = rawStopReason;
    state.lastAssistantRawMessage = event.message;
    state.lastAssistantError = errorMessage;
  }
  callbacks.onMessagePersisted(event.message, messageId);
  if (msg.role === 'user' && state.activeMessageMetadata) {
    callbacks.onUserMessagePersisted(state.activeMessageMetadata);
  }
  const thinking = extractThinking(msg.content);
  const attachments =
    msg.role === 'user'
      ? mapMessageAttachments(state.activeMessageMetadata, msg.content)
      : [];
  broadcastMessageComplete(
    sessionId,
    msg,
    messageId,
    thinking,
    attachments,
    {
      stopReason,
      errorMessage,
      metadata: state.activeMessageMetadata,
      assistant:
        msg.role === 'assistant' ? callbacks.getTurnAssistant?.() : undefined,
    },
    wsHub,
  );
  state.activeMessageId = null;
  state.activeRole = null;
  state.activeMessageMetadata = undefined;
}

function broadcastMessageComplete(
  sessionId: string,
  msg: Record<string, unknown>,
  messageId: string,
  thinking: string,
  attachments: ReturnType<typeof mapMessageAttachments>,
  options: {
    stopReason?: string;
    errorMessage?: string;
    metadata?: MessageAttachmentMetadata;
    assistant?: { assistantId: string; assistantName: string };
  },
  wsHub: WsHub,
): void {
  const toolCalls =
    msg.role === 'assistant' ? extractToolCalls(msg.content) : [];
  const assistantMeta =
    msg.role === 'assistant' ? extractAssistantMeta(msg) : undefined;
  wsHub.broadcast({
    type: 'message.complete',
    sessionId,
    message: {
      id: messageId,
      role: msg.role as 'user' | 'assistant',
      ...options.assistant,
      text: extractText(msg.content),
      ...(thinking ? { thinking } : {}),
      timestamp: toIsoTimestamp(msg.timestamp),
      ...assistantMeta,
      ...(options.metadata
        ? { displayText: options.metadata.displayText }
        : {}),
      ...(attachments.length > 0 ? { attachments } : {}),
      ...(toolCalls.length > 0 ? { toolCalls } : {}),
      stopReason: options.stopReason,
      errorMessage: options.errorMessage,
    },
  });
}

function handleToolAndRetryEvent(
  sessionId: string,
  event: AgentSessionEvent,
  wsHub: WsHub,
  state: BridgeState,
  callbacks: SessionEventBridgeCallbacks,
): void {
  if (event.type === 'tool_execution_start') {
    state.activity.clearKey();
    const waitingApproval =
      callbacks.hasPendingApproval?.(event.toolCallId) ?? false;
    wsHub.broadcast({
      type: 'tool.start',
      sessionId,
      messageId: state.activeMessageId ?? state.lastAssistantMessageId ?? '',
      toolCall: {
        id: event.toolCallId,
        name: event.toolName,
        input: (event.args ?? {}) as Record<string, unknown>,
        status: waitingApproval ? 'pending_approval' : 'running',
      },
    });
  } else if (event.type === 'tool_execution_update') {
    const partial = event.partialResult as { content?: unknown } | undefined;
    wsHub.broadcast({
      type: 'tool.update',
      sessionId,
      toolCallId: event.toolCallId,
      output: extractText(partial?.content),
    });
  } else if (event.type === 'tool_execution_end') {
    const res = event.result as
      { content?: unknown; details?: unknown } | undefined;
    const text = extractText(res?.content);
    const durationMs = extractDurationMs(event.durationMs);
    wsHub.broadcast({
      type: 'tool.end',
      sessionId,
      toolCallId: event.toolCallId,
      output: text,
      isError: event.isError,
      truncated: isToolResultTruncated(res?.details),
      ...(durationMs !== undefined ? { durationMs } : {}),
    });
  } else if (event.type === 'auto_retry_start') {
    wsHub.broadcast({
      type: 'session.retry',
      sessionId,
      phase: 'start',
      attempt: event.attempt,
      maxAttempts: event.maxAttempts,
      errorMessage: event.errorMessage,
    });
  } else if (event.type === 'auto_retry_end') {
    wsHub.broadcast({
      type: 'session.retry',
      sessionId,
      phase: 'end',
      attempt: event.attempt,
      success: event.success,
      errorMessage: event.finalError,
    });
  }
}

export function attachSessionEventBridge(
  sessionId: string,
  session: AgentSession,
  wsHub: WsHub,
  callbacks: SessionEventBridgeCallbacks,
  initialMessageSeq = 0,
): () => void {
  const state: BridgeState = {
    msgSeq: initialMessageSeq,
    activeMessageId: null,
    lastAssistantMessageId: null,
    activeRole: null,
    activity: new SessionActivityTracker(),
  };

  return session.subscribe((event: AgentSessionEvent) => {
    if (event.type === 'queue_update') {
      callbacks.onQueueUpdate();
      return;
    }
    if (event.type === 'agent_start') {
      state.lastAssistantMessageId = null;
      state.lastAssistantStopReason = undefined;
      state.lastAssistantRawStopReason = undefined;
      state.lastAssistantRawMessage = undefined;
      state.lastAssistantError = undefined;
      state.activity.reset();
      state.activity.setModel(
        session.model
          ? {
              modelProvider: session.model.provider,
              modelId: session.model.id,
              thinkingLevel: session.thinkingLevel,
            }
          : undefined,
      );
      if (callbacks.getStatus() !== 'stopping') {
        callbacks.setStatus('running');
      }
      state.activity.emit(sessionId, wsHub, 'requesting');
      return;
    }
    if (event.type === 'turn_start') {
      state.activity.emit(sessionId, wsHub, 'requesting');
      return;
    }
    if (event.type === 'agent_settled') {
      state.lastAssistantMessageId = null;
      state.activity.reset();
      let finalStatus: SessionRunStatus = 'completed';
      let finalError: string | undefined;
      if (event.aborted) {
        finalStatus = 'stopped';
        if (
          state.lastAssistantRawMessage &&
          state.lastAssistantRawStopReason !== 'aborted' &&
          !isNormalAssistantStopReason(state.lastAssistantRawStopReason)
        ) {
          callbacks.onAssistantAborted?.(state.lastAssistantRawMessage);
        }
      } else if (state.lastAssistantStopReason === 'error') {
        finalStatus = 'failed';
        finalError = state.lastAssistantError || '执行失败';
      }
      callbacks.onSettled(finalStatus, finalError);
      wsHub.broadcast({ type: 'context.updated', sessionId });
      wsHub.broadcast({ type: 'session.updated', sessionId });
      return;
    }
    if (handleCompactionEvent(sessionId, event, wsHub)) return;
    if (
      !handleMessageLifecycleEvent(sessionId, event, wsHub, state, callbacks)
    ) {
      handleToolAndRetryEvent(sessionId, event, wsHub, state, callbacks);
    }
  });
}
