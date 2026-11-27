import { execFile } from 'node:child_process';
import { readFile, stat } from 'node:fs/promises';
import { isAbsolute, relative, resolve } from 'node:path';
import { promisify } from 'node:util';

import { ServiceError } from '../settings/provider-service.js';

const execFileAsync = promisify(execFile);
const MAX_UNTRACKED_DIFF_BYTES = 128 * 1024;

export interface GitChangedFile {
  readonly path: string;
  readonly indexStatus: string;
  readonly workTreeStatus: string;
  readonly untracked: boolean;
  readonly staged: boolean;
}

export interface GitStatusResult {
  readonly isGitRepo: boolean;
  readonly branch: string | null;
  readonly turnChanges: GitChangedFile[];
  readonly workspaceChanges: GitChangedFile[];
}

export interface GitDiffResult {
  readonly path: string;
  readonly diff: string;
  readonly additions: number;
  readonly deletions: number;
  readonly truncated: boolean;
}

export type GitBaseline = Map<string, string>;

async function runGit(
  cwd: string,
  args: string[],
): Promise<{ stdout: string; stderr: string }> {
  return execFileAsync('git', args, {
    cwd,
    maxBuffer: 4 * 1024 * 1024,
    encoding: 'utf8',
  });
}

async function isGitRepository(cwd: string): Promise<boolean> {
  try {
    const { stdout } = await runGit(cwd, [
      'rev-parse',
      '--is-inside-work-tree',
    ]);
    return stdout.trim() === 'true';
  } catch {
    return false;
  }
}

async function getCurrentBranch(cwd: string): Promise<string | null> {
  try {
    const { stdout } = await runGit(cwd, ['symbolic-ref', '--short', 'HEAD']);
    const name = stdout.trim();
    if (name) return name;
  } catch {
    // Detached HEAD or unborn branch.
  }
  try {
    const { stdout } = await runGit(cwd, ['rev-parse', '--short', 'HEAD']);
    return stdout.trim() ? `HEAD (${stdout.trim()})` : null;
  } catch {
    return 'HEAD';
  }
}

function parsePorcelainZ(raw: string): GitChangedFile[] {
  const entries: GitChangedFile[] = [];
  const tokens = raw.split('\0');
  for (let i = 0; i < tokens.length; i++) {
    const token = tokens[i];
    if (!token || token.length < 4) continue;
    const x = token[0];
    const y = token[1];
    let filePath = token.slice(3);
    if (x === 'R' || x === 'C' || y === 'R' || y === 'C') {
      i += 1;
    }
    const untracked = x === '?' && y === '?';
    const staged = !untracked && x !== ' ';
    filePath = filePath.replace(/\\/g, '/');
    entries.push({
      path: filePath,
      indexStatus: x,
      workTreeStatus: y,
      untracked,
      staged,
    });
  }
  return entries;
}

async function fingerprintFile(
  cwd: string,
  entry: GitChangedFile,
): Promise<string> {
  const fullPath = resolve(cwd, entry.path);
  const info = await stat(fullPath).catch(() => null);
  const mtime = info ? String(info.mtimeMs) : 'missing';
  const size = info ? String(info.size) : '0';
  return `${entry.indexStatus}${entry.workTreeStatus}:${mtime}:${size}`;
}

export async function captureGitBaseline(
  cwd: string,
): Promise<GitBaseline | null> {
  if (!(await isGitRepository(cwd))) return null;
  const { stdout } = await runGit(cwd, [
    'status',
    '--porcelain=v1',
    '-z',
    '-uall',
  ]);
  const files = parsePorcelainZ(stdout);
  const baseline: GitBaseline = new Map();
  await Promise.all(
    files.map(async (entry) => {
      baseline.set(entry.path, await fingerprintFile(cwd, entry));
    }),
  );
  return baseline;
}

