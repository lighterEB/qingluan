import assert from 'node:assert/strict';
import { readdir, readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import { createTestRuntime } from './helpers.js';

void test(
  'CR-032 serializes concurrent MCP server writes and replaces mcp.json atomically without leaving temp files',
  { timeout: 25_000 },
  async (t) => {
    const rt = await createTestRuntime(t);
    const names = Array.from({ length: 8 }, (_, idx) => `concurrent-${idx}`);

    // Fire 8 concurrent PUT upserts on the same user mcp.json
    const results = await Promise.all(
      names.map((name, idx) =>
        rt.api(`/api/mcp/servers/${name}`, {
          method: 'PUT',
          body: JSON.stringify({
            scope: 'user',
            config: {
              command: 'node',
              args: ['--flag', `value with spaces ${idx}`],
              description: `Server ${idx}`,
            },
          }),
        }),
      ),
    );
    for (const res of results) {
      assert.equal(res.status, 200);
    }

    // All 8 servers must survive with exact arg boundaries preserved
    const listed = await rt.api<{
      servers: Array<{ name: string; args: string[] }>;
    }>('/api/mcp/servers');
    assert.equal(listed.status, 200);
    for (let idx = 0; idx < names.length; idx += 1) {
      const server = listed.body.servers.find((s) => s.name === names[idx]);
      assert.ok(server, `expected server ${names[idx]} to be preserved`);
      assert.deepEqual(server.args, ['--flag', `value with spaces ${idx}`]);
    }

    // mcp.json is valid JSON and no leftover temp files remain
    const agentDir = join(rt.dataDir, 'agent');
    const raw = await readFile(join(agentDir, 'mcp.json'), 'utf8');
    const parsed = JSON.parse(raw) as { mcpServers: Record<string, unknown> };
    assert.equal(Object.keys(parsed.mcpServers).length, 8);
    const entries = await readdir(agentDir);
    assert.equal(entries.filter((f) => f.endsWith('.tmp')).length, 0);
  },
);
