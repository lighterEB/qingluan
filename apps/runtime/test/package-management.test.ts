import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { once } from 'node:events';
import { mkdir, readFile, stat, writeFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { dirname, join, resolve, relative, isAbsolute, sep } from 'node:path';
import { test, type TestContext } from 'node:test';

import type {
  ResourceCatalogDto,
  ResourceItemDto,
} from '../src/resources/resource-catalog.js';
import { createTestRuntime } from './helpers.js';

type Runtime = Awaited<ReturnType<typeof createTestRuntime>>;
const packageName = 'qingluan-package-fixture';

async function createPackage(
  root: string,
  names = ['package-alpha', 'package-beta'],
) {
  for (const name of names) {
    const dir = join(root, 'skills', name);
    await mkdir(dir, { recursive: true });
    await writeFile(
      join(dir, 'SKILL.md'),
      '---\nname: ' +
        name +
        '\ndescription: Fixture skill\n---\nFixture instructions.',
    );
  }
  await writeFile(
    join(root, 'package.json'),
    JSON.stringify({
      name: packageName,
      version: '1.0.0',
      pi: { skills: ['skills'], extensions: ['extensions'] },
    }),
  );
  await mkdir(join(root, 'extensions'), { recursive: true });
  await writeFile(
    join(root, 'extensions', 'fixture.ts'),
    'export default function() {}\n',
  );
  return root;
}

async function post(
  rt: Runtime,
  operation: string,
  body: object,
  expected = 200,
) {
  const result = await rt.api('/api/resources/' + operation, {
    method: 'POST',
    body: JSON.stringify(body),
  });
  assert.equal(result.status, expected, JSON.stringify(result.body));
  return result.body;
}

async function catalog(rt: Runtime, workspaceId?: string) {
  const result = await rt.api<{ resources: ResourceCatalogDto }>(
    '/api/resources' + (workspaceId ? '?workspaceId=' + workspaceId : ''),
  );
  assert.equal(result.status, 200, JSON.stringify(result.body));
  return result.body.resources;
}

async function toggle(
  rt: Runtime,
  item: ResourceItemDto,
  enabled: boolean,
  workspaceId?: string,
) {
  await post(rt, 'toggle', {
    kind: item.kind,
    source: item.source,
    path: item.path,
    scope: item.scope,
    enabled,
    workspaceId,
  });
}

async function assistant(rt: Runtime, name: string, skillIds: string[] | null) {
  const result = await rt.api<{
    assistant: { id: string; skillIds: string[] | null };
  }>('/api/assistants', {
    method: 'POST',
    body: JSON.stringify({ name, skillIds }),
  });
  assert.equal(result.status, 201);
  return result.body.assistant;
}

async function workspace(rt: Runtime, path: string) {
  const result = await rt.api<{ workspace: { id: string } }>(
    '/api/workspaces',
    {
      method: 'POST',
      body: JSON.stringify({ path }),
    },
  );
  assert.equal(result.status, 201);
  return result.body.workspace.id;
}

async function trust(rt: Runtime, id: string) {
  const result = await rt.api('/api/workspaces/' + id + '/trust', {
    method: 'PUT',
    body: JSON.stringify({ decision: 'trust' }),
  });
  assert.equal(result.status, 200);
}

async function skillCommands(rt: Runtime, assistantId: string) {
  const result = await rt.api<{
    commands: Array<{ command: string; source: string }>;
  }>('/api/commands?assistantId=' + assistantId);
  assert.equal(result.status, 200);
  return result.body.commands
    .filter((item) => item.source === 'skill')
    .map((item) => item.command);
}

void test(
  'local package filters, duplicate installation and removal preserve explicit empty selection',
  { timeout: 30000 },
  async (t) => {
    const rt = await createTestRuntime(t);
    const root = await createPackage(join(rt.root, 'local-package'));
    const other = await createPackage(join(rt.root, 'other-package'), [
      'other-skill',
    ]);
    await post(rt, 'install', { source: root, scope: 'user', local: true });
    await post(rt, 'install', { source: root, scope: 'user', local: true });
    await post(rt, 'install', { source: other, scope: 'user', local: true });
    const before = await catalog(rt);
    assert.equal(before.packages.length, 2);
    const alpha = before.skills.find((item) => item.name === 'package-alpha');
    const beta = before.skills.find((item) => item.name === 'package-beta');
    const ext = before.extensions.find(
      (item) => item.name === 'fixture.ts' && item.source === alpha?.source,
    );
    assert.ok(alpha && beta && ext);
    const pkg = before.packages.find((item) => item.source === alpha.source);
    assert.equal(pkg?.version, '1.0.0');
    const chosen = await assistant(rt, 'Only alpha', [alpha.id]);
    const all = await assistant(rt, 'All skills', null);
    const bound = await catalog(rt);
    assert.deepEqual(
      bound.packages.find((item) => item.source === alpha.source)
        ?.referencingAssistants,
      ['Only alpha'],
    );
    await toggle(rt, alpha, false);
    await toggle(rt, ext, false);
    const disabled = await catalog(rt);
    assert.equal(
      disabled.skills.find((item) => item.id === alpha.id)?.enabled,
      false,
    );
    assert.equal(
      disabled.skills.find((item) => item.id === beta.id)?.enabled,
      true,
    );
    assert.equal(
      disabled.extensions.find((item) => item.id === ext.id)?.enabled,
      false,
    );
    assert.deepEqual(await skillCommands(rt, chosen.id), []);
    await toggle(rt, alpha, true);
    await toggle(rt, ext, true);
    assert.deepEqual(await skillCommands(rt, chosen.id), [
      '/skill:package-alpha',
    ]);
    const enabled = await catalog(rt);
    assert.equal(
      enabled.extensions.find((item) => item.id === ext.id)?.enabled,
      true,
    );
    await post(rt, 'remove', { source: alpha.source, scope: 'user' });
    const remaining = await catalog(rt);
    assert.equal(remaining.packages.length, 1);
    assert.ok(await stat(join(root, 'skills', 'package-alpha', 'SKILL.md')));
    const assistants = await rt.api<{
      assistants: Array<{ id: string; skillIds: string[] | null }>;
    }>('/api/assistants');
    assert.deepEqual(
      assistants.body.assistants.find((item) => item.id === chosen.id)
        ?.skillIds,
      [],
    );
    assert.equal(
      assistants.body.assistants.find((item) => item.id === all.id)?.skillIds,
      null,
    );
    assert.deepEqual(await skillCommands(rt, chosen.id), []);
    assert.ok((await skillCommands(rt, all.id)).includes('/skill:other-skill'));
  },
);

void test(
  'project package mutations require explicit trusted workspace and isolate other workspace references',
  { timeout: 30000 },
  async (t) => {
    const rt = await createTestRuntime(t);
    const first = rt.workspaceDir;
    const second = join(rt.root, 'second-workspace');
    await mkdir(second);
    const firstId = await workspace(rt, first);
    const secondId = await workspace(rt, second);
    const firstPackage = await createPackage(join(first, 'pkg'));
    const secondPackage = await createPackage(join(second, 'pkg'));
    await post(
      rt,
      'install',
      { source: firstPackage, scope: 'workspace', local: true },
      400,
    );
    await post(
      rt,
      'install',
      {
        source: firstPackage,
        scope: 'workspace',
        workspaceId: firstId,
        local: true,
      },
      409,
    );
    await trust(rt, firstId);
    await trust(rt, secondId);
    await post(rt, 'install', {
      source: firstPackage,
      scope: 'workspace',
      workspaceId: firstId,
      local: true,
    });
    await post(rt, 'install', {
      source: secondPackage,
      scope: 'workspace',
      workspaceId: secondId,
      local: true,
    });
    const a = (await catalog(rt, firstId)).skills.find(
      (item) => item.name === 'package-alpha',
    );
    const b = (await catalog(rt, secondId)).skills.find(
      (item) => item.name === 'package-alpha',
    );
    assert.ok(a && b);
    assert.equal(a.source, b.source);
    assert.notEqual(a.id, b.id);
    const selected = await assistant(rt, 'Cross workspace', [a.id, b.id]);
    await toggle(rt, a, false, firstId);
    assert.equal(
      (await catalog(rt, firstId)).skills.find((item) => item.id === a.id)
        ?.enabled,
      false,
    );
    assert.equal(
      (await catalog(rt, secondId)).skills.find((item) => item.id === b.id)
        ?.enabled,
      true,
    );
    assert.equal((await catalog(rt)).packages.length, 0);
    await post(rt, 'remove', {
      source: a.source,
      scope: 'workspace',
      workspaceId: firstId,
    });
    const result = await rt.api<{
      assistants: Array<{ id: string; skillIds: string[] | null }>;
    }>('/api/assistants');
    assert.deepEqual(
      result.body.assistants.find((item) => item.id === selected.id)?.skillIds,
      [b.id],
    );
    assert.equal((await catalog(rt, secondId)).packages.length, 1);
    assert.ok(await stat(join(firstPackage, 'package.json')));
  },
);

function npmCli(): string {
  return (
    process.env.npm_execpath ??
    join(
      dirname(process.execPath),
      process.platform === 'win32'
        ? 'node_modules/npm/bin/npm-cli.js'
        : '../lib/node_modules/npm/bin/npm-cli.js',
    )
  );
}

async function localRegistry(
  t: TestContext,
  root: string,
  packageRoot: string,
) {
  const output = execFileSync(
    process.execPath,
    [
      npmCli(),
      'pack',
      '--ignore-scripts',
      '--json',
      '--pack-destination',
      root,
    ],
    {
      cwd: packageRoot,
      encoding: 'utf8',
    },
  );
  const packed = JSON.parse(output) as Array<{ filename: string }>;
  const archive = await readFile(join(root, packed[0].filename));
  const server = createServer((req, res) => {
    if (req.url === '/artifact.tgz') {
      res.writeHead(200, { 'Content-Type': 'application/octet-stream' });
      res.end(archive);
      return;
    }
    if (req.url === '/' + packageName) {
      const address = server.address();
      assert.ok(address && typeof address !== 'string');
      const manifest = {
        name: packageName,
        version: '1.0.0',
        dist: {
          tarball: 'http://127.0.0.1:' + address.port + '/artifact.tgz',
          shasum: createHash('sha1').update(archive).digest('hex'),
          integrity:
            'sha512-' + createHash('sha512').update(archive).digest('base64'),
        },
      };
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(
        JSON.stringify({
          name: packageName,
          'dist-tags': { latest: '1.0.0' },
          versions: { '1.0.0': manifest },
        }),
      );
      return;
    }
    res.writeHead(404);
    res.end();
  });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(() => {
    server.closeAllConnections();
    server.close();
  });
  const address = server.address();
  assert.ok(address && typeof address !== 'string');
  const config = {
    npm_config_registry: 'http://127.0.0.1:' + address.port + '/',
    npm_config_cache: join(root, 'npm-cache'),
    npm_config_fetch_retries: '0',
    npm_config_audit: 'false',
    npm_config_fund: 'false',
  };
  for (const [key, value] of Object.entries(config)) {
    const previous = process.env[key];
    process.env[key] = value;
    t.after(() => {
      if (previous === undefined) delete process.env[key];
      else process.env[key] = previous;
    });
  }
}

async function gitFixture(t: TestContext, root: string) {
  const git = (args: string[]) =>
    execFileSync('git', args, { cwd: root, stdio: 'pipe' });
  git(['init', '--quiet']);
  git(['add', '.']);
  git([
    '-c',
    'user.name=Fixture',
    '-c',
    'user.email=fixture@example.invalid',
    'commit',
    '--quiet',
    '-m',
    'version one',
  ]);
  git(['tag', 'v1']);
  const manifest = JSON.parse(
    await readFile(join(root, 'package.json'), 'utf8'),
  ) as { version: string };
  manifest.version = '2.0.0';
  await writeFile(join(root, 'package.json'), JSON.stringify(manifest));
  git(['add', 'package.json']);
  git([
    '-c',
    'user.name=Fixture',
    '-c',
    'user.email=fixture@example.invalid',
    'commit',
    '--quiet',
    '-m',
    'version two',
  ]);
  git(['update-server-info']);
  const gitDir = join(root, '.git');
  const prefix = '/fixtures/package.git/';
  const server = createServer(async (req, res) => {
    const url = (req.url ?? '').split('?')[0];
    if (!url.startsWith(prefix)) {
      res.writeHead(404);
      res.end();
      return;
    }
    const path = resolve(gitDir, url.slice(prefix.length));
    const rel = relative(gitDir, path);
    if (isAbsolute(rel) || rel === '..' || rel.startsWith('..' + sep)) {
      res.writeHead(404);
      res.end();
      return;
    }
    try {
      const data = await readFile(path);
      res.writeHead(200);
      res.end(data);
    } catch {
      res.writeHead(404);
      res.end();
    }
  });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(() => {
    server.closeAllConnections();
    server.close();
  });
  const address = server.address();
  assert.ok(address && typeof address !== 'string');
  return 'git:http://127.0.0.1:' + address.port + prefix.slice(0, -1) + '@v1';
}

void test(
  'native npm install and Git checkout honor exact version and tag, then uninstall',
  { timeout: 60000 },
  async (t) => {
    const rt = await createTestRuntime(t);
    const root = await createPackage(join(rt.root, 'remote-fixture'));
    await localRegistry(t, rt.root, root);
    const npmSource = 'npm:' + packageName + '@1.0.0';
    await post(rt, 'install', {
      source: npmSource,
      scope: 'user',
      local: false,
    });
    const npm = await catalog(rt);
    assert.equal(npm.packages[0].version, '1.0.0');
    assert.equal(npm.packages[0].source, npmSource);
    assert.ok(npm.skills.some((item) => item.name === 'package-alpha'));
    await post(rt, 'remove', { source: npmSource, scope: 'user' });
    const gitSource = await gitFixture(t, root);
    await post(rt, 'install', {
      source: gitSource,
      scope: 'user',
      local: false,
    });
    const git = await catalog(rt);
    assert.equal(git.packages[0].version, '1.0.0');
    assert.equal(git.packages[0].source, gitSource);
    assert.ok(git.skills.some((item) => item.name === 'package-alpha'));
    await post(rt, 'remove', { source: gitSource, scope: 'user' });
    assert.equal((await catalog(rt)).packages.length, 0);
  },
);
