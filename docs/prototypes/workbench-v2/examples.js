const assistants = [
  ['general', '默认助手', '日常对话与开发'],
  ['reviewer', '代码评审', '检查变更与风险'],
  ['debugger', '排障调试', '定位问题根因'],
  ['architect', '架构设计', '梳理模块边界'],
  ['designer', '产品设计', '推敲交互流程'],
  ['research', '深度研究', '对比资料来源'],
  ['analyst', '数据分析', '整理指标'],
  ['devops', '构建运维', '分析构建日志'],
];
const models = [
  {
    name: 'GPT-5.4',
    provider: 'OpenAI',
    levels: ['低', '标准', '高', '极高'],
    fast: true,
    limit: 400000,
  },
  {
    name: 'Claude Sonnet 4',
    provider: 'Anthropic',
    levels: ['关闭', '标准', '高'],
    limit: 200000,
  },
  { name: 'GPT-4.1', provider: 'OpenAI', levels: [], limit: 1000000 },
  { name: 'Studio Chat', provider: '团队网关', levels: [], limit: 128000 },
];
const spaces = ['青鸾', '拾光相册', '自由对话'];
const prompts = [
  [
    'code',
    '审查变更',
    '请审查当前工作区的变更，按风险排序并列出回归测试建议。',
  ],
  ['branch', '梳理项目', '请按模块梳理项目结构，指出主要入口和数据流。'],
  ['file', '整理文档', '根据最近的改动整理一份面向用户的更新说明。'],
];
const files = {
  'thumbnail.dart':
    'Image.network(\n  url,\n  width: 96,\n  height: 96,\n  fit: BoxFit.cover,\n);',
  'gallery.dart':
    'GridView.builder(\n  itemCount: photos.length,\n  itemBuilder: (_, i) => Thumbnail(photos[i]),\n);',
  'AGENTS.md': '缩略图保持正方形。检查高像素密度屏幕和离线缓存。',
  'SYSTEM.md': '使用简体中文。引用外部资料时附上来源。',
};
const statuses = {
  running: ['play', '执行中'],
  approval: ['shield', '等待审批'],
  failed: ['alert', '执行失败'],
  done: ['check', '已完成'],
  stopped: ['stop', '已停止'],
  stopping: ['stop', '停止中'],
};
function avatar(index) {
  return `<img class="avatar" src="../../apps/client/assets/avatars/avatar-${assistants[index][0]}.svg" alt="">`;
}
function thread(title, group, status = 'done', turns = []) {
  return {
    title,
    group,
    status,
    turns,
    model: 0,
    level: '标准',
    fast: false,
    limit: 0,
    role: 0,
    policy: '每次询问',
    draft: '',
    ref: '',
    pending: [],
    queue: [],
    returned: [],
    usage: 0,
    scroll: null,
  };
}
function exampleTurn(question, reply) {
  return { question, reply, role: 0, model: 0, level: '标准', time: '10:24' };
}
const gallery = thread('优化相册缩略图加载', 1, 'running', [
  exampleTurn(
    '相册快速滚动时，有些照片会短暂白屏。先帮我看一下原因。',
    '列表里的每张缩略图都在解码原图。快速滚动时，多张大图同时进入内存，旧的缓存也更容易被挤出。',
  ),
  {
    ...exampleTurn('缩略图显示为 96 × 96，怎么兼顾清晰度和内存？', ''),
    sample: true,
  },
  {
    ...exampleTurn('帮我检查列表里的其他图片，先不要改代码。', ''),
    time: '10:27',
    progress: '正在检索图片组件',
    tools: ['读取 gallery.dart', '读取 thumbnail.dart'],
  },
]);
gallery.usage = 64000;
const approval = thread('更新相册回归测试', 1, 'approval', [
  {
    ...exampleTurn(
      '跑一下相册的回归测试。',
      '已找到相册测试。需要运行以下命令。',
    ),
    progress: '等待审批',
  },
]);
const sources = thread('对照文档检查链接', 1, 'done', [
  exampleTurn(
    '这个地址能直接打开吗？https://flutter.dev/',
    '可以。中文标点也不应成为网址的一部分：https://docs.flutter.dev/。',
  ),
  {
    ...exampleTurn('相册缩略图应该怎么解码？请附上带标题的链接和来源。', ''),
    sample: true,
  },
]);
sources.usage = 27000;
const failure = thread('排查构建日志', 0, 'failed', [
  exampleTurn('找出本次构建失败的第一条错误。', ''),
]);
const chat = thread('整理周末出行清单', 2, 'done', [
  exampleTurn(
    '周末去徒步，轻装带什么？',
    '带上水、补给、薄雨衣和充好电的手机。出发前下载离线地图，确认返程路线。',
  ),
]);
const sessions = [gallery, approval, sources, failure, chat];
const launch = () => thread('新建对话', 2, 'idle');
let blank = launch();
let current = gallery;
let offline = false;
const busy = () => ['running', 'approval', 'stopping'].includes(current.status);
const locked = () => offline || current.status === 'stopping';
const model = () => models[current.model];
const budget = () => current.limit || model().limit;
const last = () => current.turns.at(-1);
const scenes = {
  launch: blank,
  running: gallery,
  approval,
  links: sources,
  error: failure,
  chat,
};
const mode = params.get('mode');
if (mode === 'decision' || !mode)
  gallery.pending.push('优先检查首页，暂时保留原图预览。');
if (mode === 'queue')
  gallery.queue.push(
    { kind: 'steer', text: '先看首页。' },
    { kind: 'later', text: '整理成检查清单。' },
  );
if (mode === 'offline') offline = true;
if (Object.hasOwn(scenes, mode)) current = scenes[mode];
if (mode === 'depth') current = blank;
