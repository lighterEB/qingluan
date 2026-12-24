// 示例目录仅用于评审，不是服务商的实时清单。
function model(name, id, context, cap = '文本', on = true, output = 8192) {
  const levels = cap.includes('思考') ? ['关闭', '标准', '高'] : [];
  const inputType = cap.includes('图片') ? '文本和图片' : cap === '待确认' ? '待确认' : '仅文本';
  return { name, id, context, cap, on, output, inputType, levels, fast: false, checks: {} };
}
function vendor(name, brand, models = [], configured = false) {
  return {
    name,
    brand,
    models,
    configured,
    on: configured,
    check: '',
    url: '',
    api: 'OpenAI Completions',
    directory: 'OpenAI',
  };
}
const providers = [
  vendor(
    'OpenAI',
    'openai',
    [
      {
        ...model('GPT-5.4', 'gpt-5.4', 400000, '图片 · 思考'),
        levels: ['低', '标准', '高', '极高'],
        fast: true,
      },
      model('GPT-4.1', 'gpt-4.1', 1000000, '图片'),
      model('GPT-4.1 mini', 'gpt-4.1-mini', 1000000, '图片'),
      model('GPT-4o', 'gpt-4o', 128000, '图片'),
      model('GPT-4o mini', 'gpt-4o-mini', 128000, '图片', false),
      model('o3', 'o3', 200000, '图片 · 思考'),
      model('o4-mini', 'o4-mini', 200000, '图片 · 思考', false),
      model('o3-mini', 'o3-mini', 200000, '思考', false),
      model('GPT-4 Turbo', 'gpt-4-turbo', 128000, '图片', false),
    ],
    true,
  ),
  vendor(
    'Anthropic',
    'anthropic',
    [
      model('Claude Sonnet 4', 'claude-sonnet-4', 200000, '图片 · 思考'),
      model('Claude Haiku', 'claude-haiku', 200000, '图片', false),
    ],
    true,
  ),
  vendor(
    'DeepSeek',
    'deepseek',
    [
      model('DeepSeek Chat', 'deepseek-chat', 64000),
      model('DeepSeek Reasoner', 'deepseek-reasoner', 64000, '思考'),
    ],
    true,
  ),
  {
    ...vendor('团队网关', '', [model('Studio Chat', 'studio-chat', 128000, '待确认')], true),
    url: 'https://gateway.example.com/v1',
    custom: true,
  },
  ...[
    ['Google', 'gemini'],
    ['Mistral', 'mistral'],
    ['Moonshot', 'moonshot'],
    ['通义千问', 'qwen'],
    ['OpenRouter', 'openrouter'],
    ['Groq', 'groq'],
    ['GitHub Copilot', 'github-copilot'],
    ['Azure', 'azure'],
    ['MiniMax', 'minimax'],
    ['xAI', 'xai'],
  ].map(([name, id]) => vendor(name, id)),
];
providers[0].check = '连接正常 · 412 ms';
let defaultModel = providers[0].models[0];
let provider = providers[0],
  providerQuery = '';
