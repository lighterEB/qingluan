import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { mkdtemp, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { createInterface } from 'node:readline';
import { test } from 'node:test';

import { PI_SDK_VERSION } from '../src/config.js';
import { createTestRuntime } from './helpers.js';

const timeout = { timeout: 35_000 };
const readyTimeoutMs = 25_000;

void test('runtime reports the exact pinned and installed Pi SDK version', async () => {
  const manifest = JSON.parse(
    await readFile(join(process.cwd(), 'package.json'), 'utf8'),
  ) as { dependencies: Record<string, string> };
  const installed = JSON.parse(
    await readFile(
      join(
        process.cwd(),
        'node_modules/@earendil-works/pi-coding-agent/package.json',
      ),
      'utf8',
    ),
  ) as { version: string };
  assert.equal(
    manifest.dependencies['@earendil-works/pi-coding-agent'],
    '1.10.0',
  );
  assert.equal(installed.version, PI_SDK_VERSION);
  assert.equal(PI_SDK_VERSION, '1.10.0');
});

void test(
  'auth hook rejects missing/wrong tokens and foreign origins',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);

    const unauth = await fetch(`${rt.baseUrl}/api/health`);
    assert.equal(unauth.status, 401);

    const wrong = await fetch(`${rt.baseUrl}/api/health`, {
      headers: { authorization: 'Bearer wrong-token' },
    });
    assert.equal(wrong.status, 401);

    const foreignOrigin = await fetch(`${rt.baseUrl}/api/health`, {
      headers: {
        authorization: `Bearer ${rt.token}`,
        origin: 'https://evil.example.com',
      },
    });
    assert.equal(foreignOrigin.status, 403);

    const ok = await rt.api<{ status: string; piVersion: string }>(
      '/api/health',
    );
    assert.equal(ok.status, 200);
    assert.equal(ok.body.status, 'ok');
    assert.equal(ok.body.piVersion, PI_SDK_VERSION);
  },
);

void test(
  'runtime child process prints ready JSON and exits cleanly on shutdown',
  timeout,
  async (t) => {
    const dataDir = await mkdtemp(join(tmpdir(), 'qingluan-proc-'));
    const token = 'proc-secret-token-abcdef';
    const entry = join(process.cwd(), 'dist', 'main.js');
    const child = spawn(process.execPath, [entry], {
      env: {
        ...process.env,
        QINGLUAN_RUNTIME_TOKEN: token,
        QINGLUAN_DATA_DIR: dataDir,
        QINGLUAN_PORT: '0',
        QINGLUAN_LOG_LEVEL: 'error',
        // 不继承外部青鸾会话的受管管道标记，否则 stdin 忽略会触发提前退出。
        QINGLUAN_CLIENT_STDIN: '0',
      },
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    t.after(async () => {
      child.kill('SIGTERM');
      await rm(dataDir, { recursive: true, force: true });
    });

    const rl = createInterface({ input: child.stdout });
    const readyLine = await new Promise<string>((resolve, reject) => {
      const timer = setTimeout(
        () => reject(new Error('No ready line')),
        readyTimeoutMs,
      );
      rl.once('line', (line) => {
        clearTimeout(timer);
        resolve(line);
      });
    });
    rl.close();

    const ready = JSON.parse(readyLine) as {
      type: string;
      host: string;
      port: number;
      piVersion: string;
    };
    assert.equal(ready.type, 'ready');
    assert.equal(ready.host, '127.0.0.1');
    assert.ok(ready.port > 0);
    assert.equal(ready.piVersion, PI_SDK_VERSION);

    const diagRes = await fetch(
      `http://127.0.0.1:${ready.port}/api/diagnostics`,
      {
        headers: { authorization: `Bearer ${token}` },
      },
    );
    assert.equal(diagRes.status, 200);
    const diag = (await diagRes.json()) as {
      diagnostics: { connected: boolean; runMode: string; piVersion: string };
    };
    assert.equal(diag.diagnostics.connected, true);
    assert.equal(diag.diagnostics.runMode, 'local');
    assert.equal(diag.diagnostics.piVersion, PI_SDK_VERSION);

    const stopRes = await fetch(
      `http://127.0.0.1:${ready.port}/api/runtime/shutdown`,
      {
        method: 'POST',
        headers: { authorization: `Bearer ${token}` },
      },
    );
    assert.equal(stopRes.status, 202);

    const exitCode = await new Promise<number | null>((resolve) => {
      child.once('exit', (code) => resolve(code));
    });
    assert.equal(exitCode, 0);
  },
);

void test(
  'managed Runtime exits when its Client stdin pipe closes',
  timeout,
  async (t) => {
    const dataDir = await mkdtemp(join(tmpdir(), 'qingluan-client-pipe-'));
    const child = spawn(
      process.execPath,
      [join(process.cwd(), 'dist', 'main.js')],
      {
        env: {
          ...process.env,
          QINGLUAN_RUNTIME_TOKEN: 'test-client-pipe-token',
          QINGLUAN_CLIENT_STDIN: '1',
          QINGLUAN_DATA_DIR: dataDir,
          QINGLUAN_PORT: '0',
        },
        stdio: ['pipe', 'pipe', 'pipe'],
      },
    );
    const exit = once(child, 'exit');
    const lines = createInterface({ input: child.stdout });
    t.after(async () => {
      lines.close();
      child.kill();
      await exit;
      await rm(dataDir, { recursive: true, force: true });
    });

    const [line] = await once(lines, 'line', {
      signal: AbortSignal.timeout(readyTimeoutMs),
    });
    const ready = JSON.parse(String(line)) as { type: string };
    assert.equal(ready.type, 'ready');
    child.stdin.end();
    assert.deepEqual(await exit, [0, null]);
  },
);
