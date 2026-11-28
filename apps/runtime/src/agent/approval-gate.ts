import { randomUUID } from 'node:crypto';

import type { ExtensionFactory } from '@earendil-works/pi-coding-agent';

import type { ApprovalPolicy } from '../database/settings-store.js';
import type { PendingApprovalPayload } from '../transport/events.js';

type GateResult = { block: true; reason: string } | undefined;

interface PendingEntry {
  readonly payload: PendingApprovalPayload;
  readonly resolve: (result: GateResult) => void;
}

const HIGH_RISK_TOOLS = new Set(['write', 'edit', 'bash', 'powershell']);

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
    onRequested: (payload: PendingApprovalPayload) => void;
    onResolved: (
      sessionId: string,
      approvalId: string,
      decision: 'allow' | 'deny' | 'cancelled',
    ) => void;
  }): ExtensionFactory {
    return (pi) => {
      pi.on('tool_call', async (event, ctx) => {
        const policy = options.getPolicy();
        if (policy === 'disabled') {
          return { block: true, reason: '当前会话已禁用工具调用' };
        }
        const isHighRisk = HIGH_RISK_TOOLS.has(event.toolName);
        if (policy === 'high_risk' && !isHighRisk) {
          return undefined;
        }

        const approvalId = randomUUID();
        const inputRecord = (event.input ?? {}) as Record<string, unknown>;
        const payload: PendingApprovalPayload = {
          approvalId,
          sessionId: options.sessionId,
          toolCallId: event.toolCallId,
          toolName: event.toolName,
          input: inputRecord,
          summary: summarizeToolCall(event.toolName, inputRecord),
          isHighRisk,
          createdAt: new Date().toISOString(),
        };

        return await new Promise<GateResult>((resolve) => {
          let settled = false;
          const finish = (
            result: GateResult,
            decision: 'allow' | 'deny' | 'cancelled',
          ) => {
            if (settled) return;
            settled = true;
            this.pending.delete(approvalId);
            ctx.signal?.removeEventListener('abort', onAbort);
            options.onResolved(options.sessionId, approvalId, decision);
            resolve(result);
          };

          const onAbort = () => {
            finish({ block: true, reason: '任务已停止' }, 'cancelled');
          };

          if (ctx.signal?.aborted) {
            onAbort();
            return;
          }
          ctx.signal?.addEventListener('abort', onAbort, { once: true });

          this.pending.set(approvalId, {
            payload,
            resolve: (res) => {
              if (options.getPolicy() === 'disabled') {
                finish(
                  { block: true, reason: '当前会话已禁用工具调用' },
                  'deny',
                );
                return;
              }
              finish(res, res?.block ? 'deny' : 'allow');
            },
          });
          options.onRequested(payload);
        });
      });
    };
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
      entry.resolve(undefined);
    } else {
      entry.resolve({
        block: true,
        reason: reason?.trim() || '用户拒绝执行该操作',
      });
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
        entry.resolve({ block: true, reason: '会话已关闭' });
      }
    }
  }

  cancelAll(): void {
    for (const [id, entry] of this.pending.entries()) {
      this.pending.delete(id);
      entry.resolve({ block: true, reason: 'Runtime 正在关闭' });
    }
  }
}
