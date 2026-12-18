import type { ExtensionFactory } from '@earendil-works/pi-coding-agent';

import type { AutoApprovalRuleRecord } from '../database/auto-approval-store.js';
import type { ApprovalPolicy } from '../database/settings-store.js';
import type { SubagentRunPayload } from '../transport/events.js';
import type { RunSubagentInput } from './subagent-orchestrator.js';
import type { SubagentSlotLease } from './subagent-slots.js';

export interface DelegateExtensionOptions {
  readonly parentSessionId: string;
  readonly cwd: string;
  readonly isWorkspaceSession: boolean;
  readonly isProjectTrusted: boolean;
  readonly getIsProjectTrusted?: () => boolean;
  readonly getParentModel?: () =>
    { readonly providerId: string; readonly modelId: string } | undefined;
  readonly depth: number;
  readonly parentSlot?: SubagentSlotLease;
  readonly getPolicy: () => ApprovalPolicy;
  readonly listAutoApprovalRules: () => readonly AutoApprovalRuleRecord[];
}

export function createDelegateExtension(
  options: DelegateExtensionOptions,
  runSubagent: (input: RunSubagentInput) => Promise<SubagentRunPayload>,
): ExtensionFactory {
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
        const parentModel = options.getParentModel?.();
        const run = await runSubagent({
          ...options,
          ...(parentModel ? { parentModel } : {}),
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
