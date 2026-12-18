import { execFile } from 'node:child_process';
import { mkdir, readdir } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';
import { promisify } from 'node:util';

import { isDirectory } from '../fs-utils.js';
import { ServiceError } from '../settings/provider-service.js';

const execFileAsync = promisify(execFile);
const GIT_TIMEOUT_MS = 120_000;

function sanitizeGitDetail(raw: string): string {
  return raw
    .replace(/([a-z][a-z0-9+.-]*:\/\/)([^/\s@]+)@/gi, '$1***@')
    .replace(/([A-Za-z0-9._-]+):([^@\s/]+)@([^\s/:]+[:/])/g, '$1:***@$3')
    .trim();
}

function assertNoEmbeddedCredentials(repoUrl: string): void {
  if (/^[a-z][a-z0-9+.-]*:\/\//i.test(repoUrl)) {
    let parsed: URL;
    try {
      parsed = new URL(repoUrl);
    } catch {
      throw new ServiceError(400, 'invalid_git_arg', '仓库地址格式无效');
    }
    const isSshScheme = parsed.protocol === 'ssh:';
    if (parsed.password || (!isSshScheme && parsed.username)) {
      throw new ServiceError(
        400,
        'git_credentials_in_url',
        '仓库地址不能包含内嵌账号或令牌，请改用系统 Git 凭据管理或 SSH 密钥',
      );
    }
    return;
  }
  // SCP 风格 git@host:org/repo 允许纯用户名，但禁止 user:pass@host:repo
  if (/^[^/\s:@]+:[^@\s/]+@[^/\s:]+:/i.test(repoUrl)) {
    throw new ServiceError(
      400,
      'git_credentials_in_url',
      '仓库地址不能包含内嵌密码或令牌，请改用 SSH 密钥',
    );
  }
}

async function runGit(args: string[], cwd?: string): Promise<string> {
  try {
    const { stdout } = await execFileAsync('git', args, {
      cwd,
      timeout: GIT_TIMEOUT_MS,
      maxBuffer: 4 * 1024 * 1024,
      env: { ...process.env, GIT_TERMINAL_PROMPT: '0' },
    });
    return stdout.trim();
  } catch (error) {
    const err = error as { stderr?: string; message?: string };
    const detail = sanitizeGitDetail(
      err.stderr || err.message || 'Git 执行失败',
    );
    throw new ServiceError(400, 'git_operation_failed', detail);
  }
}

function assertSafeGitArg(value: string, label: string): string {
  const trimmed = value.trim();
  if (!trimmed) {
    throw new ServiceError(400, 'invalid_git_arg', `${label}不能为空`);
  }
  if (trimmed.startsWith('-')) {
    throw new ServiceError(400, 'invalid_git_arg', `${label}不能以 "-" 开头`);
  }
  return trimmed;
}

async function assertTargetDirectoryReady(targetPath: string): Promise<void> {
  if (await isDirectory(targetPath)) {
    const entries = await readdir(targetPath);
    if (entries.length > 0) {
      throw new ServiceError(
        409,
        'target_dir_not_empty',
        '目标目录已存在且非空，请更换目录',
      );
    }
  } else {
    await mkdir(dirname(targetPath), { recursive: true });
  }
}

export async function cloneGitWorkspace(input: {
  repoUrl: string;
  targetDir: string;
  branch?: string;
  depth?: number;
}): Promise<{ path: string; branch: string; repoUrl: string }> {
  const repoUrl = assertSafeGitArg(input.repoUrl, '仓库地址');
  assertNoEmbeddedCredentials(repoUrl);
  if (!input.targetDir.trim()) {
    throw new ServiceError(400, 'invalid_path', '目标目录不能为空');
  }
  const targetPath = resolve(input.targetDir.trim());
  await assertTargetDirectoryReady(targetPath);

  const args = ['clone'];
  if (input.depth && Number.isInteger(input.depth) && input.depth > 0) {
    args.push('--depth', String(Math.min(100, input.depth)));
  }
  if (input.branch?.trim()) {
    args.push('--branch', assertSafeGitArg(input.branch, '分支名称'));
  }
  args.push('--', repoUrl, targetPath);
  await runGit(args);

  const detectedBranch =
    (await runGit(['rev-parse', '--abbrev-ref', 'HEAD'], targetPath).catch(
      () => input.branch?.trim() || 'HEAD',
    )) || 'HEAD';
  return { path: targetPath, branch: detectedBranch, repoUrl };
}

export async function createGitWorktreeWorkspace(input: {
  repoPath: string;
  targetDir: string;
  branch: string;
  createBranch?: boolean;
}): Promise<{ path: string; branch: string; parentPath: string }> {
  const rawRepo = input.repoPath.trim();
  const rawTarget = input.targetDir.trim();
  if (!rawRepo || !rawTarget) {
    throw new ServiceError(
      400,
      'invalid_path',
      '主仓库目录和目标目录均不能为空',
    );
  }
  const parentPath = resolve(rawRepo);
  const targetPath = resolve(rawTarget);
  if (!(await isDirectory(parentPath))) {
    throw new ServiceError(400, 'directory_not_found', '主仓库目录不存在');
  }
  const branch = assertSafeGitArg(input.branch, '分支名称');
  await assertTargetDirectoryReady(targetPath);

  const args = input.createBranch
    ? ['worktree', 'add', '-b', branch, '--', targetPath]
    : ['worktree', 'add', '--', targetPath, branch];
  await runGit(args, parentPath);

  return { path: targetPath, branch, parentPath };
}
