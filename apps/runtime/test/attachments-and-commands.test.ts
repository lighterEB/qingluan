import assert from 'node:assert/strict';
import { mkdir, mkdtemp, rm, symlink, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test, type TestContext } from 'node:test';
import { setTimeout as delay } from 'node:timers/promises';

import type { IncomingAttachment } from '../src/agent/message-attachments.js';
import type { CommandCatalogItem } from '../src/agent/command-catalog.js';
import { loadRuntimeConfig } from '../src/config.js';
import { buildRuntimeServer } from '../src/server.js';
import type {
  RuntimeWsEvent,
  TimelineMessage,
} from '../src/transport/events.js';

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

function fakeModelResponse(): Response {
  const chunks = [
    {
      choices: [
        { index: 0, delta: { role: 'assistant' }, finish_reason: null },
      ],
    },
    {
      choices: [
        { index: 0, delta: { content: '已收到' }, finish_reason: null },
      ],
    },
    { choices: [{ index: 0, delta: {}, finish_reason: 'stop' }] },
    {
      choices: [],
      usage: { prompt_tokens: 20, completion_tokens: 5, total_tokens: 25 },
    },
  ];
  const sse = chunks.map(
    (chunk) =>
      `data: ${JSON.stringify({
        id: 'fixture-response',
        object: 'chat.completion.chunk',
        created: 1,
        model: 'vision',
        ...chunk,
      })}\n\n`,
  );
  return new Response([...sse, 'data: [DONE]\n\n'].join(''), {
    headers: { 'Content-Type': 'text/event-stream' },
  });
}

interface SessionFixture {
  readonly session: { readonly id: string; readonly title: string };
  readonly messages: TimelineMessage[];
}

async function waitForReply(
  events: RuntimeWsEvent[],
  sessionId: string,
  fromEventIndex = 0,
) {
  for (let check = 0; check < 300; check += 1) {
    const settled = events
      .slice(fromEventIndex)
      .find(
        (event) =>
          event.type === 'session.status' &&
          event.sessionId === sessionId &&
          (event.status === 'completed' || event.status === 'failed'),
      );
    if (settled?.type === 'session.status') {
      assert.equal(settled.status, 'completed', settled.errorMessage);
      return;
    }
    await delay(10);
  }
  assert.fail(`Session ${sessionId} did not finish`);
}

function captureModelRequests(t: TestContext): string[] {
  const modelRequests: string[] = [];
  t.mock.method(
    globalThis,
    'fetch',
    async (url: string | URL, init?: RequestInit) => {
      const requestUrl = new URL(url);
      assert.equal(requestUrl.hostname, 'attachments-fixture.invalid');
      assert.equal(requestUrl.pathname, '/v1/chat/completions');
      assert.ok(typeof init?.body === 'string');
      modelRequests.push(init.body);
      return fakeModelResponse();
    },
  );
  return modelRequests;
}

async function setupFixture(t: TestContext) {
  const root = await mkdtemp(join(tmpdir(), 'qingluan-attachments-'));
  const workspaceDir = join(root, 'workspace');
  await mkdir(workspaceDir);
  const config = loadRuntimeConfig({
    QINGLUAN_DATA_DIR: join(root, 'data'),
    QINGLUAN_RUNTIME_TOKEN: 'attachment-test-token',
  });
  process.env.QINGLUAN_LOG_LEVEL = 'silent';

  const modelRequests = captureModelRequests(t);
  const runtime = await buildRuntimeServer(config);
  await runtime.app.ready();
  const headers = { authorization: `Bearer ${config.token}` };
  const events: RuntimeWsEvent[] = [];
  const socket = await runtime.app.injectWS(
    '/ws',
    { headers },
    {
      onInit: (ws) =>
        ws.on('message', (payload: unknown) => {
          assert.ok(Buffer.isBuffer(payload));
          events.push(JSON.parse(payload.toString()) as RuntimeWsEvent);
        }),
    },
  );

  t.after(async () => {
    socket.terminate();
    try {
      await runtime.close();
    } finally {
      await rm(root, { recursive: true, force: true });
    }
  });

  async function request<T>(
    status: number,
    method: 'GET' | 'POST' | 'PUT',
    url: string,
    payload?: object,
  ): Promise<T> {
    const response = await runtime.app.inject({
      method,
      url,
      payload,
      headers,
    });
    assert.equal(response.statusCode, status, response.body.slice(0, 300));
    return response.json<T>();
  }

  const model = { name: 'Fixture', contextWindow: 65536, maxTokens: 4096 };
  await request(201, 'POST', '/api/providers', {
    id: IMAGE_MODEL.modelProvider,
    name: 'Attachments Fixture',
    api: 'openai-completions',
    baseUrl: 'http://attachments-fixture.invalid/v1',
    apiKey: 'test-fixture-key',
    models: [{ id: 'text-only', ...model }],
  });
  await request(
    201,
    'POST',
    `/api/providers/${IMAGE_MODEL.modelProvider}/models`,
    {
      id: IMAGE_MODEL.modelId,
      ...model,
      supportsImages: true,
    },
  );
  const { workspace } = await request<{ workspace: { id: string } }>(
    201,
    'POST',
    '/api/workspaces',
    { path: workspaceDir },
  );

  return {
    root,
    workspaceDir,
    workspaceId: workspace.id,
    request,
    modelRequests,
    events,
    waitForReply: (sessionId: string, fromEventIndex?: number) =>
      waitForReply(events, sessionId, fromEventIndex),
  };
}

