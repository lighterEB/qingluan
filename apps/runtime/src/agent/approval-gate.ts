import { randomUUID } from 'node:crypto';

import type { ExtensionFactory } from '@earendil-works/pi-coding-agent';

import type { AutoApprovalRuleRecord } from '../database/auto-approval-store.js';
import type { ApprovalPolicy } from '../database/settings-store.js';
import type { PendingApprovalPayload } from '../transport/events.js';
import {
  evaluateLeadAutoApproval,
  suggestWhitelistRule,
} from './auto-approval.js';
import { isHighRiskToolCall } from './tool-risk.js';

type GateResult = { block: true; reason: string } | undefined;
type ApprovalDecision = 'allow' | 'deny' | 'cancelled';

export interface AutoApprovedInfo {
  readonly sessionId: string;
  readonly toolCallId: string;
  readonly toolName: string;
  readonly reason: string;
  readonly rulePattern?: string;
}

interface PendingEntry {
  readonly payload: PendingApprovalPayload;
  readonly resolve: (result: GateResult, decision: ApprovalDecision) => void;
}

function summarizeToolCall(
  toolName: string,
  input: Record<string, unknown>,
): string {
  const pathVal = typeof input.path === 'string' ? input.path : '';
  const cmdVal = typeof input.command === 'string' ? input.command : '';
  switch (toolName) {
    case 'write':
      return pathVal ? `写入文件 ${pathVal}` : '写入文件';
    case 'edit':
      return pathVal ? `编辑文件 ${pathVal}` : '编辑文件';
    case 'read':
      return pathVal ? `读取文件 ${pathVal}` : '读取文件';
    case 'bash':
    case 'powershell':
      return cmdVal ? `执行命令：${cmdVal}` : '执行终端命令';
    default:
      return `调用工具 ${toolName}`;
  }
}

export class ApprovalGate {
  private readonly pending = new Map<string, PendingEntry>();

  createExtension(options: {
    sessionId: string;
    getPolicy: () => ApprovalPolicy;
    listAutoApprovalRules?: () => readonly AutoApprovalRuleRecord[];
    onAutoApproved?: (info: AutoApprovedInfo) => void;
    onRequested: (payload: PendingApprovalPayload) => void;
    onResolved: (
      sessionId: string,
      approvalId: string,
      decision: ApprovalDecision,
      toolCallId: string,
    ) => void;
  }): ExtensionFactory {
    return (pi) => {
      pi.on('tool_call', async (event, ctx) => {
        const policy = options.getPolicy();
        if (ctx.signal?.aborted) {
          return { block: true, reason: '任务已停止' };
        }
        if (policy === 'full_access') return undefined;
        const inputRecord = event.input;
        const isHighRisk = await isHighRiskToolCall(
          event.toolName,
          inputRecord,
          ctx.cwd,
        );
        if (policy === 'high_risk' && !isHighRisk) {
          return undefined;
        }

        let isRedline = false;
        if (policy === 'lead_auto') {
          const rules = options.listAutoApprovalRules?.() ?? [];
          const evalResult = evaluateLeadAutoApproval({
            toolName: event.toolName,
            input: inputRecord,
            cwd: ctx.cwd,
            isHighRisk,
            rules,
          });
          if (evalResult.decision === 'auto_approve') {
            options.onAutoApproved?.({
              sessionId: options.sessionId,
              toolCallId: event.toolCallId,
              toolName: event.toolName,
              reason: evalResult.reason ?? '自动审批通过',
              rulePattern: evalResult.rulePattern,
            });
            return undefined;
          }
          isRedline = evalResult.isRedline;
        }

        const suggested = isRedline
          ? null
          : suggestWhitelistRule(event.toolName, inputRecord);
        const approvalId = randomUUID();
        const payload: PendingApprovalPayload = {
          approvalId,
          sessionId: options.sessionId,
          toolCallId: event.toolCallId,
          toolName: event.toolName,
          input: inputRecord,
          summary: summarizeToolCall(event.toolName, inputRecord),
          isHighRisk: isHighRisk || isRedline,
          ...(isRedline ? { isRedline: true } : {}),
          ...(suggested
            ? {
                suggestedWhitelistPattern: suggested.pattern,
                suggestedWhitelistKind: suggested.kind,
              }
            : {}),
          cwd: ctx.cwd,
          approvalPolicy: policy,
          createdAt: new Date().toISOString(),
        };

        return await this.waitForDecision({
          payload,
          signal: ctx.signal,
          onRequested: options.onRequested,
          onResolved: options.onResolved,
        });
      });
    };
  }

  private waitForDecision(options: {
    payload: PendingApprovalPayload;
    signal?: AbortSignal;
    onRequested: (payload: PendingApprovalPayload) => void;
    onResolved: (
      sessionId: string,
      approvalId: string,
      decision: ApprovalDecision,
      toolCallId: string,
    ) => void;
  }): Promise<GateResult> {
    const { payload, signal } = options;
    return new Promise<GateResult>((resolve) => {
      let settled = false;
      const finish = (result: GateResult, decision: ApprovalDecision) => {
        if (settled) return;
        settled = true;
        this.pending.delete(payload.approvalId);
        signal?.removeEventListener('abort', onAbort);
        options.onResolved(
          payload.sessionId,
          payload.approvalId,
          decision,
          payload.toolCallId,
        );
        resolve(result);
      };

      const onAbort = () => {
        finish({ block: true, reason: '任务已停止' }, 'cancelled');
      };

      if (signal?.aborted) {
        onAbort();
        return;
      }
      signal?.addEventListener('abort', onAbort, { once: true });

      this.pending.set(payload.approvalId, { payload, resolve: finish });
      options.onRequested(payload);
    });
  }

  getPending(
    sessionId: string,
    approvalId: string,
  ): PendingApprovalPayload | null {
    const entry = this.pending.get(approvalId);
    if (!entry || entry.payload.sessionId !== sessionId) return null;
    return entry.payload;
  }

  resolve(
    sessionId: string,
    approvalId: string,
    decision: 'allow' | 'deny',
    reason?: string,
  ): boolean {
    const entry = this.pending.get(approvalId);
    if (!entry || entry.payload.sessionId !== sessionId) {
      return false;
    }
    if (decision === 'allow') {
      entry.resolve(undefined, 'allow');
    } else {
      entry.resolve(
        {
          block: true,
          reason: reason?.trim() || '用户拒绝执行该操作',
        },
        'deny',
      );
    }
    return true;
  }

  listForSession(sessionId: string): PendingApprovalPayload[] {
    const items: PendingApprovalPayload[] = [];
    for (const entry of this.pending.values()) {
      if (entry.payload.sessionId === sessionId) {
        items.push(entry.payload);
      }
    }
    return items;
  }

  cancelForSession(sessionId: string): void {
    for (const [id, entry] of this.pending.entries()) {
      if (entry.payload.sessionId === sessionId) {
        this.pending.delete(id);
        entry.resolve({ block: true, reason: '会话已关闭' }, 'cancelled');
      }
    }
  }

  cancelAll(): void {
    for (const [id, entry] of this.pending.entries()) {
      this.pending.delete(id);
      entry.resolve({ block: true, reason: 'Runtime 正在关闭' }, 'cancelled');
    }
  }
}
