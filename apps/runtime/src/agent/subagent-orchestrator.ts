import { randomUUID } from 'node:crypto';
import { setTimeout as delay } from 'node:timers/promises';
import type { Usage } from '@earendil-works/pi-ai';

import type { RuntimeConfig } from '../config.js';
import type { AssistantStore } from '../database/assistant-store.js';
import type { AssistantRecord } from '../database/assistant-store.js';
import type { AutoApprovalRuleRecord } from '../database/auto-approval-store.js';
import type { PipelineStep } from '../database/pipeline-store.js';
import type { ApprovalPolicy } from '../database/settings-store.js';
import { ServiceError } from '../settings/provider-service.js';
import type { ProviderService } from '../settings/provider-service.js';
import type { SubagentRunPayload } from '../transport/events.js';
import type { WsHub } from '../transport/ws-hub.js';
import type { ApprovalGate } from './approval-gate.js';
import {
  createDelegateExtension,
  type DelegateExtensionOptions,
} from './subagent-delegate.js';
import {
  executePipeline,
  type PipelineExecutionOptions,
} from './subagent-pipeline.js';
import { assertPipelineRoles, resolveDelegatedRole } from './subagent-roles.js';
import {
  SubagentRunRegistry,
  type ActiveRunControl,
} from './subagent-run-registry.js';
import { executeChildSubagentSession } from './subagent-runner.js';
import {
  MAX_SUBAGENT_CONCURRENCY,
  SubagentSlots,
  type SubagentSlotLease,
} from './subagent-slots.js';

export const MAX_SUBAGENT_DEPTH = 2;
export { MAX_SUBAGENT_CONCURRENCY };

export interface RunSubagentInput {
  readonly parentSessionId: string;
  readonly cwd: string;
  readonly isWorkspaceSession: boolean;
  readonly isProjectTrusted: boolean;
  readonly getIsProjectTrusted?: () => boolean;
  readonly parentModel?: {
    readonly providerId: string;
    readonly modelId: string;
  };
  readonly roleId: string;
  readonly task: string;
  readonly context?: string;
  readonly depth: number;
  readonly pipelineId?: string;
  readonly stepLabel?: string;
  readonly parentSignal?: AbortSignal;
  readonly parentSlot?: SubagentSlotLease;
  readonly getPolicy: () => ApprovalPolicy;
  readonly listAutoApprovalRules: () => readonly AutoApprovalRuleRecord[];
  readonly onUsage?: (entry: {
    provider: string;
    model: string;
    usage: Usage;
    note: string;
  }) => void;
}

export class SubagentOrchestrator {
  private readonly runs = new SubagentRunRegistry();
  private readonly slots = new SubagentSlots();
  private readonly activeRunPromises = new Set<Promise<unknown>>();
  private shuttingDown = false;

  constructor(
    private readonly config: RuntimeConfig,
    private readonly assistantStore: AssistantStore,
    private readonly providerService: ProviderService,
    private readonly approvalGate: ApprovalGate,
    private readonly wsHub: WsHub,
  ) {}

  listForSession(sessionId: string): SubagentRunPayload[] {
    return this.runs.list(sessionId);
  }

  hasActiveRuns(sessionId: string): boolean {
    return this.runs.hasActive(sessionId);
  }

  getActiveSessionIds(): string[] {
    return this.runs.activeSessionIds();
  }

  isProviderBusy(providerId: string): boolean {
    return this.runs.isProviderBusy(providerId);
  }

  isRoleBusy(roleId: string): boolean {
    return this.runs.isRoleBusy(roleId);
  }

  cancelRun(sessionId: string, runId: string): boolean {
    return this.runs.cancel(sessionId, runId);
  }

  cancelAllForSession(sessionId: string): void {
    this.runs.cancelAll(sessionId);
  }

  cleanupForSession(sessionId: string): void {
    this.runs.removeSession(sessionId);
    this.slots.cleanup(sessionId);
  }

  disposeAll(): void {
    this.shuttingDown = true;
    this.runs.disposeAll();
    this.slots.cleanupAll();
  }

  async shutdown(timeoutMs = 5_000): Promise<void> {
    this.disposeAll();
    if (this.activeRunPromises.size === 0) return;
    await Promise.race([
      Promise.allSettled([...this.activeRunPromises]),
      delay(timeoutMs),
    ]);
  }

  assertPipelineRoles(steps: readonly PipelineStep[]): void {
    assertPipelineRoles(this.assistantStore, steps);
  }

  private registerRun(
    role: AssistantRecord,
    input: RunSubagentInput,
  ): ActiveRunControl {
    const run: SubagentRunPayload = {
      id: randomUUID(),
      parentSessionId: input.parentSessionId,
      roleId: role.id,
      roleName: role.name,
      roleIcon: role.icon,
      task: input.task,
      status: 'queued',
      depth: input.depth,
      ...(input.pipelineId ? { pipelineId: input.pipelineId } : {}),
      ...(input.stepLabel ? { stepLabel: input.stepLabel } : {}),
      startedAt: new Date().toISOString(),
    };
    const control: ActiveRunControl = {
      run,
      abortController: new AbortController(),
      providerId: role.modelProvider,
    };
    this.runs.add(input.parentSessionId, control);
    this.wsHub.broadcast({
      type: 'subagent.spawned',
      sessionId: input.parentSessionId,
      run,
    });
    return control;
  }

