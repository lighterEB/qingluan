import type {
  AgentSession,
  AgentSessionEvent,
} from '@earendil-works/pi-coding-agent';

import type { SessionRunStatus, TimelineMessage } from '../transport/events.js';
import type { WsHub } from '../transport/ws-hub.js';

function extractText(content: unknown): string {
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

function extractThinking(content: unknown): string {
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

export interface SessionEventBridgeCallbacks {
  readonly getStatus: () => SessionRunStatus;
  readonly setStatus: (status: SessionRunStatus, errorMessage?: string) => void;
  readonly onSettled: (status: SessionRunStatus, errorMessage?: string) => void;
}

interface BridgeState {
  msgSeq: number;
  activeMessageId: string | null;
  activeRole: 'user' | 'assistant' | null;
  lastAssistantStopReason?: string;
  lastAssistantError?: string;
}

function handleMessageLifecycleEvent(
  sessionId: string,
  event: AgentSessionEvent,
  wsHub: WsHub,
  state: BridgeState,
): boolean {
  if (event.type === 'message_start') {
    const msg = event.message as unknown as Record<string, unknown>;
    if (msg.role !== 'user' && msg.role !== 'assistant') {
      state.activeMessageId = null;
      state.activeRole = null;
      return true;
    }
    state.msgSeq += 1;
    state.activeRole = msg.role;
    state.activeMessageId = `stream-${sessionId}-${state.msgSeq}`;
    const payload: TimelineMessage = {
      id: state.activeMessageId,
      role: msg.role,
      text: extractText(msg.content),
      timestamp: new Date().toISOString(),
      modelProvider:
        typeof msg.provider === 'string' ? msg.provider : undefined,
      modelId: typeof msg.model === 'string' ? msg.model : undefined,
    };
    wsHub.broadcast({ type: 'message.start', sessionId, message: payload });
    return true;
  }

  if (event.type === 'message_update') {
    if (!state.activeMessageId || state.activeRole !== 'assistant') return true;
    const sub = event.assistantMessageEvent;
    if (sub.type === 'text_delta' || sub.type === 'thinking_delta') {
      wsHub.broadcast({
        type: 'message.delta',
        sessionId,
        messageId: state.activeMessageId,
        kind: sub.type === 'text_delta' ? 'text' : 'thinking',
        delta: sub.delta,
      });
    }
    return true;
  }

  if (event.type === 'message_end') {
    const msg = event.message as unknown as Record<string, unknown>;
    if (msg.role !== 'user' && msg.role !== 'assistant') return true;
    const messageId =
      state.activeMessageId ?? `msg-${sessionId}-${++state.msgSeq}`;
    const stopReason =
      typeof msg.stopReason === 'string' ? msg.stopReason : undefined;
    const errorMessage =
      typeof msg.errorMessage === 'string' ? msg.errorMessage : undefined;
    if (msg.role === 'assistant') {
      state.lastAssistantStopReason = stopReason;
      state.lastAssistantError = errorMessage;
    }
    const thinking = extractThinking(msg.content);
    wsHub.broadcast({
      type: 'message.complete',
      sessionId,
      message: {
        id: messageId,
        role: msg.role,
        text: extractText(msg.content),
        ...(thinking ? { thinking } : {}),
        timestamp: new Date().toISOString(),
        modelProvider:
          typeof msg.provider === 'string' ? msg.provider : undefined,
        modelId: typeof msg.model === 'string' ? msg.model : undefined,
        stopReason,
        errorMessage,
      },
    });
    state.activeMessageId = null;
    state.activeRole = null;
    return true;
  }
  return false;
}

function handleToolAndRetryEvent(
  sessionId: string,
  event: AgentSessionEvent,
  wsHub: WsHub,
  state: BridgeState,
): void {
  if (event.type === 'tool_execution_start') {
    wsHub.broadcast({
      type: 'tool.start',
      sessionId,
      messageId: state.activeMessageId ?? '',
      toolCall: {
        id: event.toolCallId,
        name: event.toolName,
        input: (event.args ?? {}) as Record<string, unknown>,
        status: 'running',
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
    const res = event.result as { content?: unknown } | undefined;
    const text = extractText(res?.content);
    wsHub.broadcast({
      type: 'tool.end',
      sessionId,
      toolCallId: event.toolCallId,
      output: text,
      isError: event.isError,
      truncated: text.length > 8192,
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

function handleCompactionEvent(
  sessionId: string,
  event: AgentSessionEvent,
  wsHub: WsHub,
): boolean {
  if (event.type === 'compaction_start') {
    wsHub.broadcast({
      type: 'session.compaction',
      sessionId,
      phase: 'start',
      reason: event.reason,
    });
    return true;
  }
  if (event.type === 'compaction_end') {
    wsHub.broadcast({
      type: 'session.compaction',
      sessionId,
      phase: 'end',
      reason: event.reason,
      ...(event.result
        ? {
            summary: event.result.summary,
            tokensBefore: event.result.tokensBefore,
          }
        : {}),
      aborted: event.aborted,
      willRetry: event.willRetry,
      ...(event.errorMessage ? { errorMessage: event.errorMessage } : {}),
    });
    if (event.result && !event.aborted && !event.errorMessage) {
      wsHub.broadcast({ type: 'context.updated', sessionId });
      wsHub.broadcast({ type: 'session.updated', sessionId });
    }
    return true;
  }
  return false;
}

export function attachSessionEventBridge(
  sessionId: string,
  session: AgentSession,
  wsHub: WsHub,
  callbacks: SessionEventBridgeCallbacks,
): () => void {
  const state: BridgeState = {
    msgSeq: 0,
    activeMessageId: null,
    activeRole: null,
  };

  return session.subscribe((event: AgentSessionEvent) => {
    if (event.type === 'agent_start') {
      state.lastAssistantStopReason = undefined;
      state.lastAssistantError = undefined;
      if (callbacks.getStatus() !== 'stopping') {
        callbacks.setStatus('running');
      }
      return;
    }
    if (event.type === 'agent_settled') {
      let finalStatus: SessionRunStatus = 'completed';
      let finalError: string | undefined;
      if (event.aborted) {
        finalStatus = 'stopped';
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
    if (!handleMessageLifecycleEvent(sessionId, event, wsHub, state)) {
      handleToolAndRetryEvent(sessionId, event, wsHub, state);
    }
  });
}
