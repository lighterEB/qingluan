import assert from 'node:assert/strict';
import { mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';

import { createMcpExtension } from '@earendil-works/pi-coding-agent';
import type { ExtensionFactory } from '@earendil-works/pi-coding-agent';
import { openLocalModel, streamCompletion, streamTool } from './local-model.js';

test(
  'SP-09: MCP needs explicit SDK extension; real stdio discovery and tool invocation',
  { timeout: 30_000 },
  async (t) => {
    const root = await mkdtemp(join(tmpdir(), 'qingluan-mcp-'));
    t.after(() => rm(root, { recursive: true, force: true }));
    const script = join(root, 'server.mjs');
    await writeFile(
      script,
      `import {createInterface} from 'node:readline';
const tools = ['echo','hidden'].map(name=>({name,description:'Local fixture '+name,inputSchema:{type:'object',properties:{text:{type:'string'}},required:['text']}}));
for await (const line of createInterface({input:process.stdin})) {
  const r=JSON.parse(line);
  if (r.id === undefined) continue;
  let result;
  if(r.method==='initialize') result={protocolVersion:r.params.protocolVersion,capabilities:{tools:{}},serverInfo:{name:'qingluan-fixture',version:'1.0.0'}};
  else if(r.method==='tools/list') result={tools};
  else if(r.method==='tools/call') result={content:[{type:'text',text:'MCP_ECHO:'+r.params.arguments.text}]};
  else if(r.method==='ping') result={};
  else {process.stdout.write(JSON.stringify({jsonrpc:'2.0',id:r.id,error:{code:-32601,message:'Method not found'}})+'\\n');continue;}
  process.stdout.write(JSON.stringify({jsonrpc:'2.0',id:r.id,result})+'\\n');
}
`,
    );
    const registration: ExtensionFactory = (pi) => {
      pi.registerMcpServer('fixture', {
        command: process.execPath,
        args: [script],
        exposure: 'direct',
        toolExposure: { hidden: 'hidden' },
      });
    };
    const name = 'mcp__fixture__echo';
    const without = await openLocalModel(t, undefined, undefined, {
      tools: [name],
      resources: { extensionFactories: [registration] },
    });
    const bare = await without.openRuntime();
    await bare.session.bindExtensions({ mode: 'json' });
    assert.ok(!bare.session.getAllTools().some((tool) => tool.name === name));

    const observed: string[] = [];
    const hook: ExtensionFactory = (pi) => {
      pi.on('tool_call', (event) => {
        observed.push(event.toolName);
      });
    };
    const local = await openLocalModel(
      t,
      async (response, n) => {
        if (n === 1)
          streamTool(response, name, { text: 'actual stdio' }, 'mcp-call');
        else await streamCompletion(response);
      },
      undefined,
      {
        tools: [name],
        resources: {
          extensionFactories: [
            createMcpExtension({
              startupWaitMs: 5000,
              logPath: join(root, 'mcp.log'),
            }),
            registration,
            hook,
          ],
        },
      },
    );
    const host = await local.openRuntime();
    await host.session.bindExtensions({ mode: 'json' });
    await host.session.prompt('SP-09 call MCP fixture');
    assert.equal(local.requests.length, 2);
    assert.ok(local.requests[0].includes(name));
    assert.ok(!local.requests[0].includes('mcp__fixture__hidden'));
    assert.ok(local.requests[1].includes('MCP_ECHO:actual stdio'));
    assert.deepEqual(observed, [name]);
    await local.closeRuntime(host);
    t.diagnostic(
      'Without explicit MCP extension no tool registered; with it real stdio initialize/list/call, direct declaration, hidden exclusion and tool_call hook verified',
    );
  },
);