const apiTypes = ['OpenAI Completions', 'OpenAI Responses', 'Anthropic Messages', 'Google Generative AI'];
const directories = ['OpenAI', 'Anthropic'];
const available = (p, m) => p.on && p.configured && m.on && !m.missing;
function brand(p) {
  if (!p.brand) return `<span class="mark custom">${esc([...p.name][0])}</span>`;
  const style = ['openai', 'anthropic', 'groq', 'github-copilot', 'xai'].includes(p.brand)
    ? 'monoBrand'
    : 'color';
  return `<span class="mark ${style}"><img alt="" src="../../apps/client/assets/brands/${p.brand}.svg"></span>`;
}
function showProviders() {
  $('actions').innerHTML = btn(icon('plus') + '添加服务商', 'wizard', 'primary', blocked());
  split('服务商', providerQuery, (q) => {
    providerQuery = q;
    providerList();
  });
  providerList();
  providerDetail();
}
function providerList() {
  const matches = providers.filter((p) =>
    p.name.toLowerCase().includes(providerQuery.trim().toLowerCase()),
  );
  $('objects').innerHTML =
    [true, false]
      .map((configured) => {
        const list = matches.filter((p) => p.configured === configured);
        if (!list.length) return '';
        return (
          `<div class="label">${configured ? '已配置' : '其他服务商'}</div>` +
          list
            .map((p) => {
              const state = p.failed
                ? '检查失败'
                : !p.configured
                  ? '配置连接'
                  : !p.on
                    ? '已停用'
                    : `${p.models.filter((m) => m.on).length} 个模型已启用`;
              return `<button data-act="provider:${providers.indexOf(p)}" class="item ${p === provider ? 'active' : ''}" aria-pressed="${p === provider}">${brand(p)}<span class="clip">${esc(p.name)}</span><small class="${p.failed ? 'bad' : p.on || !configured ? 'entryInfo' : ''}">${state}</small>${entryArrow()}</button>`;
            })
            .join('')
        );
      })
      .join('') || empty('没有匹配的服务商');
}
function chooseProvider(p) {
  provider = p;
  providerList();
  providerDetail();
  openDetail();
}
actions.provider = (i) =>
  providers[i] === provider ? openDetail() : guard(() => chooseProvider(providers[i]));
function providerStatus() {
  if (!provider.configured) return '未配置凭据';
  if (!provider.on) return '已停用';
  if (provider.failed) return '<span class="bad">上次连接检查失败</span>';
  return provider.check ? `<span class="ok">${provider.check}</span>` : '已配置 · 尚未检查';
}
function providerDetail() {
  const p = provider,
    off = blocked();
  const head = detailTitle(
    brand(p),
    p.name,
    providerStatus(),
    sw('启用服务商', p.on, 'toggleProvider', off || !p.configured) + more('providerMenu', '服务商操作'),
  );
  const account =
    (p.custom
      ? field('服务地址', input('providerUrl', p.url, 'https://example.com/v1', disabled(off)))
      : '') +
    row(
      'API Key',
      btn(p.configured ? '更换密钥' : '配置密钥', 'key', '', off),
      p.configured ? '已配置，密钥不会回显。' : '尚未配置密钥。',
    ) +
    `<label class="choice" id="credential" hidden><input id="demoKey" type="checkbox" ${disabled(off)}>使用示例密钥</label>` +
    row(
      '连接检查',
      `<button id="probe" data-act="probe" ${disabled(off || !p.configured)}>检查连接</button>`,
      `<span id="probeStatus">${p.check || '尚未检查'}</span>`,
    );
  const catalog = group(
    '模型目录',
    row(
      '管理模型',
      btn('查看模型' + icon('next'), 'vendorModels', 'link', !p.configured),
      p.configured
        ? `共 ${p.models.length} 个模型，已启用 ${p.models.filter((m) => m.on).length} 个。`
        : '请先配置连接。',
    ) +
      (p.custom
        ? row(
            '获取模型',
            `<div class="flex">${btn('刷新目录', 'refresh', '', off || !p.configured)}${btn('手动添加', 'addModel', '', off || !p.configured)}</div>`,
          )
        : ''),
  );
  const advanced = p.custom
    ? group(
        '高级配置',
        row('接口类型', select('providerApi', '接口类型', apiTypes, p.api, off)) +
          row('目录协议', select('directory', '目录协议', directories, p.directory, off)),
      )
    : '';
  $('detail').innerHTML =
    `${head}<div class="scroller" id="connection">${group('连接配置', account)}${catalog}${advanced}</div>
    <div id="connectionSave" hidden class="actions savebar"><small id="connectionError" role="alert"></small>${btn('取消', 'cancelConnection', 'plain')}${btn('保存修改', 'saveConnection', 'primary', off)}</div>`;
  $('connection').oninput = connectionChanged;
}
actions.vendorModels = () => guard(() => openCatalog(provider));
actions.toggleProvider = () =>
  guard(() => {
    provider.on = !provider.on;
    providerList();
    providerDetail();
  });
