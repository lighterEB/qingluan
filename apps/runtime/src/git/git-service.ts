import { execFile } from 'node:child_process';
import { lstat, open, stat } from 'node:fs/promises';
import { isAbsolute, relative, resolve, sep } from 'node:path';
import { promisify } from 'node:util';

import { resolveSafeWorkspacePath } from '../files/file-service.js';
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
  return execFileAsync('git', ['--literal-pathspecs', ...args], {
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

async function listWorkspaceGitChanges(cwd: string): Promise<GitChangedFile[]> {
  const [offset, status] = await Promise.all([
    runGit(cwd, ['rev-parse', '--show-prefix']),
    runGit(cwd, ['status', '--porcelain=v1', '-z', '-uall', '--', '.']),
  ]);
  const prefix = offset.stdout.replace(/\r?\n$/, '');
  const entries = parsePorcelainZ(status.stdout);
  if (prefix === '') return entries;
  return entries
    .filter((entry) => entry.path.startsWith(prefix))
    .map((entry) => ({ ...entry, path: entry.path.slice(prefix.length) }));
}

async function fingerprintFile(
  cwd: string,
  entry: GitChangedFile,
): Promise<string> {
  const fullPath = resolve(cwd, entry.path);
  const info = await lstat(fullPath).catch(() => null);
  const mtime = info ? String(info.mtimeMs) : 'missing';
  const size = info ? String(info.size) : '0';
  return `${entry.indexStatus}${entry.workTreeStatus}:${mtime}:${size}`;
}

async function readUntrackedFile(
  cwd: string,
  relPath: string,
): Promise<{ content: string; truncated: boolean; isBinary: boolean }> {
  const safePath = await resolveSafeWorkspacePath(cwd, relPath);
  const info = await stat(safePath);
  if (!info.isFile()) {
    throw new ServiceError(400, 'not_a_file', '目标路径不是普通文件');
  }

  const handle = await open(safePath, 'r');
  try {
    const openedInfo = await handle.stat();
    if (!openedInfo.isFile()) {
      throw new ServiceError(400, 'not_a_file', '目标路径不是普通文件');
    }

    const buffer = Buffer.allocUnsafe(MAX_UNTRACKED_DIFF_BYTES + 1);
    let bytesRead = 0;
    while (bytesRead < buffer.length) {
      const result = await handle.read(
        buffer,
        bytesRead,
        buffer.length - bytesRead,
        bytesRead,
      );
      if (result.bytesRead === 0) break;
      bytesRead += result.bytesRead;
    }

    const contentBytes = Math.min(bytesRead, MAX_UNTRACKED_DIFF_BYTES);
    const content = buffer.subarray(0, contentBytes);
    return {
      content: content.toString('utf8'),
      truncated: (await handle.stat()).size > contentBytes,
      isBinary: content.subarray(0, 4096).includes(0),
    };
  } finally {
    await handle.close();
  }
}

export async function captureGitBaseline(
  cwd: string,
): Promise<GitBaseline | null> {
  if (!(await isGitRepository(cwd))) return null;
  const files = await listWorkspaceGitChanges(cwd);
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
  const [branch, files] = await Promise.all([
    getCurrentBranch(cwd),
    listWorkspaceGitChanges(cwd),
  ]);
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
  if (!relPath) {
    throw new ServiceError(400, 'invalid_path', '文件路径不能为空');
  }
  const resolved = resolve(cwd, relPath);
  const rel = relative(cwd, resolved);
  if (!rel || rel === '..' || rel.startsWith(`..${sep}`) || isAbsolute(rel)) {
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
  const args = [
    'diff',
    '--no-color',
    '--no-ext-diff',
    '--no-textconv',
    ...(staged ? ['--cached'] : []),
    '--',
    safeRel,
  ];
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

  const untrackedFile = await readUntrackedFile(cwd, safeRel);
  if (untrackedFile.isBinary) {
    return {
      path: safeRel,
      diff: '二进制文件变更，不支持文本差异预览。',
      additions: 0,
      deletions: 0,
      truncated: false,
    };
  }
  const lines = untrackedFile.content.split('\n');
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
    truncated: untrackedFile.truncated,
  };
}
