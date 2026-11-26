import assert from 'node:assert/strict';
import { mkdir, readFile, rename, writeFile } from 'node:fs/promises';
import { dirname, join } from 'node:path';
import { test } from 'node:test';

import { SessionManager } from '@earendil-works/pi-coding-agent';

import { openLocalModel } from './local-model.js';

const timeout = { timeout: 20_000 };

test(
  'SP-04: forkFrom creates a new cwd-bound session with full source tree',
  timeout,
  async (t) => {
    const local = await openLocalModel(t);
    const source = await local.openRuntime(
      SessionManager.create(local.cwd, local.sessionDir),
    );
    const file = source.session.sessionFile;
    assert.ok(file);
    const target = join(dirname(local.cwd), 'target-workspace');
    const targetSessions = join(dirname(local.sessionDir), 'target-sessions');
    await mkdir(target);
    const originalMarker = join(local.cwd, 'source.txt');
    const targetMarker = join(target, 'target.txt');
    await writeFile(originalMarker, 'source content');
    await writeFile(targetMarker, 'target content');
    await source.session.prompt('SP-04 transfer root');
    const rootLeaf = source.session.sessionManager.getLeafId();
    assert.ok(rootLeaf);
    await source.session.prompt('SP-04 prior branch');
    const priorLeaf = source.session.sessionManager.getLeafId();
    assert.ok(priorLeaf);
    await source.session.navigateTree(rootLeaf, { summarize: false });
    await source.session.prompt('SP-04 current branch');
    const sourceLeaf = source.session.sessionManager.getLeafId();
    assert.ok(sourceLeaf);
    await source.session.navigateTree(priorLeaf, { summarize: false });
    assert.equal(source.session.sessionManager.getLeafId(), priorLeaf);
    const original = await readFile(file, 'utf8');
    const manager = SessionManager.forkFrom(file, target, targetSessions);
    const copiedFile = manager.getSessionFile();
    assert.ok(copiedFile);
    assert.notEqual(manager.getSessionId(), source.session.sessionId);
    assert.notEqual(copiedFile, file);
    assert.equal(manager.getCwd(), target);
    assert.equal(manager.getHeader()?.cwd, target);
    assert.equal(manager.getHeader()?.parentSession, file);
    assert.deepEqual(
      manager.getEntries(),
      source.session.sessionManager.getEntries(),
    );
    assert.equal(
      manager.getLeafId(),
      sourceLeaf,
      'Full file fork opens at last appended entry, not unsaved navigation',
    );
    assert.ok(manager.getEntry(priorLeaf));
    const continued = await local.openRuntime(manager);
    assert.equal(continued.cwd, target);
    assert.equal(continued.session.sessionManager.getCwd(), target);
    await continued.session.prompt('SP-04 target continuation');
    assert.ok(local.requests[3].includes('transfer root'));
    assert.ok(local.requests[3].includes('current branch'));
    assert.ok(!local.requests[3].includes('prior branch'));
    assert.equal(SessionManager.open(copiedFile).getCwd(), target);
    assert.equal(await readFile(file, 'utf8'), original);
    assert.equal(await readFile(originalMarker, 'utf8'), 'source content');
    assert.equal(await readFile(targetMarker, 'utf8'), 'target content');
    t.diagnostic(
      'forkFrom copies all persisted branches with a new ID, target cwd and source parent; active leaf reopens at last appended entry; original file and both workspaces unchanged',
    );
  },
);

test(
  'SP-04: missing cwd rejects resume; explicit override is temporary, not migration',
  timeout,
  async (t) => {
    const local = await openLocalModel(t);
    const source = await local.openRuntime(
      SessionManager.create(local.cwd, local.sessionDir),
    );
    await source.session.prompt('SP-04 missing cwd history');
    const file = source.session.sessionFile;
    const id = source.session.sessionId;
    assert.ok(file);
    await local.closeRuntime(source);
    const original = await readFile(file, 'utf8');
    const replacement = join(dirname(local.cwd), 'replacement');
    await mkdir(replacement);
    await rename(local.cwd, join(dirname(local.cwd), 'workspace-renamed'));

    const host = await local.openRuntime(SessionManager.inMemory(replacement));
    const previous = host.session;
    await assert.rejects(host.switchSession(file), {
      name: 'MissingSessionCwdError',
    });
    assert.equal(host.session, previous);
    assert.equal(await readFile(file, 'utf8'), original);
    assert.deepEqual(
      await host.switchSession(file, { cwdOverride: replacement }),
      { cancelled: false },
    );
    assert.equal(host.session.sessionId, id);
    assert.equal(host.session.sessionFile, file);
    assert.equal(host.cwd, replacement);
    await host.session.prompt('SP-04 temporary continuation');
    assert.ok(local.requests[1].includes('missing cwd history'));
    const reopened = SessionManager.open(file);
    assert.equal(reopened.getSessionId(), id);
    assert.equal(reopened.getHeader()?.cwd, local.cwd);
    assert.equal(reopened.getCwd(), local.cwd);
    await assert.rejects(local.openRuntime(reopened), {
      name: 'MissingSessionCwdError',
    });
    const forked = SessionManager.forkFrom(file, replacement, local.sessionDir);
    assert.notEqual(forked.getSessionId(), id);
    assert.equal(forked.getHeader()?.cwd, replacement);
    const repaired = await local.openRuntime(forked);
    assert.equal(repaired.cwd, replacement);
    await repaired.session.prompt('SP-04 permanent continuation');
    assert.ok(local.requests[2].includes('temporary continuation'));
    t.diagnostic(
      'Missing cwd rejects without invalidating current host; explicit override keeps same file and ID, original header remains missing; forkFrom provides durable new cwd and ID',
    );
  },
);
