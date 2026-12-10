import type { AgentSessionEvent } from '@earendil-works/pi-coding-agent';

import type { SessionActivityPhase } from '../transport/events.js';
import type { WsHub } from '../transport/ws-hub.js';

export interface ActiveModelMeta {
  readonly modelProvider?: string;
  readonly modelId?: string;
  readonly thinkingLevel?: string;
}

export class SessionActivityTracker {
  private lastKey?: string;
  private model?: ActiveModelMeta;

  setModel(model: ActiveModelMeta | undefined): void {
    this.model = model;
  }

  clearKey(): void {
    this.lastKey = undefined;
  }

  reset(): void {
    this.lastKey = undefined;
    this.model = undefined;
  }

  emit(
    sessionId: string,
    wsHub: WsHub,
    phase: SessionActivityPhase,
    toolName?: string,
  ): void {
    const meta = this.model;
    const key = `${phase}:${toolName ?? ''}:${meta?.modelProvider ?? ''}:${meta?.modelId ?? ''}:${meta?.thinkingLevel ?? ''}`;
    if (this.lastKey === key) return;
    this.lastKey = key;
    wsHub.broadcast({
      type: 'session.activity',
      sessionId,
      phase,
      ...(toolName ? { toolName } : {}),
      ...(meta?.modelProvider ? { modelProvider: meta.modelProvider } : {}),
      ...(meta?.modelId ? { modelId: meta.modelId } : {}),
      ...(meta?.thinkingLevel ? { thinkingLevel: meta.thinkingLevel } : {}),
    });
  }
}

export function handleCompactionEvent(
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
