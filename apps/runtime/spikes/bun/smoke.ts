import assert from 'node:assert/strict';
import { execFileSync, spawn } from 'node:child_process';
import { randomBytes } from 'node:crypto';
import { once } from 'node:events';
import { mkdir, mkdtemp, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { createInterface } from 'node:readline';
import { test, type TestContext } from 'node:test';

import { APP_VERSION } from '../../src/app-version.js';
import { PI_SDK_VERSION } from '../../src/config.js';
import {
  connectTestWs,
  startFakeModelServer,
  streamFakeText,
  streamFakeToolCall,
} from '../../test/helpers.js';
import { localRegistry, probePackages } from './packages.js';
import { directory, probeProxy } from './proxy.js';
import { prepareTools, verifyTools } from './tools.js';

const executable = resolve(
  process.env.QINGLUAN_RUNTIME_PATH ?? 'dist/qingluan-runtime',
);
const timeoutMs = 30_000;

async function launch(cwd: string, extraEnv: NodeJS.ProcessEnv = {}) {
  const token = randomBytes(32).toString('hex');
  const env = {
    HOME: cwd,
    ...extraEnv,
    PATH: '/usr/bin:/bin',
    QINGLUAN_CLIENT_STDIN: '1',
    QINGLUAN_DATA_DIR: join(cwd, 'data'),
    QINGLUAN_APP_VERSION: APP_VERSION,
    QINGLUAN_RUNTIME_TOKEN: token,
    QINGLUAN_LOG_LEVEL: 'warn',
  };
  const start = performance.now();
  const child = spawn(executable, [], {
    cwd,
    env,
    stdio: ['pipe', 'pipe', 'inherit'],
    timeout: timeoutMs,
    killSignal: 'SIGKILL',
  });
  const exited = once(child, 'close');
  try {
    const lines = createInterface({ input: child.stdout });
    const first = await lines[Symbol.asyncIterator]().next();
    const readyMs = Math.round(performance.now() - start);
    assert.ok(!first.done, 'Runtime 未输出 ready');
    const ready = JSON.parse(first.value);
    assert.equal(ready.type, 'ready');
    assert.equal(ready.pid, child.pid);
    assert.equal(ready.host, '127.0.0.1');
    assert.equal(ready.version, APP_VERSION);
    assert.equal(ready.piVersion, PI_SDK_VERSION);
    const host = `127.0.0.1:${ready.port}`;
    async function request(path: string, method: string, payload?: object) {
      return fetch(`http://${host}/api/${path}`, {
        method,
        headers: {
          authorization: `Bearer ${token}`,
          ...(payload && { 'content-type': 'application/json' }),
        },
        body: JSON.stringify(payload),
        signal: AbortSignal.timeout(timeoutMs),
      });
    }
    async function api(path: string, status = 200, payload?: object) {
      const response = await request(path, payload ? 'POST' : 'GET', payload);
      const body = await response.json();
      assert.equal(response.status, status, `${path}: ${response.status}`);
      return body;
    }
    const ws = await connectTestWs(`ws://${host}/ws`, token);
    await ws.waitFor((e) => e.type === 'runtime.ready');
    const [workspaces, sessions] = await Promise.all([
      api('workspaces'),
      api('sessions'),
    ]);
    assert.ok(
      Array.isArray(workspaces.workspaces) && Array.isArray(sessions.sessions),
    );
    const listsMs = Math.round(performance.now() - start);
    const rssKiB = Number(
      execFileSync('/bin/ps', ['-o', 'rss=', '-p', String(child.pid)]),
    );
    assert.ok(rssKiB > 0);
    return { request, api, ws, child, exited, readyMs, listsMs, rssKiB };
  } catch (error) {
    child.kill('SIGKILL');
    await exited;
    throw error;
  }
}

export type Runtime = Awaited<ReturnType<typeof launch>>;

async function chat(
  t: TestContext,
  rt: Runtime,
  cwd: string,
  checkTools: boolean,
): Promise<string> {
  const workspace = join(cwd, 'workspace');
  await mkdir(workspace);
  const model = await startFakeModelServer(t, (response, n) => {
    if (n !== 1) return streamFakeText(response);
    if (checkTools) {
      const code =
        'return await tools.mcp__fixture__echo({message:String(6*7)})';
      return streamFakeToolCall(response, 'codemode', { code }, 'code-1');
    }
    streamFakeToolCall(
      response,
      'write',
      { path: 'ok.txt', content: 'ok' },
      'write-1',
    );
  });
  await rt.api('providers', 201, {
    id: 'fake-provider',
    name: 'Local',
    api: 'openai-completions',
    baseUrl: model.baseUrl,
    apiKey: 'fixture',
    models: [
      {
        id: 'fake-text',
        name: 'Local',
        reasoning: false,
        contextWindow: 8192,
        maxTokens: 256,
      },
    ],
  });
  const created = await rt.api('workspaces', 201, { path: workspace });
  const submitted = await rt.api('sessions/submit', 201, {
    text: checkTools ? '调用本地 MCP 工具' : '写入测试文件',
    workspaceId: created.workspace.id,
    approvalPolicy: checkTools ? 'full_access' : 'always',
    modelProvider: 'fake-provider',
    modelId: 'fake-text',
  });
  const id: string = submitted.session.id;
  if (!checkTools) {
    const event = await rt.ws.waitFor(
      (e) =>
        e.type === 'approval.requested' ||
        (e.type === 'session.status' && e.status === 'failed'),
    );
    assert.equal(event.type, 'approval.requested');
    assert.equal(event.approval.sessionId, id);
    assert.equal(event.approval.toolCallId, 'write-1');
    await rt.api(`sessions/${id}/approvals/${event.approval.approvalId}`, 200, {
      decision: 'allow',
    });
  }
  await rt.ws.waitFor(
    (e) =>
      e.type === 'session.status' &&
      e.sessionId === id &&
      e.status === 'completed',
  );
  assert.ok(
    rt.ws.events.some(
      (e) =>
        e.type === 'message.delta' &&
        e.kind === 'text' &&
        e.delta.includes('青鸾'),
    ),
  );
  if (!checkTools)
    assert.equal(await readFile(join(workspace, 'ok.txt'), 'utf8'), 'ok');
  return id;
}

async function prepare(
  t: TestContext,
  cwd: string,
  mode: string,
): Promise<NodeJS.ProcessEnv> {
  if (mode === 'tools') {
    await prepareTools(cwd, [executable, '--package-manager', 'bun']);
    return { QL_CHECK_WORKER: '1' };
  }
  if (mode === 'proxy') {
    const inherited = await directory(t, 'inherited');
    return {
      HTTP_PROXY: inherited,
      HTTPS_PROXY: inherited,
      no_proxy: 'example.invalid',
    };
  }
  if (mode === 'packages') {
    const registry = await localRegistry(t, cwd);
    return { BUN_CONFIG_REGISTRY: registry, npm_config_registry: registry };
  }
  return {};
}

async function shutdown(rt: Runtime, usePipe: boolean): Promise<void> {
  rt.ws.close();
  if (usePipe) rt.child.stdin.end();
  else await rt.api('runtime/shutdown', 202, {});
  assert.deepEqual(await rt.exited, [0, null]);
}

for (const mode of ['startup', 'proxy', 'tools', 'packages']) {
  await test(`compiled ${mode}`, async (t) => {
    const cwd = await mkdtemp(join(tmpdir(), 'qingluan smoke '));
    try {
      const env = await prepare(t, cwd, mode);
      const rt = await launch(cwd, env);
      let id: string | undefined;
      try {
        t.diagnostic(
          JSON.stringify({
            mode,
            readyMs: rt.readyMs,
            listsMs: rt.listsMs,
            rssKiB: rt.rssKiB,
          }),
        );
        if (mode === 'proxy') await probeProxy(t, rt);
        else if (mode === 'packages') await probePackages(rt, cwd);
        else if (mode === 'tools') {
          await chat(t, rt, cwd, true);
          await verifyTools(rt, cwd);
        } else id = await chat(t, rt, cwd, false);
      } finally {
        await shutdown(rt, mode !== 'startup');
      }
      if (!id) return;
      const restored = await launch(cwd);
      try {
        const detail = await restored.api(`sessions/${id}`);
        assert.equal(detail.session.id, id);
        assert.equal(detail.messages.at(-1).text, '你好，青鸾。');
      } finally {
        await shutdown(restored, true);
      }
    } finally {
      await rm(cwd, { recursive: true, force: true });
    }
  });
}