export async function getGitStatus(
  cwd: string,
  turnBaseline?: GitBaseline | null,
): Promise<GitStatusResult> {
  if (!(await isGitRepository(cwd))) {
    return {
      isGitRepo: false,
      branch: null,
      turnChanges: [],
      workspaceChanges: [],
    };
  }
  const [branch, statusOutput] = await Promise.all([
    getCurrentBranch(cwd),
    runGit(cwd, ['status', '--porcelain=v1', '-z', '-uall']),
  ]);
  const files = parsePorcelainZ(statusOutput.stdout);
  if (!turnBaseline) {
    return {
      isGitRepo: true,
      branch,
      turnChanges: [],
      workspaceChanges: files,
    };
  }

  const turnChanges: GitChangedFile[] = [];
  const workspaceChanges: GitChangedFile[] = [];
  for (const entry of files) {
    const prev = turnBaseline.get(entry.path);
    const current = await fingerprintFile(cwd, entry);
    if (prev !== current) {
      turnChanges.push(entry);
    } else {
      workspaceChanges.push(entry);
    }
  }
  return {
    isGitRepo: true,
    branch,
    turnChanges,
    workspaceChanges,
  };
}

function assertRelativeWorkspacePath(cwd: string, relPath: string): string {
  const trimmed = relPath.trim();
  if (!trimmed) {
    throw new ServiceError(400, 'invalid_path', '文件路径不能为空');
  }
  const resolved = resolve(cwd, trimmed);
  const rel = relative(cwd, resolved);
  if (!rel || rel.startsWith('..') || isAbsolute(rel)) {
    throw new ServiceError(
      403,
      'path_out_of_bounds',
      '禁止访问工作区之外的路径',
    );
  }
  return rel.split('\\').join('/');
}

function countDiffLines(diffText: string): {
  additions: number;
  deletions: number;
} {
  let additions = 0;
  let deletions = 0;
  for (const line of diffText.split('\n')) {
    if (line.startsWith('+') && !line.startsWith('+++')) additions += 1;
    else if (line.startsWith('-') && !line.startsWith('---')) deletions += 1;
  }
  return { additions, deletions };
}

export async function getGitDiff(
  cwd: string,
  relPath: string,
  staged = false,
): Promise<GitDiffResult> {
  if (!(await isGitRepository(cwd))) {
    throw new ServiceError(400, 'not_git_repo', '当前工作区不是 Git 仓库');
  }
  const safeRel = assertRelativeWorkspacePath(cwd, relPath);
  const args = staged
    ? ['diff', '--no-color', '--cached', '--', safeRel]
    : ['diff', '--no-color', '--', safeRel];
  const { stdout } = await runGit(cwd, args);
  if (stdout.trim()) {
    const counts = countDiffLines(stdout);
    return {
      path: safeRel,
      diff: stdout,
      additions: counts.additions,
      deletions: counts.deletions,
      truncated: false,
    };
  }

  const untrackedCheck = await runGit(cwd, [
    'ls-files',
    '--others',
    '--exclude-standard',
    '--',
    safeRel,
  ]);
  if (!untrackedCheck.stdout.trim()) {
    return {
      path: safeRel,
      diff: '',
      additions: 0,
      deletions: 0,
      truncated: false,
    };
  }

  const raw = await readFile(resolve(cwd, safeRel));
  if (raw.subarray(0, 4096).includes(0)) {
    return {
      path: safeRel,
      diff: '二进制文件变更，不支持文本差异预览。',
      additions: 0,
      deletions: 0,
      truncated: false,
    };
  }
  const truncated = raw.length > MAX_UNTRACKED_DIFF_BYTES;
  const slice = raw.subarray(0, MAX_UNTRACKED_DIFF_BYTES).toString('utf8');
  const lines = slice.split('\n');
  const diffLines = [
    `--- /dev/null`,
    `+++ b/${safeRel}`,
    `@@ -0,0 +1,${lines.length} @@`,
    ...lines.map((line) => `+${line}`),
  ];
  return {
    path: safeRel,
    diff: diffLines.join('\n'),
    additions: lines.length,
    deletions: 0,
    truncated,
  };
}
