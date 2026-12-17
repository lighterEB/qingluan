import type { SubagentRunPayload } from '../transport/events.js';

export interface ActiveRunControl {
  run: SubagentRunPayload;
  abortController: AbortController;
  providerId: string | null;
}

export class SubagentRunRegistry {
  private readonly historyBySession = new Map<
    string,
    Map<string, SubagentRunPayload>
  >();
  private readonly activeBySession = new Map<
    string,
    Map<string, ActiveRunControl>
  >();

  list(sessionId: string): SubagentRunPayload[] {
    const map = this.historyBySession.get(sessionId);
    return map ? [...map.values()] : [];
  }

  add(sessionId: string, control: ActiveRunControl): void {
    const run = control.run;
    const history =
      this.historyBySession.get(sessionId) ??
      new Map<string, SubagentRunPayload>();
    history.set(run.id, run);
    this.historyBySession.set(sessionId, history);
    const active =
      this.activeBySession.get(sessionId) ??
      new Map<string, ActiveRunControl>();
    active.set(run.id, control);
    this.activeBySession.set(sessionId, active);
  }

  update(
    sessionId: string,
    control: ActiveRunControl,
    next: SubagentRunPayload,
  ): void {
    control.run = next;
    this.historyBySession.get(sessionId)?.set(next.id, next);
  }

  finish(sessionId: string, control: ActiveRunControl): void {
    const active = this.activeBySession.get(sessionId);
    if (!active) return;
    active.delete(control.run.id);
    if (active.size === 0) this.activeBySession.delete(sessionId);
  }

  hasActive(sessionId: string): boolean {
    return (this.activeBySession.get(sessionId)?.size ?? 0) > 0;
  }

  activeSessionIds(): string[] {
    return [...this.activeBySession.keys()];
  }

  isRoleBusy(roleId: string): boolean {
    for (const sessionRuns of this.activeBySession.values()) {
      for (const control of sessionRuns.values()) {
        if (control.run.roleId === roleId) return true;
      }
    }
    return false;
  }

  isProviderBusy(providerId: string): boolean {
    for (const sessionRuns of this.activeBySession.values()) {
      for (const control of sessionRuns.values()) {
        if (control.providerId === providerId) return true;
      }
    }
    return false;
  }

  cancel(sessionId: string, runId: string): boolean {
    const entry = this.activeBySession.get(sessionId)?.get(runId);
    if (!entry) return false;
    entry.abortController.abort();
    return true;
  }

  cancelAll(sessionId: string): void {
    const map = this.activeBySession.get(sessionId);
    if (!map) return;
    for (const entry of map.values()) entry.abortController.abort();
  }

  removeSession(sessionId: string): void {
    this.cancelAll(sessionId);
    this.activeBySession.delete(sessionId);
    this.historyBySession.delete(sessionId);
  }

  disposeAll(): void {
    for (const sessionId of [...this.activeBySession.keys()]) {
      this.cancelAll(sessionId);
    }
    this.activeBySession.clear();
    this.historyBySession.clear();
  }
}
