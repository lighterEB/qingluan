import { isAbsolute, relative, resolve, sep } from 'node:path';

import type {
  AutoApprovalRuleKind,
  AutoApprovalRuleRecord,
  AutoApprovalRuleStore,
} from '../database/auto-approval-store.js';
import { ServiceError } from '../settings/provider-service.js';

export interface RedlinePatternInfo {
  readonly id: string;
  readonly label: string;
  readonly pattern: RegExp;
}

export const FORBIDDEN_COMMAND_PATTERNS: readonly RedlinePatternInfo[] = [
  {
    id: 'rm_root_or_home',
    label: '递归强制删除根目录、家目录或通配路径',
    pattern:
      /\brm\s+[^\n]*-(?:[a-z]*r[a-z]*f|[a-z]*f[a-z]*r)\b[^\n]*(?:\/(?:\s|$|\*)|~|\*)/i,
  },
  {
    id: 'git_force_push',
    label: '强制推送 Git 分支',
    pattern: /\bgit\s+push\b[^\n]*(?:--force(?:-with-lease)?|\s-f\b)/i,
  },
  {
    id: 'git_reset_hard',
    label: '丢弃工作区改动的 git reset --hard / clean -f',
    pattern: /\bgit\s+(?:reset\s+--hard|clean\s+-[a-z]*f)/i,
  },
  {
    id: 'privilege_escalation',
    label: '提权与系统级权限修改（sudo / su / chmod 777 / chown -R）',
    pattern: /(?:^|\s)(?:sudo|su)\s+|\bchmod\s+(?:-R\s+)?777\b|\bchown\s+-R\b/i,
  },
  {
    id: 'pipe_to_shell',
    label: '远程下载并直接管道执行脚本',
    pattern: /\b(?:curl|wget)\b[^\n]*\|\s*(?:sh|bash|zsh|pwsh|powershell)\b/i,
  },
  {
    id: 'system_disk_power',
    label: '格式化磁盘、裸写设备或关机重启',
    pattern: /\b(?:mkfs(?:\.[a-z0-9]+)?|dd\s+if=|shutdown|reboot|poweroff)\b/i,
  },
  {
    id: 'destructive_sql',
    label: '破坏性数据库删表/删库指令',
    pattern: /\b(?:drop\s+(?:table|database)|truncate\s+table)\b/i,
  },
];