void test('图片能力与附件类型在消息入口校验', { timeout: 15000 }, async (t) => {
  const { request, modelRequests } = await setupFixture(t);
  const { models } = await request<{
    models: Array<{ modelId: string; supportsImages: boolean }>;
  }>(200, 'GET', '/api/models');
  assert.equal(
    models.find((model) => model.modelId === 'vision')?.supportsImages,
    true,
  );
  assert.equal(
    models.find((model) => model.modelId === 'text-only')?.supportsImages,
    false,
  );

  const unsupported = await request<{ error: string }>(400, 'POST', SUBMIT, {
    ...ATTACHMENT_MESSAGE,
    modelId: 'text-only',
    attachments: [IMAGE],
  });
  assert.equal(unsupported.error, 'model_no_image_support');
  const mime = await request<{ error: string }>(400, 'POST', SUBMIT, {
    ...ATTACHMENT_MESSAGE,
    attachments: [{ ...IMAGE, mimeType: 'image/svg+xml' }],
  });
  assert.equal(mime.error, 'unsupported_attachment');
  const binary = await request<{ error: string }>(400, 'POST', SUBMIT, {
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
  });
  assert.equal(binary.error, 'unsupported_attachment');
  assert.deepEqual(modelRequests, []);
});

void test(
  '纯图片提交将内容发给模型，历史和实时消息保留附件',
  { timeout: 15000 },
  async (t) => {
    const { request, modelRequests, events, waitForReply } =
      await setupFixture(t);
    const created = await request<SessionFixture>(201, 'POST', SUBMIT, {
      ...ATTACHMENT_MESSAGE,
      attachments: [IMAGE],
    });
    await waitForReply(created.session.id);
    assert.equal(created.session.title, IMAGE.name);
    assert.match(modelRequests[0], /"type":"image_url"/);
    assert.ok(modelRequests[0].includes(PNG_DATA));

    const detail = await request<SessionFixture>(
      200,
      'GET',
      `/api/sessions/${created.session.id}`,
    );
    const userMessage = detail.messages.find(
      (message) => message.role === 'user',
    );
    assert.deepEqual(userMessage?.attachments, [IMAGE]);
    for (const eventType of ['message.start', 'message.complete']) {
      const event = events.find(
        (event) =>
          (event.type === 'message.start' ||
            event.type === 'message.complete') &&
          event.type === eventType &&
          event.sessionId === created.session.id &&
          event.message.role === 'user',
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
    const {
      root,
      workspaceDir,
      workspaceId,
      request,
      modelRequests,
      waitForReply,
    } = await setupFixture(t);
    const sample = 'a'.repeat(65535);
    await writeFile(
      join(workspaceDir, 'notes.md'),
      `工作区文本\n${sample.slice(0, 65535 - Buffer.byteLength('工作区文本\n'))}青鸾`,
    );
    await writeFile(
      join(workspaceDir, 'binary.dat'),
      Buffer.from([0, 0xff, 0x01]),
    );
    await writeFile(join(root, 'outside.txt'), '不应读取');
    await symlink(
      join(root, 'outside.txt'),
      join(workspaceDir, 'outside-link'),
    );

    const freeChat = await request<{ error: string }>(400, 'POST', SUBMIT, {
      ...ATTACHMENT_MESSAGE,
      fileRefs: ['notes.md'],
    });
    assert.equal(freeChat.error, 'workspace_required');
    await request(403, 'POST', SUBMIT, {
      ...ATTACHMENT_MESSAGE,
      workspaceId,
      fileRefs: ['outside-link'],
    });
    const binary = await request<{ error: string }>(400, 'POST', SUBMIT, {
      ...ATTACHMENT_MESSAGE,
      workspaceId,
      fileRefs: ['binary.dat'],
    });
    assert.equal(binary.error, 'binary_file_not_supported');
    const empty = await request<{ error: string }>(
      400,
      'POST',
      SUBMIT,
      ATTACHMENT_MESSAGE,
    );
    assert.equal(empty.error, 'empty_message');

    const text = '附件的实际内容';
    const created = await request<SessionFixture>(201, 'POST', SUBMIT, {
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
    });
    await waitForReply(created.session.id);
    assert.equal(created.session.title, 'draft.txt');
    assert.ok(modelRequests[0].includes(text));
    assert.ok(modelRequests[0].includes('工作区文本'));
    assert.ok(modelRequests[0].includes('64 KiB'));
    assert.equal(modelRequests[0].includes('�'), false);
    assert.equal(modelRequests[0].includes('青鸾'), false);
  },
);

void test(
  '命令目录按项目可信状态加载并由 Pi 展开技能',
  { timeout: 15000 },
  async (t) => {
    const {
      workspaceDir,
      workspaceId,
      request,
      modelRequests,
      events,
      waitForReply,
    } = await setupFixture(t);
    const skillName = 'qingluan-stage-4b2-test-skill';
    const skillDir = join(workspaceDir, '.pi', 'skills', skillName);
    await mkdir(skillDir, { recursive: true });
    const skillBody = 'Fixture skill instructions for the current request.';
    await writeFile(
      join(skillDir, 'SKILL.md'),
      `---\nname: ${skillName}\ndescription: 示例技能\n---\n${skillBody}\n`,
    );
    const skillCommand = `/skill:${skillName}`;
    const draftUrl = `/api/commands?workspaceId=${workspaceId}`;
    const getCommands = async (url: string) =>
      (await request<{ commands: CommandCatalogItem[] }>(200, 'GET', url))
        .commands;

    const draft = await getCommands(draftUrl);
    for (const [command, available] of [
      ['/new', true],
      ['/name', false],
      ['/compact', false],
    ] as const) {
      assert.equal(
        draft.find((item) => item.command === command)?.available,
        available,
      );
    }
    assert.equal(
      draft.some((item) => item.command === skillCommand),
      false,
    );

    const created = await request<SessionFixture>(201, 'POST', SUBMIT, {
      ...IMAGE_MODEL,
      text: '开始工作区会话',
      workspaceId,
    });
    const sessionId = created.session.id;
    await waitForReply(sessionId);
    const sessionUrl = `/api/commands?sessionId=${sessionId}`;
    assert.equal(
      (await getCommands(sessionUrl)).some(
        (item) => item.command === skillCommand,
      ),
      false,
    );
    await request(200, 'PUT', `/api/workspaces/${workspaceId}/trust`, {
      decision: 'trust',
    });

    const trustedDraft = await getCommands(draftUrl);
    assert.deepEqual(
      trustedDraft.find((item) => item.command === skillCommand),
      {
        name: `skill:${skillName}`,
        command: skillCommand,
        description: '示例技能',
        source: 'skill',
        scope: 'workspace',
        available: true,
      },
    );
    const trustedSession = await getCommands(sessionUrl);
    assert.equal(
      trustedSession.find((item) => item.command === '/name')?.available,
      true,
    );
    assert.ok(trustedSession.some((item) => item.command === skillCommand));
    await writeFile(join(workspaceDir, 'input.txt'), '技能需要的文件内容');
    const fromEventIndex = events.length;
    await request(202, 'POST', `/api/sessions/${sessionId}/messages`, {
      text: skillCommand,
      fileRefs: ['input.txt'],
    });
    await waitForReply(sessionId, fromEventIndex);
    assert.ok(modelRequests.at(-1)?.includes(skillBody));
    assert.ok(modelRequests.at(-1)?.includes('技能需要的文件内容'));
  },
);
