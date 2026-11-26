import assert from 'node:assert/strict';
import { readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test } from 'node:test';

import { SessionManager } from '@earendil-works/pi-coding-agent';
import type { AgentSession } from '@earendil-works/pi-coding-agent';

import { openLocalModel } from './local-model.js';

const timeout = { timeout: 20_000 };

function messageEntry(
  session: AgentSession,
  role: 'user' | 'assistant',
  index: number,
) {
  const entry = session.sessionManager
    .getEntries()
    .filter((item) => item.type === 'message' && item.message.role === role)[
    index
  ];
  assert.ok(entry);
  return entry;
}

test(
  'SP-04: tree navigation keeps alternate paths; clone copies only the active path',
  timeout,
  async (t) => {
    const local = await openLocalModel(t);
    const manager = SessionManager.create(local.cwd, local.sessionDir);
    const runtime = await local.openRuntime(manager);
    const session = runtime.session;
    const file = session.sessionFile;
    const id = session.sessionId;
    assert.ok(file);
    const marker = join(local.cwd, 'unchanged.txt');
    await writeFile(marker, 'workspace is not a history snapshot');
    await session.prompt('SP-04 common root');
    const rootReply = messageEntry(session, 'assistant', 0);
    await session.prompt('SP-04 original branch');
    const originalUser = messageEntry(session, 'user', 1);
    const originalLeaf = manager.getLeafId();
    assert.ok(originalLeaf);
    const original = await readFile(file, 'utf8');
    const nav = await session.navigateTree(originalUser.id, {
      summarize: false,
    });
    assert.equal(nav.cancelled, false);
    assert.equal(nav.editorText, 'SP-04 original branch');
    assert.equal(manager.getLeafId(), originalUser.parentId);
    assert.equal(await readFile(file, 'utf8'), original);
    assert.equal(
      SessionManager.open(file).getLeafId(),
      originalLeaf,
      'Navigation without a new entry is not durable',
    );

    const replyNav = await session.navigateTree(rootReply.id, {
      summarize: false,
    });
    assert.equal(replyNav.editorText, undefined);
    assert.equal(manager.getLeafId(), rootReply.id);
    await session.prompt('SP-04 alternate branch');
    assert.equal(session.sessionId, id);
    assert.equal(session.sessionFile, file);
    const alternateLeaf = manager.getLeafId();
    assert.ok(alternateLeaf);
    assert.notEqual(alternateLeaf, originalLeaf);
    assert.ok(manager.getEntry(originalLeaf));
    assert.ok(manager.getEntry(originalUser.id));
    assert.equal(SessionManager.open(file).getLeafId(), alternateLeaf);
    assert.ok(local.requests[2].includes('common root'));
    assert.ok(local.requests[2].includes('alternate branch'));
    assert.ok(!local.requests[2].includes('original branch'));

    await session.navigateTree(originalLeaf, { summarize: false });
    assert.equal(manager.getLeafId(), originalLeaf);
    const beforeClone = await readFile(file, 'utf8');
    assert.deepEqual(await runtime.fork(originalLeaf, { position: 'at' }), {
      cancelled: false,
      selectedText: undefined,
    });
    const clone = runtime.session;
    assert.notEqual(clone.sessionId, id);
    assert.notEqual(clone.sessionFile, file);
    assert.equal(clone.sessionManager.getHeader()?.parentSession, file);
    assert.equal(clone.sessionManager.getEntry(alternateLeaf), undefined);
    assert.ok(clone.sessionManager.getEntry(originalLeaf));
    assert.equal(await readFile(file, 'utf8'), beforeClone);
    await clone.prompt('SP-04 clone continuation');
    assert.ok(local.requests[3].includes('original branch'));
    assert.ok(!local.requests[3].includes('alternate branch'));
    assert.equal(await readFile(file, 'utf8'), beforeClone);
    assert.equal(
      await readFile(marker, 'utf8'),
      'workspace is not a history snapshot',
    );
    t.diagnostic(
      'Tree re-edit returns original user text; unsaved leaf navigation reopens at last appended entry; alternate path persists; clone at selected active leaf excludes other branch; workspace unchanged',
    );
  },
);

test(
  'SP-04: before-user fork and at-assistant fork have different inclusion rules',
  timeout,
  async (t) => {
    const local = await openLocalModel(t);
    const runtime = await local.openRuntime(
      SessionManager.create(local.cwd, local.sessionDir),
    );
    const source = runtime.session;
    const file = source.sessionFile;
    const id = source.sessionId;
    assert.ok(file);
    await source.prompt('SP-04 first question');
    const firstReply = messageEntry(source, 'assistant', 0);
    await source.prompt('SP-04 second question');
    const secondUser = messageEntry(source, 'user', 1);
    const original = await readFile(file, 'utf8');

    assert.deepEqual(await runtime.fork(secondUser.id), {
      cancelled: false,
      selectedText: 'SP-04 second question',
    });
    const before = runtime.session;
    const beforeId = before.sessionId;
    assert.notEqual(beforeId, id);
    assert.ok(before.sessionManager.getEntry(firstReply.id));
    assert.equal(before.sessionManager.getEntry(secondUser.id), undefined);
    assert.equal(before.sessionManager.getHeader()?.parentSession, file);
    await before.prompt('SP-04 edited second question');
    assert.ok(!local.requests[2].includes('SP-04 second question'));
    assert.ok(local.requests[2].includes('SP-04 edited second question'));

    assert.deepEqual(await runtime.switchSession(file), { cancelled: false });
    assert.equal(runtime.session.sessionId, id);
    assert.deepEqual(await runtime.fork(firstReply.id, { position: 'at' }), {
      cancelled: false,
      selectedText: undefined,
    });
    const at = runtime.session;
    assert.notEqual(at.sessionId, id);
    assert.notEqual(at.sessionId, beforeId);
    assert.ok(at.sessionManager.getEntry(firstReply.id));
    assert.equal(at.sessionManager.getEntry(secondUser.id), undefined);
    assert.equal(at.sessionManager.getHeader()?.parentSession, file);
    await at.prompt('SP-04 reply fork continuation');
    assert.ok(local.requests[3].includes('SP-04 first question'));
    assert.ok(!local.requests[3].includes('SP-04 second question'));
    assert.equal(await readFile(file, 'utf8'), original);
    t.diagnostic(
      'Default fork returns selected user text and excludes that user entry; position at includes selected assistant entry; distinct IDs and original file unchanged',
    );
  },
);
