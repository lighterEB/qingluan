import type { ApprovalPolicy } from '../database/settings-store.js';

export type SessionRunStatus =
  | 'idle'
  | 'running'
  | 'waiting_approval'
  | 'stopping'
  | 'stopped'
  | 'completed'
  | 'failed';

export interface SessionStatusSummary {
  readonly sessionId: string;
  readonly status: SessionRunStatus;
  readonly errorMessage?: string;
}

export interface TimelineMessageUsage {
  readonly input: number;
  readonly output: number;
  readonly cacheRead: number;
  readonly cacheWrite: number;
  readonly reasoning?: number;
  readonly totalTokens: number;
}

export type SessionActivityPhase =
  'requesting' | 'thinking' | 'responding' | 'preparing_tool';

export interface TimelineToolCall {
  readonly id: string;
  readonly name: string;
  readonly input: Record<string, unknown>;
  readonly output?: string;
  readonly isError?: boolean;
  readonly truncated?: boolean;
  readonly durationMs?: number;
  readonly autoApproved?: boolean;
  readonly autoApprovalReason?: string;
  readonly status:
    | 'pending_approval'
    | 'running'
    | 'completed'
    | 'denied'
    | 'cancelled'
    | 'failed';
}

export interface TimelineMessage {
  readonly id: string;
  readonly role: 'user' | 'assistant' | 'compaction';
  readonly text: string;
  readonly displayText?: string;
  readonly attachments?: TimelineAttachment[];
  readonly thinking?: string;
  readonly timestamp: string;
  readonly modelProvider?: string;
  readonly modelId?: string;
  readonly thinkingLevel?: string;
  readonly durationMs?: number;
  readonly usage?: TimelineMessageUsage;
  readonly assistantId?: string;
  readonly assistantName?: string;
  readonly stopReason?: string;
  readonly errorMessage?: string;
  readonly toolCalls?: TimelineToolCall[];
}

export interface TimelineAttachment {
  readonly name: string;
  readonly kind: 'image' | 'text';
  readonly mimeType: string;
  readonly data?: string;
  readonly size: number;
}

export interface PendingApprovalPayload {
  readonly approvalId: string;
  readonly sessionId: string;
  readonly toolCallId: string;
  readonly toolName: string;
  readonly input: Record<string, unknown>;
  readonly summary: string;
  readonly isHighRisk: boolean;
  readonly isRedline?: boolean;
  readonly suggestedWhitelistPattern?: string;
  readonly suggestedWhitelistKind?: 'command_prefix' | 'tool_name';
  readonly cwd?: string;
  readonly approvalPolicy?: ApprovalPolicy;
  readonly createdAt: string;
}

export type SubagentRunStatus =
  'queued' | 'running' | 'completed' | 'failed' | 'cancelled';

export interface SubagentRunPayload {
  readonly id: string;
  readonly parentSessionId: string;
  readonly roleId: string;
  readonly roleName: string;
  readonly roleIcon: string;
  readonly task: string;
  readonly status: SubagentRunStatus;
  readonly depth: number;
  readonly pipelineId?: string;
  readonly stepLabel?: string;
  readonly previewText?: string;
  readonly output?: string;
  readonly activeTool?: string;
  readonly durationMs?: number;
  readonly usage?: TimelineMessageUsage;
  readonly costUsd?: number;
  readonly errorMessage?: string;
  readonly startedAt: string;
  readonly finishedAt?: string;
}

export interface SessionQueueSnapshot {
  readonly steering: string[];
  readonly followUp: string[];
  readonly returned: string[];
}

export type RuntimeWsEvent =
  | {
      readonly type: 'runtime.ready';
      readonly version: string;
      readonly piVersion: string;
      readonly activeSessions: SessionStatusSummary[];
    }
  | {
      readonly type: 'session.status';
      readonly sessionId: string;
      readonly status: SessionRunStatus;
      readonly errorMessage?: string;
    }
  | {
      readonly type: 'session.updated';
      readonly sessionId: string;
    }
  | {
      readonly type: 'session.queue';
      readonly sessionId: string;
      readonly queue: SessionQueueSnapshot;
    }
  | {
      readonly type: 'session.activity';
      readonly sessionId: string;
      readonly phase: SessionActivityPhase;
      readonly toolName?: string;
      readonly modelProvider?: string;
      readonly modelId?: string;
      readonly thinkingLevel?: string;
    }
  | {
      readonly type: 'session.retry';
      readonly sessionId: string;
      readonly phase: 'start' | 'end';
      readonly attempt: number;
      readonly maxAttempts?: number;
      readonly success?: boolean;
      readonly errorMessage?: string;
    }
  | {
      readonly type: 'session.compaction';
      readonly sessionId: string;
      readonly phase: 'start' | 'end';
      readonly reason: 'manual' | 'threshold' | 'overflow';
      readonly summary?: string;
      readonly tokensBefore?: number;
      readonly aborted?: boolean;
      readonly willRetry?: boolean;
      readonly errorMessage?: string;
    }
  | {
      readonly type: 'message.start';
      readonly sessionId: string;
      readonly message: TimelineMessage;
    }
  | {
      readonly type: 'message.delta';
      readonly sessionId: string;
      readonly messageId: string;
      readonly kind: 'text' | 'thinking';
      readonly delta: string;
    }
  | {
      readonly type: 'message.complete';
      readonly sessionId: string;
      readonly message: TimelineMessage;
    }
  | {
      readonly type: 'tool.start';
      readonly sessionId: string;
      readonly messageId: string;
      readonly toolCall: TimelineToolCall;
    }
  | {
      readonly type: 'tool.update';
      readonly sessionId: string;
      readonly toolCallId: string;
      readonly output: string;
    }
  | {
      readonly type: 'tool.end';
      readonly sessionId: string;
      readonly toolCallId: string;
      readonly output: string;
      readonly isError: boolean;
      readonly truncated: boolean;
      readonly durationMs?: number;
    }
  | {
      readonly type: 'tool.auto_approved';
      readonly sessionId: string;
      readonly toolCallId: string;
      readonly toolName: string;
      readonly reason: string;
      readonly rulePattern?: string;
    }
  | {
      readonly type: 'approval.requested';
      readonly approval: PendingApprovalPayload;
    }
  | {
      readonly type: 'approval.resolved';
      readonly sessionId: string;
      readonly approvalId: string;
      readonly toolCallId?: string;
      readonly decision: 'allow' | 'deny' | 'cancelled';
    }
  | {
      readonly type: 'context.updated';
      readonly sessionId: string;
    }
  | {
      readonly type: 'resources.reloaded';
    }
  | {
      readonly type: 'subagent.spawned';
      readonly sessionId: string;
      readonly run: SubagentRunPayload;
    }
  | {
      readonly type: 'subagent.progress';
      readonly sessionId: string;
      readonly runId: string;
      readonly status: SubagentRunStatus;
      readonly previewText?: string;
      readonly activeTool?: string;
    }
  | {
      readonly type: 'subagent.completed';
      readonly sessionId: string;
      readonly run: SubagentRunPayload;
    };
