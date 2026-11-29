import assert from 'node:assert/strict';
import { execFile } from 'node:child_process';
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
import { promisify } from 'node:util';

import { getGitDiff, getGitStatus } from '../src/git/git-service.js';
import { ServiceError } from '../src/settings/provider-service.js';

const execFileAsync = promisify(execFile);

async function createGitWorkspace(t: TestContext): Promise<{
  root: string;
  workspace: string;
}> {
  const root = await mkdtemp(join(tmpdir(), 'qingluan-git-inspector-'));
  const workspace = join(root, 'workspace');
  await mkdir(workspace);
  t.after(async () => rm(root, { recursive: true, force: true }));

  await execFileAsync('git', ['init', '-b', 'main'], { cwd: workspace });
  await execFileAsync('git', ['config', 'user.email', 'test@qingluan.local'], {
    cwd: workspace,
  });
  await execFileAsync('git', ['config', 'user.name', 'Qingluan Test'], {
    cwd: workspace,
  });
  await writeFile(join(workspace, 'tracked.txt'), 'tracked content\n');
  await execFileAsync('git', ['add', 'tracked.txt'], { cwd: workspace });
  await execFileAsync('git', ['commit', '-m', 'initial'], { cwd: workspace });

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
