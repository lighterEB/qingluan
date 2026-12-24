// Flutter 归档与 Runtime 没有构建依赖。只并行这两项，不让两个 Flutter 命令共用构建目录。
import { createHash } from 'node:crypto';
import { createReadStream } from 'node:fs';
import { appendFile, rm } from 'node:fs/promises';
import { join } from 'node:path';

async function run(command, cwd) {
  const child = Bun.spawn(command, {
    cwd,
    stdout: 'inherit',
    stderr: 'inherit',
  });
  const status = await child.exited;
  if (status !== 0 || child.signalCode) {
    throw new Error(
      `${command.slice(0, 3).join(' ')} failed: ${child.signalCode ?? status}`,
    );
  }
}

async function installFlutter() {
  const { FLUTTER_ARCHIVE, FLUTTER_SHA256, FLUTTER_REVISION, RUNNER_TEMP } =
    process.env;
  if (
    !FLUTTER_ARCHIVE ||
    !FLUTTER_SHA256 ||
    !FLUTTER_REVISION ||
    !RUNNER_TEMP ||
    !process.env.GITHUB_PATH
  ) {
    throw new Error('Missing Flutter SDK or runner configuration');
  }
  const archive = join(
    RUNNER_TEMP,
    FLUTTER_ARCHIVE.endsWith('.zip') ? 'flutter.zip' : 'flutter.tar.xz',
  );
  const sdk = join(RUNNER_TEMP, 'flutter');
  try {
    await timed('Flutter download', () =>
      run([
        'curl',
        '--fail',
        '--silent',
        '--show-error',
        '--location',
        '--retry',
        '3',
        '--output',
        archive,
        `https://storage.googleapis.com/flutter_infra_release/releases/${FLUTTER_ARCHIVE}`,
      ]),
    );
    const hash = createHash('sha256');
    for await (const chunk of createReadStream(archive)) hash.update(chunk);
    if (hash.digest('hex') !== FLUTTER_SHA256) {
      throw new Error('Flutter archive checksum mismatch');
    }
    await run(['tar', '-xf', archive, '-C', RUNNER_TEMP]);
  } finally {
    await rm(archive, { force: true });
  }
  const git = Bun.spawnSync(['git', '-C', sdk, 'rev-parse', 'HEAD']);
  if (!git.success || git.stdout.toString().trim() !== FLUTTER_REVISION) {
    throw new Error('Flutter revision mismatch');
  }
  await appendFile(process.env.GITHUB_PATH, join(sdk, 'bin') + '\n');
}

async function checkRuntime() {
  const cwd = 'apps/runtime';
  await run(
    [process.execPath, 'install', '--frozen-lockfile', '--ignore-scripts'],
    cwd,
  );
  if (process.platform === 'linux') {
    for (const task of ['format:check', 'lint', 'typecheck', 'check:spikes']) {
      await run([process.execPath, 'run', task], cwd);
    }
  }
  for (const task of ['build', 'test', 'test:spikes']) {
    await run([process.execPath, 'run', task], cwd);
  }
}

async function timed(name, action) {
  const started = performance.now();
  try {
    await action();
  } finally {
    console.log(
      `${name}: ${Math.round((performance.now() - started) / 1000)}s`,
    );
  }
}

const runner = process.env.RUNNER_ENVIRONMENT;
if (runner !== 'github-hosted' && runner !== 'self-hosted') {
  throw new Error('Unknown runner environment');
}
const tasks = [timed('Runtime checks', checkRuntime)];
if (runner === 'github-hosted') {
  tasks.push(timed('Flutter SDK total', installFlutter));
}
// 等待两个任务完全退出；任一失败都必须阻止后续构建。
const results = await Promise.allSettled(tasks);
for (const result of results) {
  if (result.status === 'rejected') {
    console.error(result.reason);
    process.exitCode = 1;
  }
}
