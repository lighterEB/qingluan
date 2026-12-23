import assert from 'node:assert/strict';
import { once } from 'node:events';
import { createServer } from 'node:http';
import type { TestContext } from 'node:test';

import type { Runtime } from './smoke.js';

export async function directory(t: TestContext, id: string): Promise<string> {
  const server = createServer((_, res) => {
    res.writeHead(200, { 'content-type': 'application/json' });
    res.end(JSON.stringify({ data: [{ id }] }));
  });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(() => server[Symbol.asyncDispose]());
  const address = server.address();
  assert.ok(address && typeof address !== 'string');
  return `http://127.0.0.1:${address.port}`;
}

// 由独立 Node 进程发控制请求，避免 Bun 进程的代理变量干扰测试客户端。
export async function probeProxy(t: TestContext, rt: Runtime): Promise<void> {
  const local = await directory(t, 'direct');
  const proxy = await directory(t, 'proxy');
  async function setProxy(httpProxy: string) {
    const response = await rt.request('settings/advanced', 'PATCH', {
      httpProxy,
    });
    const body = await response.json();
    assert.equal(response.status, 200);
    assert.equal(body.advanced.httpProxy, httpProxy);
  }
  async function discover(baseUrl: string) {
    const body = await rt.api('providers/discover', 200, {
      baseUrl,
      directoryProtocol: 'openai',
    });
    return body.models[0].id;
  }
  const external = 'http://proxy-check.invalid/v1';
  assert.equal(await discover(external), 'inherited');
  await setProxy(await directory(t, 'first'));
  assert.equal(await discover(external), 'first');
  await setProxy(proxy);
  assert.equal(await discover(`${local}/v1`), 'direct');
  assert.equal(await discover(external), 'proxy');
  await setProxy('');
  assert.equal(await discover(external), 'inherited');
  assert.equal(await discover(`${local}/v1`), 'direct');
}
