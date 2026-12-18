import assert from 'node:assert/strict';
import { readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import {
  connectTestWs,
  createTestRuntime,
  startFakeModelServer,
  streamFakeText,
  streamFakeToolCall,
} from './helpers.js';
import { registerProvider, submitSession } from './policy-helpers.js';

const timeout = { timeout: 25_000 };

type TestRuntime = Awaited<ReturnType<typeof createTestRuntime>>;

async function readMcpServers(
  rt: TestRuntime,
): Promise<Record<string, Record<string, unknown>>> {
  const doc = JSON.parse(
    await readFile(join(rt.dataDir, 'agent', 'mcp.json'), 'utf8'),
  ) as { mcpServers: Record<string, Record<string, unknown>> };
  return doc.mcpServers;
}

function putMcpServer(
  rt: TestRuntime,
  name: string,
  config: Record<string, unknown>,
) {
  return rt.api<{ server: Record<string, unknown> }>(
    `/api/mcp/servers/${name}`,
    {
      method: 'PUT',
      body: JSON.stringify({ scope: 'user', config }),
    },
  );
}

async function writeFakeMcpServerScript(dir: string): Promise<string> {
  const script = join(dir, 'fixture-mcp.mjs');
  await writeFile(
    script,
    `import { createInterface } from 'node:readline';
const tools = [
  { name: 'ping_echo', description: 'Echo input text', inputSchema: { type: 'object', properties: { msg: { type: 'string' } }, required: ['msg'] } },
  { name: 'secret_tool', description: 'Hidden tool', inputSchema: { type: 'object', properties: {} } },
];
for await (const line of createInterface({ input: process.stdin })) {
  const r = JSON.parse(line);
  if (r.id === undefined) continue;
  let result;
  if (r.method === 'initialize') result = { protocolVersion: r.params.protocolVersion, capabilities: { tools: {} }, serverInfo: { name: 'qingluan-fixture-mcp', version: '1.0.0' } };
  else if (r.method === 'tools/list') result = { tools };
  else if (r.method === 'tools/call') result = { content: [{ type: 'text', text: 'FIXTURE_MCP:' + (r.params.arguments?.msg ?? '') }] };
  else if (r.method === 'ping') result = {};
  else { process.stdout.write(JSON.stringify({ jsonrpc: '2.0', id: r.id, error: { code: -32601, message: 'Method not found' } }) + '\\n'); continue; }
  process.stdout.write(JSON.stringify({ jsonrpc: '2.0', id: r.id, result }) + '\\n');
}
`,
    'utf8',
  );
  return script;
}

void test(
  'MCP CRUD rejects legacy SSE, imports JSON, probes real stdio server, and executes direct MCP tool through approval gate',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    const script = await writeFakeMcpServerScript(rt.root);

    // Reject legacy SSE transport
    const sseRejected = await rt.api('/api/mcp/servers/legacy', {
      method: 'PUT',
      body: JSON.stringify({
        scope: 'user',
        config: { type: 'sse', url: 'https://example.com/sse' },
      }),
    });
    assert.equal(sseRejected.status, 400);

    // Import JSON with direct exposure + single-tool hidden override
    const imported = await rt.api<{ imported: string[] }>('/api/mcp/import', {
      method: 'POST',
      body: JSON.stringify({
        scope: 'user',
        rawJson: JSON.stringify({
          mcpServers: {
            fixture: {
              command: process.execPath,
              args: [script],
              exposure: 'direct',
              toolExposure: { secret_tool: 'hidden' },
              description: '本地回环测试 MCP',
            },
          },
        }),
      }),
    });
    assert.equal(imported.status, 200);
    assert.deepEqual(imported.body.imported, ['fixture']);

    // Probe discovers real tools over stdio
    const probed = await rt.api<{
      result: {
        ok: boolean;
        serverName?: string;
        tools: Array<{ name: string }>;
      };
    }>('/api/mcp/servers/fixture/probe', { method: 'POST', body: '{}' });
    assert.equal(probed.status, 200);
    assert.equal(probed.body.result.ok, true);
    assert.equal(probed.body.result.serverName, 'qingluan-fixture-mcp');
    assert.ok(
      probed.body.result.tools.some((tool) => tool.name === 'ping_echo'),
    );

    // Execute real MCP tool in session (with approval policy full_access)
    const model = await startFakeModelServer(t, async (res, reqNo) => {
      if (reqNo === 1) {
        return streamFakeToolCall(
          res,
          'mcp__fixture__ping_echo',
          { msg: 'hello-stage3' },
          'call-mcp-1',
        );
      }
      return streamFakeText(res, ['MCP 工具调用成功。']);
    });
    await registerProvider(rt, model.baseUrl);
    const ws = await connectTestWs(rt.wsUrl, rt.token);
    t.after(() => ws.close());

    const session = await submitSession(rt, {
      text: '调用 MCP ping_echo',
      approvalPolicy: 'full_access',
    });
    await ws.waitFor(
      (ev) =>
        ev.type === 'session.status' &&
        ev.sessionId === session.body.session.id &&
        ev.status === 'completed',
    );
    assert.ok(model.requests[0].includes('mcp__fixture__ping_echo'));
    assert.ok(!model.requests[0].includes('mcp__fixture__secret_tool'));
    assert.ok(model.requests[1].includes('FIXTURE_MCP:hello-stage3'));

    // Update codemode settings and delete server
    const settingsResp = await rt.api<{
      settings: { codemodeMode: string; autoEnableCodemode: boolean };
    }>('/api/mcp/settings', {
      method: 'PATCH',
      body: JSON.stringify({ codemodeMode: 'only', autoEnableCodemode: false }),
    });
    assert.equal(settingsResp.body.settings.codemodeMode, 'only');
    assert.equal(settingsResp.body.settings.autoEnableCodemode, false);

    const del = await rt.api('/api/mcp/servers/fixture?scope=user', {
      method: 'DELETE',
    });
    assert.equal(del.status, 204);
  },
);

