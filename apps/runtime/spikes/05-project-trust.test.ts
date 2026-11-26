import assert from 'node:assert/strict';
import { mkdir, mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';

import {
  DefaultResourceLoader,
  SettingsManager,
  ProjectTrustStore,
  hasTrustRequiringProjectResources,
} from '@earendil-works/pi-coding-agent';

test(
  'SP-05: project trust gates resource loading, not context files',
  { timeout: 20_000 },
  async (t) => {
    const root = await mkdtemp(join(tmpdir(), 'qingluan-trust-'));
    t.after(() => rm(root, { recursive: true, force: true }));
    const cwd = join(root, 'workspace');
    const agentDir = join(root, 'agent');
    const skillDir = join(cwd, '.pi', 'skills', 'fixture-trust');
    const extensionDir = join(cwd, '.pi', 'extensions');
    await mkdir(skillDir, { recursive: true });
    await mkdir(extensionDir, { recursive: true });
    await mkdir(agentDir);
    await writeFile(
      join(skillDir, 'SKILL.md'),
      '---\nname: fixture-trust\ndescription: Local test fixture\n---\nFixture skill.',
    );
    await writeFile(
      join(extensionDir, 'trust.ts'),
      'export default function(pi) { pi.registerCommand("fixture-trust", { description: "Fixture", handler: async () => {} }); }',
    );
    await writeFile(join(cwd, 'AGENTS.md'), 'Fixture context only.');
    assert.equal(hasTrustRequiringProjectResources(cwd), true);
    const store = new ProjectTrustStore(agentDir);
    assert.equal(store.get(cwd), null);
    store.set(cwd, false);
    assert.equal(new ProjectTrustStore(agentDir).get(cwd), false);
    const settings = SettingsManager.create(cwd, agentDir);
    const loader = new DefaultResourceLoader({
      cwd,
      agentDir,
      settingsManager: settings,
      noThemes: true,
      noPromptTemplates: true,
    });
    settings.setProjectTrusted(false);
    await loader.reload();
    assert.ok(
      !loader.getSkills().skills.some((s) => s.name === 'fixture-trust'),
    );
    assert.ok(
      !loader
        .getExtensions()
        .extensions.some((e) => e.path === join(extensionDir, 'trust.ts')),
    );
    assert.ok(
      loader
        .getAgentsFiles()
        .agentsFiles.some((f) => f.path === join(cwd, 'AGENTS.md')),
    );
    store.set(cwd, true);
    assert.equal(new ProjectTrustStore(agentDir).get(cwd), true);
    settings.setProjectTrusted(true);
    await loader.reload();
    assert.ok(
      loader.getSkills().skills.some((s) => s.name === 'fixture-trust'),
    );
    assert.ok(
      loader
        .getExtensions()
        .extensions.some((e) => e.path === join(extensionDir, 'trust.ts')),
    );
    store.set(cwd, null);
    assert.equal(new ProjectTrustStore(agentDir).get(cwd), null);
    settings.setProjectTrusted(false);
    await loader.reload();
    assert.ok(
      !loader.getSkills().skills.some((s) => s.name === 'fixture-trust'),
    );
    assert.ok(
      !loader
        .getExtensions()
        .extensions.some((e) => e.path === join(extensionDir, 'trust.ts')),
    );
    t.diagnostic(
      'Project skill and extension gated by trust; AGENTS.md still loaded; trust store persisted and revoked',
    );
  },
);
