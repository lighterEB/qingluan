import assert from 'node:assert/strict';
import { symlink, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { test, type TestContext } from 'node:test';

import type { IncomingAttachment } from '../src/agent/message-attachments.js';
import type { TimelineMessage } from '../src/transport/events.js';
import {
  connectTestWs,
  createTestRuntime,
  startFakeModelServer,
  streamFakeText,
} from './helpers.js';
import { registerProvider, waitCompleted } from './policy-helpers.js';

const PNG_DATA =
  'iVBORw0KGgoAAAANSUhEUgAAABAAAAAKCAYAAAC9vt6cAAAAHklEQVR4nGN49eXLf0owA4jgqO8hC48aMLwMoAQDAGXUnyAMSbS+AAAAAElFTkSuQmCC';
const IMAGE: IncomingAttachment = {
  name: 'photo.png',
  kind: 'image',
  mimeType: 'image/png',
  data: PNG_DATA,
  size: Buffer.byteLength(PNG_DATA, 'base64'),
};
const SUBMIT = '/api/sessions/submit';
const IMAGE_MODEL = { modelProvider: 'attachment-fixture', modelId: 'vision' };
const ATTACHMENT_MESSAGE = { text: '', ...IMAGE_MODEL };

interface SessionFixture {
  readonly session: { readonly id: string; readonly title: string };
  readonly messages: TimelineMessage[];
}

async function setupAttachmentFixture(t: TestContext) {
  const model = await startFakeModelServer(t, (res) =>
    streamFakeText(res, ['已收到']),
  );
  const rt = await createTestRuntime(t);
  await registerProvider(rt, model.baseUrl, {
    id: IMAGE_MODEL.modelProvider,
    name: 'Attachments Fixture',
    models: [
      {
        id: 'text-only',
        name: 'Fixture',
        contextWindow: 65536,
        maxTokens: 4096,
      },
      {
        id: IMAGE_MODEL.modelId,
        name: 'Fixture',
        contextWindow: 65536,
        maxTokens: 4096,
        supportsImages: true,
      },
    ],
  });
  const wsCreate = await rt.api<{ workspace: { id: string } }>(
    '/api/workspaces',
    {
      method: 'POST',
      body: JSON.stringify({ path: rt.workspaceDir }),
    },
  );
  assert.equal(wsCreate.status, 201);
  const ws = await connectTestWs(rt.wsUrl, rt.token);
  t.after(() => ws.close());
  return { rt, model, ws, workspaceId: wsCreate.body.workspace.id };
}

void test('图片能力与附件类型在消息入口校验', { timeout: 15000 }, async (t) => {
  const { rt, model } = await setupAttachmentFixture(t);
  const { body: listBody } = await rt.api<{
    models: Array<{ modelId: string; supportsImages: boolean }>;
  }>('/api/models');
  assert.equal(
    listBody.models.find((m) => m.modelId === 'vision')?.supportsImages,
    true,
  );
  assert.equal(
    listBody.models.find((m) => m.modelId === 'text-only')?.supportsImages,
    false,
  );

  const unsupported = await rt.api<{ error: string }>(SUBMIT, {
    method: 'POST',
    body: JSON.stringify({
      ...ATTACHMENT_MESSAGE,
      modelId: 'text-only',
      attachments: [IMAGE],
    }),
  });
  assert.equal(unsupported.status, 400);
  assert.equal(unsupported.body.error, 'model_no_image_support');

  const mime = await rt.api<{ error: string }>(SUBMIT, {
    method: 'POST',
    body: JSON.stringify({
      ...ATTACHMENT_MESSAGE,
      attachments: [{ ...IMAGE, mimeType: 'image/svg+xml' }],
    }),
  });
  assert.equal(mime.status, 400);
  assert.equal(mime.body.error, 'unsupported_attachment');

  const binary = await rt.api<{ error: string }>(SUBMIT, {
    method: 'POST',
    body: JSON.stringify({
      ...ATTACHMENT_MESSAGE,
      attachments: [
        {
          name: 'binary.bin',
          kind: 'text',
          mimeType: 'text/plain',
          textContent: '\0\x01',
          size: 2,
        },
      ],
    }),
  });
  assert.equal(binary.status, 400);
  assert.equal(binary.body.error, 'unsupported_attachment');
  assert.deepEqual(model.requests, []);
});

void test(
  '纯图片提交将内容发给模型，历史和实时消息保留附件',
  { timeout: 15000 },
  async (t) => {
    const { rt, model, ws } = await setupAttachmentFixture(t);
    const created = await rt.api<SessionFixture>(SUBMIT, {
      method: 'POST',
      body: JSON.stringify({ ...ATTACHMENT_MESSAGE, attachments: [IMAGE] }),
    });
    assert.equal(created.status, 201);
    await waitCompleted(ws, created.body.session.id);
    assert.equal(created.body.session.title, IMAGE.name);
    assert.match(model.requests[0], /"type":"image_url"/);
    assert.ok(model.requests[0].includes(PNG_DATA));

    const detail = await rt.api<SessionFixture>(
      `/api/sessions/${created.body.session.id}`,
    );
    assert.equal(detail.status, 200);
    const userMessage = detail.body.messages.find((m) => m.role === 'user');
    assert.deepEqual(userMessage?.attachments, [IMAGE]);
    for (const eventType of ['message.start', 'message.complete']) {
      const event = ws.events.find(
        (e) =>
          (e.type === 'message.start' || e.type === 'message.complete') &&
          e.type === eventType &&
          e.sessionId === created.body.session.id &&
          e.message.role === 'user',
      );
      assert.ok(
        event?.type === 'message.start' || event?.type === 'message.complete',
      );
      assert.deepEqual(event.message.attachments, [IMAGE]);
    }
  },
);

void test(
  '文本附件和文件引用进入上下文，引用检查工作区边界和 UTF-8 截断',
  { timeout: 15000 },
  async (t) => {
    const { rt, model, ws, workspaceId } = await setupAttachmentFixture(t);
    const sample = 'a'.repeat(65535);
    await writeFile(
      join(rt.workspaceDir, 'notes.md'),
      `工作区文本\n${sample.slice(0, 65535 - Buffer.byteLength('工作区文本\n'))}青鸾`,
    );
    await writeFile(
      join(rt.workspaceDir, 'binary.dat'),
      Buffer.from([0, 0xff, 0x01]),
    );
    await writeFile(join(rt.root, 'outside.txt'), '不应读取');
    await symlink(
      join(rt.root, 'outside.txt'),
      join(rt.workspaceDir, 'outside-link'),
    );

    const freeChat = await rt.api<{ error: string }>(SUBMIT, {
      method: 'POST',
      body: JSON.stringify({ ...ATTACHMENT_MESSAGE, fileRefs: ['notes.md'] }),
    });
    assert.equal(freeChat.status, 400);
    assert.equal(freeChat.body.error, 'workspace_required');

    const escaped = await rt.api(SUBMIT, {
      method: 'POST',
      body: JSON.stringify({
        ...ATTACHMENT_MESSAGE,
        workspaceId,
        fileRefs: ['outside-link'],
      }),
    });
    assert.equal(escaped.status, 403);

    const binary = await rt.api<{ error: string }>(SUBMIT, {
      method: 'POST',
      body: JSON.stringify({
        ...ATTACHMENT_MESSAGE,
        workspaceId,
        fileRefs: ['binary.dat'],
      }),
    });
    assert.equal(binary.status, 400);
    assert.equal(binary.body.error, 'binary_file_not_supported');

    const empty = await rt.api<{ error: string }>(SUBMIT, {
      method: 'POST',
      body: JSON.stringify(ATTACHMENT_MESSAGE),
    });
    assert.equal(empty.status, 400);
    assert.equal(empty.body.error, 'empty_message');

    const text = '附件的实际内容';
    const created = await rt.api<SessionFixture>(SUBMIT, {
      method: 'POST',
      body: JSON.stringify({
        ...ATTACHMENT_MESSAGE,
        workspaceId,
        fileRefs: ['notes.md'],
        attachments: [
          {
            name: 'draft.txt',
            kind: 'text',
            mimeType: 'text/plain',
            textContent: text,
            size: Buffer.byteLength(text),
          },
        ],
      }),
    });
    assert.equal(created.status, 201);
    await waitCompleted(ws, created.body.session.id);
    assert.equal(created.body.session.title, 'draft.txt');
    assert.ok(model.requests[0].includes(text));
    assert.ok(model.requests[0].includes('工作区文本'));
    assert.ok(model.requests[0].includes('64 KiB'));
    assert.equal(model.requests[0].includes('\uFFFD'), false);
    assert.equal(model.requests[0].includes('青鸾'), false);
  },
);
