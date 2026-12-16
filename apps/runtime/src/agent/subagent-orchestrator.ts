import { randomUUID } from 'node:crypto';
import type { ExtensionFactory } from '@earendil-works/pi-coding-agent';
import type { Usage } from '@earendil-works/pi-ai';

import type { RuntimeConfig } from '../config.js';
import type {
  AssistantRecord,
  AssistantStore,
} from '../database/assistant-store.js';
import type { AutoApprovalRuleRecord } from '../database/auto-approval-store.js';
import type {
  PipelineRecord,
  PipelineStep,
} from '../database/pipeline-store.js';
import type { ApprovalPolicy } from '../database/settings-store.js';
import { ServiceError } from '../settings/provider-service.js';
import type { ProviderService } from '../settings/provider-service.js';
import type { SubagentRunPayload } from '../transport/events.js';
import type { WsHub } from '../transport/ws-hub.js';
import type { ApprovalGate } from './approval-gate.js';
import { executeChildSubagentSession } from './subagent-runner.js';

export const MAX_SUBAGENT_DEPTH = 2;
export const MAX_SUBAGENT_CONCURRENCY = 4;

interface ActiveRunControl {
  run: SubagentRunPayload;
  abortController: AbortController;
}

export interface RunSubagentInput {
  readonly parentSessionId: string;
  readonly cwd: string;
  readonly isWorkspaceSession: boolean;
  readonly isProjectTrusted: boolean;
  readonly roleId: string;
  readonly task: string;
  readonly context?: string;
  readonly depth: number;
  readonly pipelineId?: string;
  readonly stepLabel?: string;
  readonly parentSignal?: AbortSignal;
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
  private readonly runsBySession = new Map<
    string,
    Map<string, ActiveRunControl>
  >();
  private readonly runningCountBySession = new Map<string, number>();
  private readonly waitersBySession = new Map<string, Array<() => void>>();

  constructor(
    private readonly config: RuntimeConfig,
    private readonly assistantStore: AssistantStore,
    private readonly providerService: ProviderService,
    private readonly approvalGate: ApprovalGate,
    private readonly wsHub: WsHub,
  ) {}

  listForSession(sessionId: string): SubagentRunPayload[] {
    const map = this.runsBySession.get(sessionId);
    return map ? [...map.values()].map((entry) => entry.run) : [];
  }

  cancelRun(sessionId: string, runId: string): boolean {
    const entry = this.runsBySession.get(sessionId)?.get(runId);
    if (!entry) return false;
    if (entry.run.status !== 'queued' && entry.run.status !== 'running') {
      return false;
    }
    entry.abortController.abort();
    return true;
  }

  cancelAllForSession(sessionId: string): void {
    const map = this.runsBySession.get(sessionId);
    if (!map) return;
    for (const entry of map.values()) {
      if (entry.run.status === 'queued' || entry.run.status === 'running') {
        entry.abortController.abort();
      }
    }
  }

  private resolveDelegatedRole(roleRef: string): AssistantRecord {
    const trimmed = roleRef.trim();
    const role =
      this.assistantStore.getById(trimmed) ??
      this.assistantStore
        .list()
        .find((item) => item.name === trimmed || item.icon === trimmed);
    if (!role) {
      throw new ServiceError(
        404,
        'subagent_role_not_found',
        `未找到角色：${roleRef}`,
      );
    }
    if (!role.canBeDelegated) {
      throw new ServiceError(
        400,
        'subagent_role_not_delegable',
        `角色「${role.name}」未开启被委派权限`,
      );
    }
    return role;
  }

