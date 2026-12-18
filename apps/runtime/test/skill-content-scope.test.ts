import assert from 'node:assert/strict';
import { mkdir, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import { createTestRuntime } from './helpers.js';

void test(
  'CR-050 loads trusted workspace skill content with workspaceId and enforces editable boundary',
  { timeout: 25_000 },
  async (t) => {
    const rt = await createTestRuntime(t);
    const wsRes = await rt.api<{ workspace: { id: string } }>(
      '/api/workspaces',
      {
        method: 'POST',
        body: JSON.stringify({ path: rt.workspaceDir, name: 'skill-ws' }),
      },
    );
    assert.equal(wsRes.status, 201);
    const workspaceId = wsRes.body.workspace.id;

    const projectSkillDir = join(
      rt.workspaceDir,
      '.pi',
      'skills',
      'ws-deploy-guide',
    );
    await mkdir(projectSkillDir, { recursive: true });
    const projectSkillPath = join(projectSkillDir, 'SKILL.md');
    await writeFile(
      projectSkillPath,
      '---\nname: ws-deploy-guide\ndescription: Workspace deploy guide\n---\n\n# Workspace Real Body\nRun smoke checks first.\n',
      'utf8',
    );

    // Untrusted workspace cannot read project skill content
    const untrusted = await rt.api(
      `/api/skills/content?path=${encodeURIComponent(projectSkillPath)}&workspaceId=${encodeURIComponent(workspaceId)}`,
    );
    assert.equal(untrusted.status, 404);

    // Trust workspace
    const trustRes = await rt.api(`/api/workspaces/${workspaceId}/trust`, {
      method: 'PUT',
      body: JSON.stringify({ decision: 'trust' }),
    });
    assert.equal(trustRes.status, 200);

    // Without workspaceId still 404 (not leaked into free-chat scope)
    const missingWs = await rt.api(
      `/api/skills/content?path=${encodeURIComponent(projectSkillPath)}`,
    );
    assert.equal(missingWs.status, 404);

    // With workspaceId returns real body and editable=false
    const wsContent = await rt.api<{
      skill: { name: string; body: string; editable: boolean; scope: string };
    }>(
      `/api/skills/content?path=${encodeURIComponent(projectSkillPath)}&workspaceId=${encodeURIComponent(workspaceId)}`,
    );
    assert.equal(wsContent.status, 200);
    assert.equal(wsContent.body.skill.name, 'ws-deploy-guide');
    assert.equal(wsContent.body.skill.editable, false);
    assert.ok(wsContent.body.skill.body.includes('Run smoke checks first.'));

    // User custom skill created through API is editable=true
    const created = await rt.api<{ path: string }>('/api/skills/custom', {
      method: 'POST',
      body: JSON.stringify({
        name: 'user-check',
        description: 'User custom skill',
        content: '# User Body\nVerify output.',
      }),
    });
    assert.equal(created.status, 201);
    const userContent = await rt.api<{
      skill: { body: string; editable: boolean };
    }>(`/api/skills/content?path=${encodeURIComponent(created.body.path)}`);
    assert.equal(userContent.status, 200);
    assert.equal(userContent.body.skill.editable, true);
    assert.ok(userContent.body.skill.body.includes('Verify output.'));
  },
);
