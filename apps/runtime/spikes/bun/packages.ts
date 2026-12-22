import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { once } from 'node:events';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { join } from 'node:path';
import type { TestContext } from 'node:test';

import type { Runtime } from './smoke.js';

const name = 'qingluan-bun-skill';
const version = '1.0.0';

const dependency = 'qingluan-bun-helper';

// registry 同时提供扩展和运行时依赖，不依赖外部源或 npm pack。
export async function localRegistry(
  t: TestContext,
  cwd: string,
): Promise<string> {
  const pkg = join(cwd, name, 'package');
  const skill = join(pkg, 'skills', name);
  await mkdir(skill, { recursive: true });
  await writeFile(
    join(skill, 'SKILL.md'),
    `---\nname: ${name}\ndescription: Local test\n---\nTest`,
  );
  const helper = join(cwd, dependency, 'package');
  await mkdir(helper, { recursive: true });
  await writeFile(join(helper, 'index.js'), 'export const answer = 42;');
  await writeFile(
    join(pkg, 'fixture.ts'),
    `import { answer } from '${dependency}';
export default function () {
  if (answer !== 42) throw new Error('Missing dependency');
}`,
  );
  const manifests = [
    {
      name,
      version,
      dependencies: { [dependency]: version },
      pi: { skills: ['skills'], extensions: ['fixture.ts'] },
    },
    { name: dependency, version, type: 'module', main: 'index.js' },
  ];
  const archives = new Map<string, Buffer>();
  for (const manifest of manifests) {
    const root = join(cwd, manifest.name);
    await writeFile(
      join(root, 'package/package.json'),
      JSON.stringify(manifest),
    );
    archives.set(
      `/${manifest.name}.tgz`,
      execFileSync('/usr/bin/tar', ['-czf', '-', 'package'], { cwd: root }),
    );
  }
  const server = createServer((req, res) => {
    const archive = archives.get(req.url ?? '');
    if (archive) return res.end(archive);
    const manifest = manifests.find((item) => req.url === `/${item.name}`);
    if (!manifest) return res.writeHead(404).end();
    const path = `/${manifest.name}.tgz`;
    const bytes = archives.get(path);
    assert.ok(bytes);
    const integrity =
      'sha512-' + createHash('sha512').update(bytes).digest('base64');
    const dist = { tarball: `${url}${path}`, integrity };
    res.writeHead(200, { 'content-type': 'application/json' });
    res.end(
      JSON.stringify({
        name: manifest.name,
        'dist-tags': { latest: version },
        versions: { [version]: { ...manifest, dist } },
      }),
    );
  });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(() => server[Symbol.asyncDispose]());
  const address = server.address();
  assert.ok(address && typeof address !== 'string');
  const url = `http://127.0.0.1:${address.port}`;
  return url;
}

export async function probePackages(rt: Runtime, cwd: string): Promise<void> {
  const input = { source: `npm:${name}@${version}`, scope: 'user' };
  const settings = join(cwd, 'data/agent/settings.json');
  const installed = await rt.request('resources/install', 'POST', input);
  assert.equal(installed.status, 200, await installed.text());
  const { resources } = await rt.api('resources');
  assert.equal(resources.packages[0].version, version);
  assert.equal(resources.skills[0].name, name);
  assert.equal(resources.extensions[0]?.name, 'fixture.ts');
  assert.equal(
    resources.extensions[0].loaded,
    true,
    JSON.stringify(resources.diagnostics),
  );
  const stored = JSON.parse(await readFile(settings, 'utf8'));
  assert.equal(stored.npmCommand, undefined, '不应持久化测试包路径');
  await rt.api('resources/remove', 200, input);
  const remaining = (await rt.api('resources')).resources;
  assert.equal(remaining.packages.length, 0);
  assert.equal(remaining.skills.length, 0);
  assert.equal(remaining.extensions.length, 0);
}
