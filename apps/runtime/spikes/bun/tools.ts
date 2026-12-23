import assert from 'node:assert/strict';
import { copyFile, mkdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';

import type { Runtime } from './smoke.js';

// 独立的本地 stdio 服务。Bun 是此测试服务的解释器，不是 Runtime 的隐式依赖。
const mcp = `import { createInterface } from 'node:readline';
for await (const line of createInterface({input: process.stdin})) {
  const { id, method, params } = JSON.parse(line);
  if (id === undefined) continue;
  let result;
  if (method === 'initialize') result = {protocolVersion: params.protocolVersion, capabilities:{tools:{}}, serverInfo:{name:'fixture',version:'1'}};
  else if (method === 'tools/list') result = {tools:[{name:'echo',description:'Echo text',inputSchema:{type:'object',properties:{message:{type:'string'}}}}]};
  else if (method === 'tools/call') result = {content:[{type:'text',text:'MCP_RESULT:'+params.arguments.message}]};
  else result = {};
  console.log(JSON.stringify({jsonrpc:'2.0',id,result}));
}`;

const extension = `import { resizeImage } from '@earendil-works/pi-coding-agent';
import { readFile, writeFile } from 'node:fs/promises';
import { Worker } from 'node:worker_threads';
import { once } from 'node:events';
export default function(pi) {
  pi.on('tool_call', async (event) => {
    if (event.toolName !== 'codemode') return;
    const bytes = await readFile('icon.png');
    const options = {maxWidth:32,maxHeight:32};
    const result = await resizeImage(bytes,'image/png',options);
    await writeFile('image.json', JSON.stringify([result?.originalWidth, result?.width, result?.height]));
    if (process.env.QL_CHECK_WORKER) {
      const worker = new Worker('./src/utils/image-resize-worker.ts');
      try {
        worker.postMessage({inputBytes:bytes,mimeType:'image/png',options});
        const [reply] = await once(worker,'message');
        await writeFile('worker.json',JSON.stringify([reply.type,reply.result?.width,reply.result?.height]));
      } catch (error) {
        await writeFile('worker.json',JSON.stringify(String(error)));
      } finally { await worker.terminate(); }
    }
  });
}`;

export async function prepareTools(
  cwd: string,
  command: string[],
): Promise<void> {
  const dir = join(cwd, 'data/agent/extensions');
  await mkdir(dir, { recursive: true });
  await copyFile('../../assets/icons/app-icon-256.png', join(cwd, 'icon.png'));
  await writeFile(join(dir, 'resize.ts'), extension);
  await writeFile(join(cwd, 'fixture.mjs'), mcp);
  const fixture = {
    command: command[0],
    args: [...command.slice(1), join(cwd, 'fixture.mjs')],
    exposure: 'codemode',
  };
  await writeFile(
    join(cwd, 'data/agent/mcp.json'),
    JSON.stringify({ mcpServers: { fixture } }),
  );
}

export async function verifyTools(rt: Runtime, cwd: string): Promise<void> {
  const done = rt.ws.events.find(
    (e) => e.type === 'tool.end' && e.toolCallId === 'code-1',
  );
  assert.ok(done && done.type === 'tool.end', '未收到 Codemode 结果');
  assert.equal(done.isError, false, done.output.slice(0, 400));
  assert.ok(done.output.includes('MCP_RESULT:42'), done.output.slice(0, 400));
  assert.deepEqual(
    JSON.parse(await readFile(join(cwd, 'image.json'), 'utf8')),
    [256, 32, 32],
  );
  assert.deepEqual(
    JSON.parse(await readFile(join(cwd, 'worker.json'), 'utf8')),
    ['pi:image-resize-response', 32, 32],
  );
}