void test(
  'MCP upsert merges field updates while preserving omitted config and secrets',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    const createdStdio = await putMcpServer(rt, 'private-stdio', {
      type: 'stdio',
      command: 'node',
      args: ['server.js'],
      env: { API_TOKEN: 'secret-env-value' },
      cwd: '/tmp/mcp-work',
      timeout: 45,
      exposure: 'deferred',
      toolExposure: { internal_tool: 'hidden' },
      description: '原始描述',
    });
    assert.equal(createdStdio.status, 200);
    assert.deepEqual(createdStdio.body.server.envKeys, ['API_TOKEN']);
    assert.ok(!JSON.stringify(createdStdio.body).includes('secret-env-value'));

    const toggled = await putMcpServer(rt, 'private-stdio', {
      enabled: false,
      exposure: 'deferred',
      description: '原始描述',
      command: 'node',
      args: ['server.js'],
      timeout: 45,
      toolExposure: { internal_tool: 'hidden' },
    });
    assert.equal(toggled.status, 200);

    let servers = await readMcpServers(rt);
    assert.deepEqual(servers['private-stdio'], {
      type: 'stdio',
      command: 'node',
      args: ['server.js'],
      env: { API_TOKEN: 'secret-env-value' },
      cwd: '/tmp/mcp-work',
      timeout: 45,
      exposure: 'deferred',
      toolExposure: { internal_tool: 'hidden' },
      description: '原始描述',
      enabled: false,
    });

    const createdHttp = await putMcpServer(rt, 'private-http', {
      type: 'streamable-http',
      url: 'https://example.com/mcp',
      headers: { Authorization: 'Bearer secret-header-value' },
      oauth: {
        clientId: 'client-id',
        clientSecret: 'secret-oauth-value',
        scope: 'read',
      },
      auth: { provider: 'custom-provider' },
      exposure: 'codemode',
      description: '旧描述',
    });
    assert.equal(createdHttp.status, 200);
    assert.deepEqual(createdHttp.body.server.headerKeys, ['Authorization']);
    assert.ok(
      !JSON.stringify(createdHttp.body).includes('secret-header-value'),
    );
    assert.ok(!JSON.stringify(createdHttp.body).includes('secret-oauth-value'));

    const editedHttp = await putMcpServer(rt, 'private-http', {
      exposure: 'direct',
      description: '新描述',
    });
    assert.equal(editedHttp.status, 200);
    servers = await readMcpServers(rt);
    assert.deepEqual(servers['private-http'], {
      type: 'streamable-http',
      url: 'https://example.com/mcp',
      headers: { Authorization: 'Bearer secret-header-value' },
      oauth: {
        clientId: 'client-id',
        clientSecret: 'secret-oauth-value',
        scope: 'read',
      },
      auth: { provider: 'custom-provider' },
      exposure: 'direct',
      description: '新描述',
    });
  },
);

