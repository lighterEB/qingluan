export const MAX_SUBAGENT_CONCURRENCY = 4;

const CANCELLED_MESSAGE = '子代理任务已取消';

export interface SubagentSlotLease {
  pause(): void;
  resume(): Promise<void>;
  release(): void;
}

interface SlotWaiter {
  readonly roleId: string;
  readonly roleCap: number;
  readonly signal: AbortSignal;
  readonly resolve: () => void;
  readonly reject: (error: Error) => void;
  onAbort: () => void;
}

function cancelledError(): Error {
  return new Error(CANCELLED_MESSAGE);
}

function roleKey(sessionId: string, roleId: string): string {
  return `${sessionId}\0${roleId}`;
}

function clampRoleCap(maxConcurrency: number): number {
  const n = Number.isFinite(maxConcurrency) ? Math.floor(maxConcurrency) : 1;
  return Math.max(1, Math.min(MAX_SUBAGENT_CONCURRENCY, n));
}

class SlotLease implements SubagentSlotLease {
  private held = true;
  private paused = 0;
  private released = false;

  constructor(
    private readonly slots: SubagentSlots,
    private readonly sessionId: string,
    private readonly roleId: string,
    private readonly roleCap: number,
    private readonly signal: AbortSignal,
  ) {}

  pause(): void {
    if (this.released) return;
    this.paused += 1;
    if (this.paused === 1 && this.held) {
      this.held = false;
      this.slots.releaseOne(this.sessionId, this.roleId);
    }
  }

  async resume(): Promise<void> {
    if (this.released) return;
    this.paused = Math.max(0, this.paused - 1);
    if (this.paused > 0 || this.held) return;
    if (this.signal.aborted) return;
    try {
      await this.slots.acquireRaw(
        this.sessionId,
        this.roleId,
        this.roleCap,
        this.signal,
      );
    } catch {
      return;
    }
    if (this.released || this.signal.aborted) {
      this.slots.releaseOne(this.sessionId, this.roleId);
      return;
    }
    this.held = true;
  }

  release(): void {
    if (this.released) return;
    this.released = true;
    if (this.held) {
      this.held = false;
      this.slots.releaseOne(this.sessionId, this.roleId);
    }
  }
}

export class SubagentSlots {
  private readonly runningBySession = new Map<string, number>();
  private readonly runningByRole = new Map<string, number>();
  private readonly waitersBySession = new Map<string, SlotWaiter[]>();

  async acquire(
    sessionId: string,
    roleId: string,
    roleMaxConcurrency: number,
    signal: AbortSignal,
  ): Promise<SubagentSlotLease> {
    const cap = clampRoleCap(roleMaxConcurrency);
    await this.acquireRaw(sessionId, roleId, cap, signal);
    return new SlotLease(this, sessionId, roleId, cap, signal);
  }

  async acquireRaw(
    sessionId: string,
    roleId: string,
    roleCap: number,
    signal: AbortSignal,
  ): Promise<void> {
    if (signal.aborted) throw cancelledError();
    if (this.tryReserve(sessionId, roleId, roleCap)) return;
    await new Promise<void>((resolve, reject) => {
      const waiters = this.waitersBySession.get(sessionId) ?? [];
      const waiter: SlotWaiter = {
        roleId,
        roleCap,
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

  releaseOne(sessionId: string, roleId: string): void {
    const sCount = this.runningBySession.get(sessionId) ?? 0;
    if (sCount <= 1) this.runningBySession.delete(sessionId);
    else this.runningBySession.set(sessionId, sCount - 1);

    const rKey = roleKey(sessionId, roleId);
    const rCount = this.runningByRole.get(rKey) ?? 0;
    if (rCount <= 1) this.runningByRole.delete(rKey);
    else this.runningByRole.set(rKey, rCount - 1);

    this.wakeEligibleWaiters(sessionId);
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
    const prefix = `${sessionId}\0`;
    for (const key of this.runningByRole.keys()) {
      if (key.startsWith(prefix)) this.runningByRole.delete(key);
    }
  }

  cleanupAll(): void {
    for (const sessionId of new Set([
      ...this.waitersBySession.keys(),
      ...this.runningBySession.keys(),
    ])) {
      this.cleanup(sessionId);
    }
    this.runningByRole.clear();
  }

  private tryReserve(
    sessionId: string,
    roleId: string,
    roleCap: number,
  ): boolean {
    const sessionCount = this.runningBySession.get(sessionId) ?? 0;
    if (sessionCount >= MAX_SUBAGENT_CONCURRENCY) return false;
    const rKey = roleKey(sessionId, roleId);
    const roleCount = this.runningByRole.get(rKey) ?? 0;
    if (roleCount >= roleCap) return false;
    this.runningBySession.set(sessionId, sessionCount + 1);
    this.runningByRole.set(rKey, roleCount + 1);
    return true;
  }

  private wakeEligibleWaiters(sessionId: string): void {
    const waiters = this.waitersBySession.get(sessionId);
    if (!waiters || waiters.length === 0) return;
    let index = 0;
    while (index < waiters.length) {
      const waiter = waiters[index];
      if (!waiter) break;
      if (waiter.signal.aborted) {
        waiters.splice(index, 1);
        waiter.signal.removeEventListener('abort', waiter.onAbort);
        waiter.reject(cancelledError());
        continue;
      }
      if (this.tryReserve(sessionId, waiter.roleId, waiter.roleCap)) {
        waiters.splice(index, 1);
        waiter.signal.removeEventListener('abort', waiter.onAbort);
        waiter.resolve();
        continue;
      }
      index += 1;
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
    if (waiters && waiters.length === 0) {
      this.waitersBySession.delete(sessionId);
    }
  }
}
