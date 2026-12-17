export const MAX_SUBAGENT_CONCURRENCY = 4;

const CANCELLED_MESSAGE = '子代理任务已取消';

export interface SubagentSlotLease {
  pause(): void;
  resume(): Promise<void>;
  release(): void;
}

interface SlotWaiter {
  readonly signal: AbortSignal;
  readonly resolve: () => void;
  readonly reject: (error: Error) => void;
  onAbort: () => void;
}

function cancelledError(): Error {
  return new Error(CANCELLED_MESSAGE);
}

class SlotLease implements SubagentSlotLease {
  private held = true;
  private paused = 0;
  private released = false;

  constructor(
    private readonly slots: SubagentSlots,
    private readonly sessionId: string,
    private readonly signal: AbortSignal,
  ) {}

  pause(): void {
    if (this.released) return;
    this.paused += 1;
    if (this.paused === 1 && this.held) {
      this.held = false;
      this.slots.releaseOne(this.sessionId);
    }
  }

  async resume(): Promise<void> {
    if (this.released) return;
    this.paused = Math.max(0, this.paused - 1);
    if (this.paused > 0 || this.held) return;
    if (this.signal.aborted) return;
    try {
      await this.slots.acquireRaw(this.sessionId, this.signal);
    } catch {
      return;
    }
    if (this.released || this.signal.aborted) {
      this.slots.releaseOne(this.sessionId);
      return;
    }
    this.held = true;
  }

  release(): void {
    if (this.released) return;
    this.released = true;
    if (this.held) {
      this.held = false;
      this.slots.releaseOne(this.sessionId);
    }
  }
}

export class SubagentSlots {
  private readonly runningBySession = new Map<string, number>();
  private readonly waitersBySession = new Map<string, SlotWaiter[]>();

  async acquire(
    sessionId: string,
    signal: AbortSignal,
  ): Promise<SubagentSlotLease> {
    await this.acquireRaw(sessionId, signal);
    return new SlotLease(this, sessionId, signal);
  }

  async acquireRaw(sessionId: string, signal: AbortSignal): Promise<void> {
    if (signal.aborted) throw cancelledError();
    const current = this.runningBySession.get(sessionId) ?? 0;
    if (current < MAX_SUBAGENT_CONCURRENCY) {
      this.runningBySession.set(sessionId, current + 1);
      return;
    }
    await new Promise<void>((resolve, reject) => {
      const waiters = this.waitersBySession.get(sessionId) ?? [];
      const waiter: SlotWaiter = {
        signal,
        resolve,
        reject,
        onAbort: () => undefined,
      };
      waiter.onAbort = () => {
        this.removeWaiter(sessionId, waiter);
        reject(cancelledError());
      };
      signal.addEventListener('abort', waiter.onAbort, { once: true });
      waiters.push(waiter);
      this.waitersBySession.set(sessionId, waiters);
    });
  }

  releaseOne(sessionId: string): void {
    const waiters = this.waitersBySession.get(sessionId);
    while (waiters && waiters.length > 0) {
      const waiter = waiters.shift();
      if (!waiter) break;
      waiter.signal.removeEventListener('abort', waiter.onAbort);
      if (waiter.signal.aborted) {
        waiter.reject(cancelledError());
        continue;
      }
      waiter.resolve();
      this.prune(sessionId);
      return;
    }
    const current = this.runningBySession.get(sessionId) ?? 0;
    if (current <= 1) this.runningBySession.delete(sessionId);
    else this.runningBySession.set(sessionId, current - 1);
    this.prune(sessionId);
  }

  cleanup(sessionId: string): void {
    const waiters = this.waitersBySession.get(sessionId);
    if (waiters) {
      for (const waiter of waiters) {
        waiter.signal.removeEventListener('abort', waiter.onAbort);
        waiter.reject(cancelledError());
      }
    }
    this.waitersBySession.delete(sessionId);
    this.runningBySession.delete(sessionId);
  }

  cleanupAll(): void {
    for (const sessionId of new Set([
      ...this.waitersBySession.keys(),
      ...this.runningBySession.keys(),
    ])) {
      this.cleanup(sessionId);
    }
  }

  private removeWaiter(sessionId: string, waiter: SlotWaiter): void {
    waiter.signal.removeEventListener('abort', waiter.onAbort);
    const waiters = this.waitersBySession.get(sessionId);
    if (!waiters) return;
    const index = waiters.indexOf(waiter);
    if (index >= 0) waiters.splice(index, 1);
    this.prune(sessionId);
  }

  private prune(sessionId: string): void {
    const waiters = this.waitersBySession.get(sessionId);
    if (waiters && waiters.length === 0)
      this.waitersBySession.delete(sessionId);
  }
}
