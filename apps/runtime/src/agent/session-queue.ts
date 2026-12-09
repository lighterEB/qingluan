import type { SessionRecord } from '../database/session-store.js';
import { ServiceError } from '../settings/provider-service.js';
import type { SessionQueueSnapshot } from '../transport/events.js';
import type { WsHub } from '../transport/ws-hub.js';
import type { ManagedSession } from './session-types.js';

export type QueueMode = 'steer' | 'followUp';

interface SessionQueueDeps {
  readonly managed: ReadonlyMap<string, ManagedSession>;
  readonly wsHub: WsHub;
  readonly getRecordOrThrow: (id: string) => SessionRecord;
}

function canQueue(managed: ManagedSession): boolean {
  return (
    (managed.status === 'running' || managed.status === 'waiting_approval') &&
    managed.runtime.session.isStreaming
  );
}

/** Pi owns execution and ordering. Only undelivered, cleared text is retained
 * here for explicit recovery; it is never submitted automatically. */
export class SessionQueueService {
  private readonly returned = new Map<string, string[]>();

  constructor(private readonly deps: SessionQueueDeps) {}

  snapshot(sessionId: string): SessionQueueSnapshot {
    const session = this.deps.managed.get(sessionId)?.runtime.session;
    return {
      steering: [...(session?.getSteeringMessages() ?? [])],
      followUp: [...(session?.getFollowUpMessages() ?? [])],
      returned: [...(this.returned.get(sessionId) ?? [])],
    };
  }

  publish(sessionId: string): void {
    this.deps.wsHub.broadcast({
      type: 'session.queue',
      sessionId,
      queue: this.snapshot(sessionId),
    });
  }

  async enqueue(sessionId: string, mode: QueueMode, text: string) {
    const record = this.deps.getRecordOrThrow(sessionId);
    if (record.archived) {
      throw new ServiceError(
        409,
        'session_archived',
        '已归档会话仅支持只读查看',
      );
    }
    const message = text.trim();
    if (!message || message.startsWith('/')) {
      throw new ServiceError(
        400,
        'invalid_queue_message',
        '队列仅支持非空普通文本',
      );
    }
    const managed = this.deps.managed.get(sessionId);
    if (!managed || managed.queueing || !canQueue(managed)) {
      throw new ServiceError(
        409,
        'queue_unavailable',
        '当前没有可引导或排队的执行任务，请保留草稿',
      );
    }
    const session = managed.runtime.session;
    managed.queueing = true;
    try {
      const disposition =
        mode === 'steer'
          ? await session.steer(message)
          : await session.followUp(message);
      // Input handlers may await while the run settles or is stopped.
      // A late queued message must not silently enter the next ordinary run.
      if (!canQueue(managed)) {
        this.recover(managed);
      }
      return disposition;
    } finally {
      managed.queueing = false;
    }
  }

  recover(managed: ManagedSession): void {
    const session = managed.runtime.session;
    if (!session.pendingMessageCount) return;
    // Capture and clear synchronously so the SDK's queue_update publishes
    // the recovery text together with the empty native queues.
    this.returned.set(managed.sessionId, [
      ...(this.returned.get(managed.sessionId) ?? []),
      ...session.getSteeringMessages(),
      ...session.getFollowUpMessages(),
    ]);
    session.clearQueue();
  }

  retrieve(sessionId: string): string[] {
    const record = this.deps.getRecordOrThrow(sessionId);
    if (record.archived) {
      throw new ServiceError(
        409,
        'session_archived',
        '已归档会话仅支持只读查看',
      );
    }
    const managed = this.deps.managed.get(sessionId);
    if (managed?.queueing || managed?.status === 'stopping') {
      throw new ServiceError(409, 'queue_busy', '正在处理队列，请稍后重试');
    }
    const returned = this.returned.get(sessionId) ?? [];
    this.returned.delete(sessionId);
    const session = managed?.runtime.session;
    const pending = session?.pendingMessageCount
      ? session.clearQueue()
      : undefined;
    if (!pending) this.publish(sessionId);
    return [
      ...returned,
      ...(pending?.steering ?? []),
      ...(pending?.followUp ?? []),
    ];
  }

  forget(sessionId: string): void {
    this.returned.delete(sessionId);
  }
}
