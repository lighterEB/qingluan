import assert from 'node:assert/strict';
import { mkdir, mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';

import {
  DefaultPackageManager,
  DefaultResourceLoader,
  SettingsManager,
} from '@earendil-works/pi-coding-agent';
import { openLocalModel } from './local-model.js';

const timeout = { timeout: 20_000 };

test(
  'SP-08: local package registration, filters, removal and missing-source failure',
  timeout,
  async (t) => {
    const root = await mkdtemp(join(tmpdir(), 'qingluan-package-'));
    t.after(() => rm(root, { recursive: true, force: true }));
    const cwd = join(root, 'workspace');
    const agentDir = join(root, 'agent');
    const pkg = join(root, 'package');
    const skillDir = join(pkg, 'skills', 'fixture-package');
    const ext = join(pkg, 'extension.ts');
    const skill = join(skillDir, 'SKILL.md');
    await mkdir(cwd);
    await mkdir(agentDir);
    await mkdir(skillDir, { recursive: true });
    await writeFile(
      join(pkg, 'package.json'),
      JSON.stringify({
        name: 'qingluan-fixture-package',
        version: '1.0.0',
        pi: { extensions: ['./extension.ts'], skills: ['./skills'] },
      }),
    );
    await writeFile(
      ext,
      'export default function(pi) { pi.registerCommand("fixture-package", { description: "Fixture", handler: async () => {} }); }',
    );
    await writeFile(
      skill,
      '---\nname: fixture-package\ndescription: Local package fixture\n---\nPackage instructions.',
    );
    const settings = SettingsManager.create(cwd, agentDir);
    settings.setProjectTrusted(true);
    const packages = new DefaultPackageManager({
      cwd,
      agentDir,
      settingsManager: settings,
      commandOutput: 'capture',
    });
    await assert.rejects(
      packages.installAndPersist(join(root, 'missing'), { local: true }),
      /does not exist/,
    );
    assert.equal(packages.listConfiguredPackages().length, 0);
    await packages.installAndPersist(pkg, { local: true });
    await settings.flush();
    const reopened = SettingsManager.create(cwd, agentDir);
    reopened.setProjectTrusted(true);
    const reloadedPackages = new DefaultPackageManager({
      cwd,
      agentDir,
      settingsManager: reopened,
      commandOutput: 'capture',
    });
    const configured = reloadedPackages.listConfiguredPackages();
    assert.equal(configured.length, 1);
    assert.equal(configured[0].scope, 'project');
    assert.equal(configured[0].installedPath, pkg);
    const resolved = await reloadedPackages.resolve();
    assert.ok(
      resolved.extensions.some(
        (r) => r.path === ext && r.enabled && r.metadata.origin === 'package',
      ),
    );
    assert.ok(resolved.skills.some((r) => r.path === skill && r.enabled));
    const loader = new DefaultResourceLoader({
      cwd,
      agentDir,
      settingsManager: reopened,
      noThemes: true,
      noPromptTemplates: true,
    });
    await loader.reload();
    assert.ok(
      loader.getSkills().skills.some((s) => s.name === 'fixture-package'),
    );
    assert.ok(loader.getExtensions().extensions.some((e) => e.path === ext));
    reopened.setProjectPackages([{ source: configured[0].source, skills: [] }]);
    await reopened.flush();
    await loader.reload();
    assert.ok(
      !loader.getSkills().skills.some((s) => s.name === 'fixture-package'),
    );
    assert.ok(loader.getExtensions().extensions.some((e) => e.path === ext));
    assert.equal(
      await reloadedPackages.removeAndPersist(pkg, { local: true }),
      true,
    );
    await reopened.flush();
    await loader.reload();
    assert.equal(reloadedPackages.listConfiguredPackages().length, 0);
    assert.ok(!loader.getExtensions().extensions.some((e) => e.path === ext));
    assert.match(await readFile(skill, 'utf8'), /Package instructions/);
    t.diagnostic(
      'Native package register/persist/resolve/filter/remove; local source files preserved; missing source failed without configuration',
    );
  },
);

test(
  'SP-08: actual skill expansion, extension command and session reload',
  timeout,
  async (t) => {
    // 与 Pi 1.10.0 编译版的扩展加载策略一致，避免原生导入缓存同路径的旧命令。
    const previous = process.env.JITI_TRY_NATIVE;
    process.env.JITI_TRY_NATIVE = 'false';
    t.after(() => {
      if (previous === undefined) delete process.env.JITI_TRY_NATIVE;
      else process.env.JITI_TRY_NATIVE = previous;
    });
    const root = await mkdtemp(join(tmpdir(), 'qingluan-resources-'));
    t.after(() => rm(root, { recursive: true, force: true }));
    const skillDir = join(root, 'fixture-skill');
    const extension = join(root, 'commands.ts');
    await mkdir(skillDir);
    await writeFile(
      join(skillDir, 'SKILL.md'),
      '---\nname: fixture-skill\ndescription: Test skill\n---\nUNIQUE_SKILL_BODY.',
    );
    const marker = join(root, 'command-result');
    function commandSource(name: string) {
      return (
        'import {writeFile} from "node:fs/promises"; export default function(pi) { pi.registerCommand("' +
        name +
        '", {description:"Local fixture",handler: async () => {await writeFile(' +
        JSON.stringify(marker) +
        ',' +
        JSON.stringify(name) +
        ');}}); }'
      );
    }
    await writeFile(extension, commandSource('fixture-old'));
    const local = await openLocalModel(t, undefined, undefined, {
      resources: {
        additionalSkillPaths: [skillDir],
        additionalExtensionPaths: [extension],
      },
    });
    const runtime = await local.openRuntime();
    const { session } = runtime;
    await session.bindExtensions({ mode: 'json' });
    const id = session.sessionId;
    await session.prompt('/skill:fixture-skill user-argument');
    assert.ok(local.requests[0].includes('UNIQUE_SKILL_BODY'));
    assert.ok(local.requests[0].includes('user-argument'));
    await session.prompt('/fixture-old');
    assert.equal(await readFile(marker, 'utf8'), 'fixture-old');
    assert.equal(local.requests.length, 1);
    const oldRunner = session.extensionRunner;
    await writeFile(extension, commandSource('fixture-new'));
    await session.reload();
    assert.notEqual(session.extensionRunner, oldRunner);
    assert.equal(session.sessionId, id);
    assert.ok(
      !session.extensionRunner
        .getRegisteredCommands()
        .some((c) => c.name === 'fixture-old'),
    );
    assert.ok(
      session.extensionRunner
        .getRegisteredCommands()
        .some((c) => c.name === 'fixture-new'),
    );
    await session.prompt('/fixture-new');
    assert.equal(await readFile(marker, 'utf8'), 'fixture-new');
    assert.equal(local.requests.length, 1);
    t.diagnostic(
      'Skill expanded into real model request; extension command handled without model call; reload replaced runner, command changed, same session ID',
    );
  },
);
