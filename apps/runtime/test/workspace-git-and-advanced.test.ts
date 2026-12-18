import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdir, readdir, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import { createTestRuntime } from './helpers.js';

const timeout = { timeout: 25_000 };

async function createLocalGitRepo(dir: string): Promise<void> {
  await mkdir(dir, { recursive: true });
  execFileSync('git', ['init', '-b', 'main'], { cwd: dir });
  execFileSync('git', ['config', 'user.email', 'test@qingluan.local'], {
    cwd: dir,
  });
  execFileSync('git', ['config', 'user.name', 'Qingluan Test'], { cwd: dir });
  await writeFile(join(dir, 'README.md'), '# Demo Repo\n', 'utf8');
  execFileSync('git', ['add', '.'], { cwd: dir });
  execFileSync('git', ['commit', '-m', 'init'], { cwd: dir });
}

void test(
  'workspace git clone and git worktree persist source metadata and guard non-empty target dirs',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    const originRepo = join(rt.root, 'origin-repo');
    await createLocalGitRepo(originRepo);

    const clonedTarget = join(rt.root, 'cloned-ws');
    const cloned = await rt.api<{
      workspace: {
        id: string;
        name: string;
        path: string;
        sourceType: string;
        gitUrl: string | null;
        gitBranch: string | null;
      };
    }>('/api/workspaces/git/clone', {
      method: 'POST',
      body: JSON.stringify({
        repoUrl: originRepo,
        targetDir: clonedTarget,
        name: '克隆工作区',
        depth: 1,
      }),
    });
    assert.equal(cloned.status, 201);
    assert.equal(cloned.body.workspace.sourceType, 'git_clone');
    assert.equal(cloned.body.workspace.gitBranch, 'main');
    assert.equal(cloned.body.workspace.name, '克隆工作区');

    // Non-empty target directory rejected with 409
    const conflict = await rt.api('/api/workspaces/git/clone', {
      method: 'POST',
      body: JSON.stringify({
        repoUrl: originRepo,
        targetDir: clonedTarget,
      }),
    });
    assert.equal(conflict.status, 409);

    // Git worktree with new branch
    const wtTarget = join(rt.root, 'wt-feature');
    const wt = await rt.api<{
      workspace: {
        id: string;
        sourceType: string;
        gitBranch: string | null;
        gitParentPath: string | null;
      };
    }>('/api/workspaces/git/worktree', {
      method: 'POST',
      body: JSON.stringify({
        repoPath: originRepo,
        targetDir: wtTarget,
        branch: 'feat/demo-wt',
        createBranch: true,
        name: '分支工作树',
      }),
    });
    assert.equal(wt.status, 201);
    assert.equal(wt.body.workspace.sourceType, 'git_worktree');
    assert.equal(wt.body.workspace.gitBranch, 'feat/demo-wt');
    assert.equal(wt.body.workspace.gitParentPath, originRepo);

    const listed = await rt.api<{
      workspaces: Array<{ id: string; sourceType: string }>;
    }>('/api/workspaces');
    assert.equal(listed.body.workspaces.length, 2);
  },
);

void test(
  'CR-024 checks duplicate workspace path before running git clone or worktree',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    const originRepo = join(rt.root, 'origin-precheck');
    await createLocalGitRepo(originRepo);

    const existingEmptyDir = join(rt.root, 'registered-empty-ws');
    await mkdir(existingEmptyDir, { recursive: true });
    const reg = await rt.api<{ workspace: { id: string } }>('/api/workspaces', {
      method: 'POST',
      body: JSON.stringify({ name: '已注册空目录', path: existingEmptyDir }),
    });
    assert.equal(reg.status, 201);

    const dupClone = await rt.api<{ error: string; message: string }>(
      '/api/workspaces/git/clone',
      {
        method: 'POST',
        body: JSON.stringify({
          repoUrl: originRepo,
          targetDir: existingEmptyDir,
        }),
      },
    );
    assert.equal(dupClone.status, 409);
    assert.equal(dupClone.body.error, 'workspace_exists');
    assert.deepEqual(await readdir(existingEmptyDir), []);

    const dupWt = await rt.api<{ error: string; message: string }>(
      '/api/workspaces/git/worktree',
      {
        method: 'POST',
        body: JSON.stringify({
          repoPath: originRepo,
          targetDir: existingEmptyDir,
          branch: 'feat/must-not-create',
          createBranch: true,
        }),
      },
    );
    assert.equal(dupWt.status, 409);
    assert.equal(dupWt.body.error, 'workspace_exists');
    assert.deepEqual(await readdir(existingEmptyDir), []);
    const branches = execFileSync(
      'git',
      ['branch', '--list', 'feat/must-not-create'],
      {
        cwd: originRepo,
        encoding: 'utf8',
      },
    ).trim();
    assert.equal(branches, '');
  },
);

void test(
  'CR-025 rejects repoUrl with embedded credentials before git clone or persistence',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    const target = join(rt.root, 'cred-clone-target');
    for (const badUrl of [
      'https://alice:s3cr3t-token@example.com/org/repo.git',
      'https://ghp_secretTokenValue@github.com/org/repo.git',
      'http://user@example.com/org/repo.git',
      'user:password123@git.example.com:org/repo.git',
    ]) {
      const res = await rt.api<{ error: string; message: string }>(
        '/api/workspaces/git/clone',
        {
          method: 'POST',
          body: JSON.stringify({ repoUrl: badUrl, targetDir: target }),
        },
      );
      assert.equal(res.status, 400, `Expected 400 for ${badUrl}`);
      assert.equal(res.body.error, 'git_credentials_in_url');
      assert.doesNotMatch(res.body.message, /s3cr3t|ghp_|password123/);
    }
    const listed = await rt.api<{ workspaces: unknown[] }>('/api/workspaces');
    assert.equal(listed.body.workspaces.length, 0);
  },
);

void test(
  'advanced settings persist compaction, cache warming, transport, retry, and proxy configuration',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    const initial = await rt.api<{
      advanced: {
        compactionEnabled: boolean;
        cacheWarming: string;
        transport: string;
        retryMaxRetries: number;
      };
    }>('/api/settings/advanced');
    assert.equal(initial.status, 200);
    assert.equal(initial.body.advanced.compactionEnabled, true);
    assert.equal(initial.body.advanced.cacheWarming, 'off');

    const updated = await rt.api<{
      advanced: {
        compactionReserveTokens: number;
        cacheWarming: string;
        transport: string;
        retryMaxRetries: number;
        httpProxy: string;
      };
    }>('/api/settings/advanced', {
      method: 'PATCH',
      body: JSON.stringify({
        compactionReserveTokens: 24576,
        cacheWarming: 'streaming',
        transport: 'websocket',
        retryMaxRetries: 5,
        httpProxy: '',
      }),
    });
    assert.equal(updated.status, 200);
    assert.equal(updated.body.advanced.compactionReserveTokens, 24576);
    assert.equal(updated.body.advanced.cacheWarming, 'streaming');
    assert.equal(updated.body.advanced.transport, 'websocket');
    assert.equal(updated.body.advanced.retryMaxRetries, 5);
  },
);