  private async acquireSlot(
    sessionId: string,
    signal: AbortSignal,
  ): Promise<void> {
    const current = this.runningCountBySession.get(sessionId) ?? 0;
    if (current < MAX_SUBAGENT_CONCURRENCY) {
      this.runningCountBySession.set(sessionId, current + 1);
      return;
    }
    await new Promise<void>((resolve, reject) => {
      if (signal.aborted) {
        reject(new Error('子代理任务已取消'));
        return;
      }
      const queue = this.waitersBySession.get(sessionId) ?? [];
      const onSlot = () => {
        signal.removeEventListener('abort', onAbort);
        const nowCount = this.runningCountBySession.get(sessionId) ?? 0;
        this.runningCountBySession.set(sessionId, nowCount + 1);
        resolve();
      };
      const onAbort = () => {
        const idx = queue.indexOf(onSlot);
        if (idx >= 0) queue.splice(idx, 1);
        reject(new Error('子代理任务已取消'));
      };
      signal.addEventListener('abort', onAbort, { once: true });
      queue.push(onSlot);
      this.waitersBySession.set(sessionId, queue);
    });
  }

  private releaseSlot(sessionId: string): void {
    const current = this.runningCountBySession.get(sessionId) ?? 0;
    this.runningCountBySession.set(sessionId, Math.max(0, current - 1));
    this.waitersBySession.get(sessionId)?.shift()?.();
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
    };
    const sessionRuns =
      this.runsBySession.get(input.parentSessionId) ??
      new Map<string, ActiveRunControl>();
    sessionRuns.set(run.id, control);
    this.runsBySession.set(input.parentSessionId, sessionRuns);
    this.wsHub.broadcast({
      type: 'subagent.spawned',
      sessionId: input.parentSessionId,
      run,
    });
    return control;
  }

  private buildNestedExtensions(input: RunSubagentInput): ExtensionFactory[] {
    if (input.depth >= MAX_SUBAGENT_DEPTH) return [];
    return [
      this.createDelegateExtension({
        parentSessionId: input.parentSessionId,
        cwd: input.cwd,
        isWorkspaceSession: input.isWorkspaceSession,
        isProjectTrusted: input.isProjectTrusted,
        depth: input.depth + 1,
        getPolicy: input.getPolicy,
        listAutoApprovalRules: input.listAutoApprovalRules,
      }),
    ];
  }

  async runSubagent(input: RunSubagentInput): Promise<SubagentRunPayload> {
    if (input.depth > MAX_SUBAGENT_DEPTH) {
      throw new ServiceError(
        400,
        'subagent_max_depth_exceeded',
        `子代理嵌套层级已达上限（最大 ${MAX_SUBAGENT_DEPTH} 层）`,
      );
    }
    const role = this.resolveDelegatedRole(input.roleId);
    const control = this.registerRun(role, input);
    const startedMs = Date.now();
    const onParentAbort = () => control.abortController.abort();
    input.parentSignal?.addEventListener('abort', onParentAbort, {
      once: true,
    });

    let slotAcquired = false;
    try {
      await this.acquireSlot(
        input.parentSessionId,
        control.abortController.signal,
      );
      slotAcquired = true;
      control.run = { ...control.run, status: 'running' };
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
          role,
          task: input.task,
          context: input.context,
          signal: control.abortController.signal,
          extraExtensions: this.buildNestedExtensions(input),
          getPolicy: input.getPolicy,
          listAutoApprovalRules: input.listAutoApprovalRules,
          onUsage: input.onUsage,
        },
      );
      control.run = {
        ...control.run,
        status: control.abortController.signal.aborted
          ? 'cancelled'
          : 'completed',
        output: exec.output,
        previewText: exec.output.slice(0, 200),
        durationMs: Date.now() - startedMs,
        ...(exec.usage ? { usage: exec.usage } : {}),
        costUsd: exec.costUsd,
        finishedAt: new Date().toISOString(),
      };
    } catch (error) {
      const cancelled = control.abortController.signal.aborted;
      const msg = error instanceof Error ? error.message : String(error);
      control.run = {
        ...control.run,
        status: cancelled ? 'cancelled' : 'failed',
        errorMessage: cancelled ? '任务已取消' : msg,
        durationMs: Date.now() - startedMs,
        finishedAt: new Date().toISOString(),
      };
    } finally {
      input.parentSignal?.removeEventListener('abort', onParentAbort);
      if (slotAcquired) this.releaseSlot(input.parentSessionId);
      this.wsHub.broadcast({
        type: 'subagent.completed',
        sessionId: input.parentSessionId,
        run: control.run,
      });
    }
    return control.run;
  }

  async runPipeline(options: {
    pipeline: PipelineRecord;
    input: string;
    parentSessionId: string;
    cwd: string;
    isWorkspaceSession: boolean;
    isProjectTrusted: boolean;
    getPolicy: () => ApprovalPolicy;
    listAutoApprovalRules: () => readonly AutoApprovalRuleRecord[];
  }): Promise<{ runs: SubagentRunPayload[]; finalOutput: string }> {
    const runs: SubagentRunPayload[] = [];
    let previousOutput = '';
    for (const group of groupPipelineSteps(options.pipeline.steps)) {
      const groupRuns = await Promise.all(
        group.map((step) =>
          this.runSubagent({
            parentSessionId: options.parentSessionId,
            cwd: options.cwd,
            isWorkspaceSession: options.isWorkspaceSession,
            isProjectTrusted: options.isProjectTrusted,
            roleId: step.roleId,
            task: step.promptTemplate
              .replaceAll('{{input}}', options.input)
              .replaceAll('{{previous}}', previousOutput),
            depth: 1,
            pipelineId: options.pipeline.id,
            stepLabel: step.label,
            getPolicy: options.getPolicy,
            listAutoApprovalRules: options.listAutoApprovalRules,
          }),
        ),
      );
      runs.push(...groupRuns);
      const failed = groupRuns.find((r) => r.status !== 'completed');
      if (failed) return { runs, finalOutput: failed.errorMessage ?? '' };
      previousOutput = groupRuns
        .map((r) => `[${r.stepLabel ?? r.roleName}]\n${r.output ?? ''}`)
        .join('\n\n');
    }
    return { runs, finalOutput: previousOutput };
  }

  createDelegateExtension(options: {
    parentSessionId: string;
    cwd: string;
    isWorkspaceSession: boolean;
    isProjectTrusted: boolean;
    depth: number;
    getPolicy: () => ApprovalPolicy;
    listAutoApprovalRules: () => readonly AutoApprovalRuleRecord[];
  }): ExtensionFactory {
    return (pi) => {
      pi.registerTool({
        name: 'delegate',
        label: '委派子代理',
        description:
          '将边界清晰的子任务委派给指定角色（如 builtin-reviewer、builtin-architect、builtin-debugger 等）在独立上下文中执行，支持并发调用。',
        executionMode: 'parallel',
        parameters: {
          type: 'object',
          properties: {
            roleId: { type: 'string', description: '目标角色 ID 或名称' },
            task: {
              type: 'string',
              description: '自包含的子任务目标与期望交付',
            },
            context: { type: 'string', description: '显式移交上下文（可选）' },
          },
          required: ['roleId', 'task'],
        } as never,
        execute: async (_toolCallId, rawParams, signal) => {
          const params = rawParams as {
            roleId: string;
            task: string;
            context?: string;
          };
          const run = await this.runSubagent({
            ...options,
            roleId: params.roleId,
            task: params.task,
            context: params.context,
            parentSignal: signal,
            onUsage: (u) => {
              pi.appendUsage({
                kind: 'subagent',
                provider: u.provider,
                model: u.model,
                usage: u.usage,
                note: u.note,
              });
            },
          });
          const text =
            run.status === 'completed'
              ? `【${run.roleName}】\n${run.output ?? ''}`
              : `子代理「${run.roleName}」执行${run.status === 'cancelled' ? '已取消' : '失败'}：${run.errorMessage ?? ''}`;
          return { content: [{ type: 'text', text }], details: { run } };
        },
      });
    };
  }
}

function groupPipelineSteps(steps: readonly PipelineStep[]): PipelineStep[][] {
  const groups: PipelineStep[][] = [];
  for (const step of steps) {
    const prev = groups.at(-1);
    if (
      step.parallelGroup &&
      prev &&
      prev[0]?.parallelGroup === step.parallelGroup
    ) {
      prev.push(step);
    } else {
      groups.push([step]);
    }
  }
  return groups;
}