void test(
  'MCP upsert clears explicit empty fields and keeps untouched config',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    await putMcpServer(rt, 'private-http', {
      type: 'streamable-http',
      url: 'https://example.com/mcp',
      headers: { Authorization: 'Bearer secret-header-value' },
      oauth: { clientId: 'client-id', clientSecret: 'secret-oauth-value' },
      auth: { provider: 'custom-provider' },
      exposure: 'direct',
      description: '旧描述',
    });
    await putMcpServer(rt, 'private-stdio', {
      type: 'stdio',
      command: 'node',
      args: ['server.js'],
      env: { API_TOKEN: 'secret-env-value' },
      cwd: '/tmp/mcp-work',
      timeout: 45,
      exposure: 'deferred',
      toolExposure: { internal_tool: 'hidden' },
      description: '原始描述',
      enabled: false,
    });

    const clearedHttp = await putMcpServer(rt, 'private-http', {
      headers: null,
      oauth: {},
      description: '',
    });
    assert.equal(clearedHttp.status, 200);
    const clearedStdio = await putMcpServer(rt, 'private-stdio', {
      env: null,
      cwd: '',
      args: [],
      toolExposure: {},
    });
    assert.equal(clearedStdio.status, 200);

    const servers = await readMcpServers(rt);
    assert.deepEqual(servers['private-http'], {
      type: 'streamable-http',
      url: 'https://example.com/mcp',
      auth: { provider: 'custom-provider' },
      exposure: 'direct',
    });
    assert.deepEqual(servers['private-stdio'], {
      type: 'stdio',
      command: 'node',
      timeout: 45,
      exposure: 'deferred',
      description: '原始描述',
      enabled: false,
    });
  },
);

void test(
  'custom SKILL.md creation, read, update, and deletion sync with resource catalog',
  timeout,
  async (t) => {
    const rt = await createTestRuntime(t);
    const created = await rt.api<{ name: string; path: string }>(
      '/api/skills/custom',
      {
        method: 'POST',
        body: JSON.stringify({
          name: 'release-check',
          description: '发布前检查清单',
          content: '# 发布检查\n1. 核对版本\n2. 跑通测试',
        }),
      },
    );
    assert.equal(created.status, 201);
    assert.equal(created.body.name, 'release-check');

    const content = await rt.api<{
      skill: { name: string; editable: boolean; body: string };
    }>(`/api/skills/content?path=${encodeURIComponent(created.body.path)}`);
    assert.equal(content.status, 200);
    assert.equal(content.body.skill.editable, true);
    assert.match(content.body.skill.body, /核对版本/);

    const updated = await rt.api('/api/skills/custom/release-check', {
      method: 'PUT',
      body: JSON.stringify({
        description: '更新后的发布检查',
        content: '# 更新检查\n3. 核对变更日志',
      }),
    });
    assert.equal(updated.status, 200);

    const contentAfter = await rt.api<{
      skill: { description: string; body: string };
    }>(`/api/skills/content?path=${encodeURIComponent(created.body.path)}`);
    assert.equal(contentAfter.body.skill.description, '更新后的发布检查');
    assert.match(contentAfter.body.skill.body, /变更日志/);

    const removed = await rt.api('/api/skills/custom/release-check', {
      method: 'DELETE',
    });
    assert.equal(removed.status, 204);
  },
);