const SHELL_CHAINING_PATTERN = /[;&|`\n\r<>]|\$\(/;
const READONLY_SEARCH_TOOLS = new Set(['find', 'grep', 'ls']);
const FILE_TOOLS = new Set(['read', 'write', 'edit']);

export function normalizeCommandText(command: string): string {
  return command.trim().replace(/\s+/g, ' ');
}

export function matchRedlinePattern(
  command: string,
): RedlinePatternInfo | null {
  const normalized = normalizeCommandText(command);
  if (!normalized) return null;
  for (const item of FORBIDDEN_COMMAND_PATTERNS) {
    if (item.pattern.test(normalized)) return item;
  }
  return null;
}

export function hasShellChaining(command: string): boolean {
  return SHELL_CHAINING_PATTERN.test(command);
}

export function isPatternForbidden(
  pattern: string,
  kind: AutoApprovalRuleKind,
): string | null {
  const normalized = normalizeCommandText(pattern);
  if (!normalized) return '规则内容不能为空';
  if (kind === 'command_prefix') {
    if (hasShellChaining(normalized)) {
      return '命令白名单不支持管道、重定向或命令串接符号';
    }
    const redline = matchRedlinePattern(normalized);
    if (redline) return `高危红线命令禁止加入白名单：${redline.label}`;
    const firstToken = normalized.split(' ')[0]?.toLowerCase() ?? '';
    if (
      ['rm', 'sudo', 'su', 'dd', 'mkfs', 'shutdown', 'reboot'].includes(
        firstToken,
      )
    ) {
      return `命令 ${firstToken} 禁止作为自动审批前缀`;
    }
  }
  return null;
}

function isInsideCwd(cwd: string, candidate?: unknown): boolean {
  if (candidate === undefined || candidate === null || candidate === '') {
    return true;
  }
  if (typeof candidate !== 'string') return false;
  const resolvedRoot = resolve(cwd);
  const resolvedTarget = resolve(cwd, candidate);
  const rel = relative(resolvedRoot, resolvedTarget);
  if (rel === '') return true;
  if (isAbsolute(rel) || rel.startsWith('..')) return false;
  return rel.split(sep).every((part) => !part.startsWith('.'));
}

export function suggestWhitelistRule(
  toolName: string,
  input: Record<string, unknown>,
): { readonly pattern: string; readonly kind: AutoApprovalRuleKind } | null {
  if (toolName === 'bash' || toolName === 'powershell') {
    const raw = typeof input.command === 'string' ? input.command : '';
    const normalized = normalizeCommandText(raw);
    if (
      !normalized ||
      hasShellChaining(raw) ||
      matchRedlinePattern(normalized)
    ) {
      return null;
    }
    const tokens = normalized.split(' ');
    const multiWordRoots = new Set([
      'git',
      'npm',
      'pnpm',
      'yarn',
      'npx',
      'flutter',
      'dart',
      'cargo',
      'go',
      'python',
      'python3',
      'pip',
      'docker',
    ]);
    const prefix =
      tokens.length >= 2 && multiWordRoots.has(tokens[0].toLowerCase())
        ? `${tokens[0]} ${tokens[1]}`
        : tokens[0];
    if (isPatternForbidden(prefix, 'command_prefix')) return null;
    return { pattern: prefix, kind: 'command_prefix' };
  }
  if (FILE_TOOLS.has(toolName)) return null;
  return { pattern: toolName, kind: 'tool_name' };
}

export interface LeadAutoEvaluation {
  readonly decision: 'auto_approve' | 'ask';
  readonly isRedline: boolean;
  readonly reason?: string;
  readonly rulePattern?: string;
}

export function evaluateLeadAutoApproval(options: {
  readonly toolName: string;
  readonly input: Record<string, unknown>;
  readonly cwd: string;
  readonly isHighRisk: boolean;
  readonly rules: readonly AutoApprovalRuleRecord[];
}): LeadAutoEvaluation {
  const { toolName, input, cwd, isHighRisk, rules } = options;

  if (toolName === 'bash' || toolName === 'powershell') {
    const raw = typeof input.command === 'string' ? input.command : '';
    const normalized = normalizeCommandText(raw);
    if (!normalized) return { decision: 'ask', isRedline: false };
    if (matchRedlinePattern(normalized)) {
      return { decision: 'ask', isRedline: true };
    }
    if (hasShellChaining(raw)) {
      return { decision: 'ask', isRedline: false };
    }
    for (const rule of rules) {
      if (!rule.enabled || rule.kind !== 'command_prefix') continue;
      const prefix = normalizeCommandText(rule.pattern);
      if (normalized === prefix || normalized.startsWith(`${prefix} `)) {
        return {
          decision: 'auto_approve',
          isRedline: false,
          reason: `命中命令白名单：${prefix}`,
          rulePattern: prefix,
        };
      }
    }
    return { decision: 'ask', isRedline: false };
  }

  if (FILE_TOOLS.has(toolName)) {
    if (!isHighRisk) {
      return {
        decision: 'auto_approve',
        isRedline: false,
        reason: '工作区内常规文件操作',
      };
    }
    return { decision: 'ask', isRedline: false };
  }

  if (READONLY_SEARCH_TOOLS.has(toolName) && isInsideCwd(cwd, input.path)) {
    return {
      decision: 'auto_approve',
      isRedline: false,
      reason: '工作区内只读检索',
    };
  }

  for (const rule of rules) {
    if (!rule.enabled || rule.kind !== 'tool_name') continue;
    if (rule.pattern === toolName) {
      return {
        decision: 'auto_approve',
        isRedline: false,
        reason: `命中工具白名单：${rule.pattern}`,
        rulePattern: rule.pattern,
      };
    }
  }

  return { decision: 'ask', isRedline: false };
}

export function addPendingApprovalToWhitelist(
  store: AutoApprovalRuleStore | undefined,
  pending: {
    readonly isRedline?: boolean;
    readonly toolName: string;
    readonly input: Record<string, unknown>;
  },
): void {
  if (pending.isRedline) {
    throw new ServiceError(
      400,
      'redline_not_whitelistable',
      '高危红线操作禁止加入白名单',
    );
  }
  const suggested = suggestWhitelistRule(pending.toolName, pending.input);
  if (!suggested) {
    throw new ServiceError(
      400,
      'not_whitelistable',
      '该操作无法提取为安全的白名单规则',
    );
  }
  const forbidden = isPatternForbidden(suggested.pattern, suggested.kind);
  if (forbidden) {
    throw new ServiceError(400, 'redline_not_whitelistable', forbidden);
  }
  store?.upsertEnabled(suggested.pattern, suggested.kind);
}