  private buildNestedExtensions(
    input: RunSubagentInput,
    slot: SubagentSlotLease,
  ) {
    if (input.depth >= MAX_SUBAGENT_DEPTH) return [];
    return [
      this.createDelegateExtension({
        parentSessionId: input.parentSessionId,
        cwd: input.cwd,
        isWorkspaceSession: input.isWorkspaceSession,
        isProjectTrusted: input.isProjectTrusted,
        ...(input.getIsProjectTrusted
          ? { getIsProjectTrusted: input.getIsProjectTrusted }
          : {}),
        ...(input.parentModel
          ? { getParentModel: () => input.parentModel }
          : {}),
        depth: input.depth + 1,
        parentSlot: slot,
        getPolicy: input.getPolicy,
        listAutoApprovalRules: input.listAutoApprovalRules,
      }),
    ];
  }

  private async executeRun(
    input: RunSubagentInput,
    role: AssistantRecord,
    control: ActiveRunControl,
    lease: SubagentSlotLease,
    startedMs: number,
  ): Promise<void> {
    this.runs.update(input.parentSessionId, control, {
      ...control.run,
      status: 'running',
    });
    this.wsHub.broadcast({
      type: 'subagent.progress',
      sessionId: input.parentSessionId,
      runId: control.run.id,
      status: 'running',
    });
    const exec = await executeChildSubagentSession(
      {
        agentDir: this.config.agentDir,
        providerService: this.providerService,
        approvalGate: this.approvalGate,
        wsHub: this.wsHub,
      },
      {
        runId: control.run.id,
        parentSessionId: input.parentSessionId,
        cwd: input.cwd,
        isWorkspaceSession: input.isWorkspaceSession,
        isProjectTrusted: input.isProjectTrusted,
        ...(input.getIsProjectTrusted
          ? { getIsProjectTrusted: input.getIsProjectTrusted }
          : {}),
        ...(input.parentModel ? { parentModel: input.parentModel } : {}),
        role,
        task: input.task,
        context: input.context,
        signal: control.abortController.signal,
        extraExtensions: this.buildNestedExtensions(input, lease),
        getPolicy: input.getPolicy,
        listAutoApprovalRules: input.listAutoApprovalRules,
        onModelResolved: (model) => {
          control.providerId = model.provider;
        },
        onUsage: input.onUsage,
      },
    );
    this.runs.update(input.parentSessionId, control, {
      ...control.run,
      status: control.abortController.signal.aborted
        ? 'cancelled'
        : 'completed',
      output: exec.output,
      previewText: exec.output.slice(0, 200),
      durationMs: Date.now() - startedMs,
      ...(exec.usage ? { usage: exec.usage } : {}),
      ...(exec.costUsd !== undefined ? { costUsd: exec.costUsd } : {}),
      finishedAt: new Date().toISOString(),
    });
  }

  async runSubagent(input: RunSubagentInput): Promise<SubagentRunPayload> {
    if (this.shuttingDown) {
      throw new ServiceError(
        503,
        'runtime_shutting_down',
        '运行时正在关闭，无法启动新协作任务',
      );
    }
    if (input.depth > MAX_SUBAGENT_DEPTH) {
      throw new ServiceError(
        400,
        'subagent_max_depth_exceeded',
        `子代理嵌套层级已达上限（最大 ${MAX_SUBAGENT_DEPTH} 层）`,
      );
    }
    const taskPromise = this.runSubagentInternal(input);
    this.activeRunPromises.add(taskPromise);
    try {
      return await taskPromise;
    } finally {
      this.activeRunPromises.delete(taskPromise);
    }
  }

  private async runSubagentInternal(
    input: RunSubagentInput,
  ): Promise<SubagentRunPayload> {
    const role = resolveDelegatedRole(this.assistantStore, input.roleId);
    input.parentSlot?.pause();
    const control = this.registerRun(role, input);
    const startedMs = Date.now();
    const onParentAbort = () => control.abortController.abort();
    if (input.parentSignal?.aborted) control.abortController.abort();
    else {
      input.parentSignal?.addEventListener('abort', onParentAbort, {
        once: true,
      });
    }
    let lease: SubagentSlotLease | null = null;
    try {
      lease = await this.slots.acquire(
        input.parentSessionId,
        role.id,
        role.maxConcurrency,
        control.abortController.signal,
      );
      if (control.abortController.signal.aborted) {
        throw new Error('子代理任务已取消');
      }
      await this.executeRun(input, role, control, lease, startedMs);
    } catch (error) {
      const cancelled = control.abortController.signal.aborted;
      const msg = error instanceof Error ? error.message : String(error);
      this.runs.update(input.parentSessionId, control, {
        ...control.run,
        status: cancelled ? 'cancelled' : 'failed',
        errorMessage: cancelled ? '任务已取消' : msg,
        durationMs: Date.now() - startedMs,
        finishedAt: new Date().toISOString(),
      });
    } finally {
      input.parentSignal?.removeEventListener('abort', onParentAbort);
      lease?.release();
      this.runs.finish(input.parentSessionId, control);
      this.wsHub.broadcast({
        type: 'subagent.completed',
        sessionId: input.parentSessionId,
        run: control.run,
      });
      if (input.parentSlot) await input.parentSlot.resume();
    }
    return control.run;
  }

  async runPipeline(
    options: PipelineExecutionOptions,
  ): Promise<{ runs: SubagentRunPayload[]; finalOutput: string }> {
    if (this.shuttingDown) {
      throw new ServiceError(
        503,
        'runtime_shutting_down',
        '运行时正在关闭，无法启动新流水线',
      );
    }
    this.assertPipelineRoles(options.pipeline.steps);
    return executePipeline(options, (input) => this.runSubagent(input));
  }

  createDelegateExtension(options: DelegateExtensionOptions) {
    return createDelegateExtension(options, (input) => this.runSubagent(input));
  }
}