actions.providerMenu = (_, source) => {
  const p = provider;
  const items = [['管理模型', actions.vendorModels, '', !p.configured]];
  if (p.configured)
    items.push(
      [],
      [
        '移除密钥',
        () =>
          guard(() =>
            ask('移除密钥？', `移除后，${p.name} 的模型将不可用。`, '移除密钥', () => {
              Object.assign(p, { configured: false, on: false, check: '', failed: false });
              for (const entry of p.models) entry.checks = {};
              providerList();
              providerDetail();
            }),
          ),
        'bad',
        blocked(),
      ],
    );
  if (p.custom)
    items.push([
      '删除服务商',
      () =>
        guard(() =>
          ask('删除服务商？', `删除 ${p.name} 及其模型配置，保留历史对话。`, '删除', () => {
            providers.splice(providers.indexOf(p), 1);
            providerQuery = '';
            $('objectSearch').value = '';
            chooseProvider(providers[0]);
          }),
        ),
      'bad',
      blocked(),
    ]);
  menu(source, items);
};
function validAddress(url) {
  try {
    const u = new URL(url);
    return ['https:', 'http:'].includes(u.protocol) && !u.username && !u.password && !u.search && !u.hash;
  } catch {
    return false;
  }
}
function connectionDraft() {
  return {
    url: $('providerUrl')?.value.trim() ?? provider.url,
    api: $('providerApi')?.value ?? provider.api,
    directory: $('directory')?.value ?? provider.directory,
    key: $('demoKey').checked,
  };
}
function restoreConnection(draft) {
  if (provider.custom) {
    $('providerUrl').value = draft.url;
    $('providerApi').value = draft.api;
    $('directory').value = draft.directory;
  }
  $('demoKey').checked = draft.key;
  $('credential').hidden = !draft.key;
  connectionChanged();
}
function connectionChanged() {
  const draft = connectionDraft();
  dirty = draft.key || ['url', 'api', 'directory'].some((key) => provider[key] !== draft[key]);
  $('probe').textContent = '检查连接';
  $('probe').disabled = dirty || blocked() || !provider.configured;
  $('connectionSave').hidden = !dirty;
  $('connectionError').textContent = '有未保存的修改';
  $('detail').querySelector('.detailTitle small').innerHTML = dirty ? '有未保存的修改' : providerStatus();
  $('probeStatus').textContent = dirty ? '请先保存修改。' : provider.check || '尚未检查';
}
actions.key = () => {
  $('credential').hidden = false;
  $('demoKey').focus();
};
actions.cancelConnection = () => {
  dirty = false;
  providerDetail();
};
actions.saveConnection = () => {
  const draft = connectionDraft();
  if (provider.custom && !validAddress(draft.url)) {
    $('connectionError').textContent = '请填写有效的 HTTP 或 HTTPS 地址。';
    $('providerUrl').focus();
    return;
  }
  if (scene === '保存失败') return ($('connectionError').textContent = '保存失败，修改已保留。');
  if (draft.key && !provider.configured) {
    provider.configured = true;
    provider.on = true;
    if (!provider.custom && !provider.models.length)
      provider.models = directoryExamples(provider).slice(0, 2);
  }
  for (const entry of provider.models) entry.checks = {};
  Object.assign(provider, {
    url: draft.url,
    api: draft.api,
    directory: draft.directory,
    check: '',
    failed: false,
  });
  dirty = false;
  providerList();
  providerDetail();
  message('已保存');
};
actions.probe = (_, source) => {
  const p = provider;
  source.disabled = true;
  source.textContent = '检查中…';
  $('probeStatus').textContent = '正在检查连接';
  setTimeout(() => {
    if (!source.isConnected || p !== provider || dirty || !source.disabled) return;
    p.failed = scene === '检查失败';
    p.check = p.failed ? '连接失败，请检查地址或密钥。' : '连接正常 · 326 ms';
    source.disabled = false;
    source.textContent = '检查连接';
    $('probeStatus').textContent = p.check;
    $('detail').querySelector('.detailTitle small').innerHTML = providerStatus();
    providerList();
  }, 650);
};
