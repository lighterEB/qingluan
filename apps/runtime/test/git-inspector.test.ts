import assert from 'node:assert/strict';
import {
  mkdir,
  mkdtemp,
  rm,
  symlink,
  unlink,
  writeFile,
} from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test, type TestContext } from 'node:test';

import { getGitDiff, getGitStatus } from '../src/git/git-service.js';
import { ServiceError } from '../src/settings/provider-service.js';
import { initGitRepo } from './policy-helpers.js';

async function createGitWorkspace(
  t: TestContext,
  initialFiles?: Record<string, string>,
): Promise<{
  root: string;
  workspace: string;
}> {
  const root = await mkdtemp(join(tmpdir(), 'qingluan-git-inspector-'));
  const workspace = join(root, 'workspace');
  await mkdir(workspace);
  t.after(async () => rm(root, { recursive: true, force: true }));
  await initGitRepo(workspace, initialFiles);
  return { root, workspace };
}

void test('Git changes from a nested workspace are limited to that directory', async (t) => {
  const { workspace } = await createGitWorkspace(t);
  const nested = join(workspace, 'nested');
  await mkdir(nested);
  await writeFile(join(workspace, 'outside-workspace.txt'), 'outer change\n');
  await writeFile(join(nested, 'inside.txt'), 'inner change\n');

  const status = await getGitStatus(nested);
  assert.deepEqual(
    status.workspaceChanges.map((entry) => entry.path),
    ['inside.txt'],
  );
  assert.ok(
    (await getGitDiff(nested, 'inside.txt')).diff.includes('+inner change'),
  );
});

void test('untracked Git diffs read workspace files with a size bound', async (t) => {
  const { workspace } = await createGitWorkspace(t);
  await writeFile(join(workspace, 'new.txt'), 'from workspace\n');

  const diff = await getGitDiff(workspace, 'new.txt');
  assert.equal(diff.path, 'new.txt');
  assert.ok(diff.diff.includes('+from workspace'));
  assert.equal(diff.truncated, false);

  await writeFile(
    join(workspace, 'large.txt'),
    `start\n${'x'.repeat(256 * 1024)}`,
  );
  const largeDiff = await getGitDiff(workspace, 'large.txt');
  assert.equal(largeDiff.truncated, true);
  assert.ok(Buffer.byteLength(largeDiff.diff) < 132 * 1024);
});

void test('untracked Git diffs count actual added lines, not the final separator', async (t) => {
  const { workspace } = await createGitWorkspace(t);
  for (const [file, content, added] of [
    ['line.txt', 'line\n', ['+line']],
    ['blank-line.txt', 'line\n\n', ['+line', '+']],
    ['no-newline.txt', 'line', ['+line']],
    ['newline-only.txt', '\n', ['+']],
    ['empty.txt', '', []],
  ] as const) {
    await writeFile(join(workspace, file), content);
    const diff = await getGitDiff(workspace, file);
    assert.equal(diff.additions, added.length, file);
    assert.equal(diff.deletions, 0);
    const body = diff.diff.split('\n').slice(2);
    assert.deepEqual(
      body,
      added.length === 0 ? [] : [`@@ -0,0 +1,${added.length} @@`, ...added],
      file,
    );
  }
});

void test('tracked Git diffs count hunk lines that start with plus or minus signs', async (t) => {
  const { workspace } = await createGitWorkspace(t, {
    'tracked.txt': '-- old content\n',
  });
  await writeFile(join(workspace, 'tracked.txt'), '++ actual content\n');
  const diff = await getGitDiff(workspace, 'tracked.txt');
  assert.ok(diff.diff.includes('\n--- old content\n'));
  assert.ok(diff.diff.includes('\n+++ actual content\n'));
  assert.equal(diff.additions, 1);
  assert.equal(diff.deletions, 1);
});

void test('untracked Git diffs reject symlinks outside the workspace', async (t) => {
  const { root, workspace } = await createGitWorkspace(t);
  const outsidePath = join(root, 'outside.txt');
  await writeFile(outsidePath, 'private content');
  await symlink(outsidePath, join(workspace, 'outside-link.txt'));

  await assert.rejects(
    getGitDiff(workspace, 'outside-link.txt'),
    (error: unknown) =>
      error instanceof ServiceError &&
      error.statusCode === 403 &&
      error.code === 'path_out_of_bounds',
  );
});

void test('untracked Git diffs reject non-file paths', async (t) => {
  const { workspace } = await createGitWorkspace(t);
  const directory = join(workspace, 'folder');
  await mkdir(directory);
  await writeFile(join(directory, 'child.txt'), 'child content');

  await assert.rejects(
    getGitDiff(workspace, 'folder'),
    (error: unknown) =>
      error instanceof ServiceError &&
      error.statusCode === 400 &&
      error.code === 'not_a_file',
  );
});

void test('tracked deleted paths keep their Git diff', async (t) => {
  const { workspace } = await createGitWorkspace(t);
  await unlink(join(workspace, 'tracked.txt'));

  const diff = await getGitDiff(workspace, 'tracked.txt');
  assert.ok(diff.diff.includes('--- a/tracked.txt'));
  assert.ok(diff.diff.includes('+++ /dev/null'));
  assert.ok(diff.diff.includes('-tracked content'));
  assert.equal(diff.truncated, false);
});

void test('staged Git diffs stay separate from untracked and worktree changes', async (t) => {
  const { execFile } = await import('node:child_process');
  const { promisify } = await import('node:util');
  const execFileAsync = promisify(execFile);
  const { workspace } = await createGitWorkspace(t, {
    'both.txt': 'base\n',
  });
  await writeFile(join(workspace, 'untracked.txt'), 'new file\n');
  const untrackedStaged = await getGitDiff(workspace, 'untracked.txt', true);
  assert.equal(untrackedStaged.diff, '');
  assert.equal(untrackedStaged.additions, 0);

  await writeFile(join(workspace, 'both.txt'), 'staged line\n');
  await execFileAsync('git', ['add', 'both.txt'], { cwd: workspace });
  await writeFile(join(workspace, 'both.txt'), 'worktree line\n');

  const status = await getGitStatus(workspace);
  const entry = status.workspaceChanges.find(
    (item) => item.path === 'both.txt',
  );
  assert.equal(entry?.indexStatus, 'M');
  assert.equal(entry?.workTreeStatus, 'M');
  assert.equal(entry?.staged, true);

  const stagedDiff = await getGitDiff(workspace, 'both.txt', true);
  assert.ok(stagedDiff.diff.includes('+staged line'));
  assert.ok(!stagedDiff.diff.includes('+worktree line'));

  const worktreeDiff = await getGitDiff(workspace, 'both.txt', false);
  assert.ok(worktreeDiff.diff.includes('+worktree line'));
  assert.ok(worktreeDiff.diff.includes('-staged line'));
});
