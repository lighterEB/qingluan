// 示例目录只用于比较布局、状态及切换行为，不代表在线模型清单。
function model(name, id, context, cap = '文本', on = true, output = 8192) {
  return { name, id, context, cap, on, output };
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
    ...vendor('团队网关', '', [model('Research', 'research-v2', 64000, '待确认')], true),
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
  providerQuery = '',
  modelQuery = '',
  modelFilter = '全部模型',
  providerTab = 0;
const apiTypes = ['OpenAI Completions', 'OpenAI Responses', 'Anthropic Messages', 'Google Generative AI'];
const directories = ['OpenAI', 'Anthropic'];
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
  const filtered = providers.filter((p) => p.name.toLowerCase().includes(providerQuery.trim().toLowerCase()));
  $('objects').innerHTML =
    [true, false]
      .map((configured) => {
        const list = filtered.filter((p) => p.configured === configured);
        if (!list.length) return '';
        return (
          `<div class="label">${configured ? '已配置' : '其他服务商'}</div>` +
          list
            .map((p) => {
              const state =
                p.configured && !p.on
                  ? '<small>已停用</small>'
                  : p.failed
                    ? '<small class="bad">检查失败</small>'
                    : '';
              return `<button data-act="provider:${providers.indexOf(p)}" class="item ${p === provider ? 'active' : ''}" aria-pressed="${p === provider}">${brand(p)}<span class="clip">${esc(p.name)}</span>${state || `<span class="entryInfo">${configured ? `${p.models.filter((m) => m.on).length} 个模型已启用` : '配置连接'}</span>`}${entryArrow()}</button>`;
            })
            .join('')
        );
      })
      .join('') || empty('没有匹配的服务商');
}
function chooseProvider(p) {
  if (p !== provider) {
    provider = p;
    providerTab = p.configured ? 0 : 1;
    modelQuery = '';
    modelFilter = '全部模型';
  }
  providerList();
  providerDetail();
  openDetail();
}
actions.provider = (i) => {
  if (providers[i] === provider) {
    openDetail();
    return;
  }
  guard(() => chooseProvider(providers[i]));
};
actions.providerTab = (i) => {
  if (Number(i) !== providerTab)
    guard(() => {
      providerTab = Number(i);
      providerDetail();
    });
};
function providerStatus() {
  if (!provider.configured) return '未配置凭据';
  if (!provider.on) return '已停用';
  if (provider.failed) return '<span class="bad">上次连接检查失败</span>';
  return provider.check ? `<span class="ok">●　${provider.check}</span>` : '已配置 · 尚未检查';
}
function providerDetail() {
  $('detail').innerHTML =
    detailTitle(
      brand(provider),
      provider.name,
      providerStatus(),
      sw('启用服务商', provider.on, 'toggleProvider', blocked() || !provider.configured) +
        more('providerMenu', '服务商操作'),
    ) +
    tabs(['模型', '连接配置'], providerTab, 'providerTab') +
    '<div class="scroller" id="providerBody"></div>';
  if (providerTab === 0) showModels();
  else showConnection();
}
actions.toggleProvider = () =>
  guard(() => {
    provider.on = !provider.on;
    providerList();
    providerDetail();
  });
actions.providerMenu = (_, source) => {
  const p = provider;
  const items = [['默认模型设置', () => go('defaults')]];
  if (p.configured)
    items.push(
      [],
      [
        '移除密钥',
        () =>
          guard(() =>
            ask('移除密钥？', `移除后，${p.name} 的模型将不可用。`, '移除密钥', () => {
              p.configured = false;
              p.on = false;
              p.check = '';
              p.failed = false;
              providerTab = 1;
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
const available = (p, m) => p.on && p.configured && m.on && !m.missing;
function showModels() {
  $('providerBody').innerHTML = `<div class="tool">${search('modelSearch', '搜索模型名称或 ID', modelQuery)}
    ${select('modelFilter', '筛选模型', ['全部模型', '已启用', '已停用', '不可用'], modelFilter)}
    ${provider.custom ? btn(icon('refresh') + '刷新目录', 'refresh', '', blocked()) + btn('手动添加', 'addModel', '', blocked()) : ''}</div>
    <div id="modelRows"></div>`;
  $('modelSearch').oninput = (e) => {
    modelQuery = e.target.value;
    modelRows();
  };
  $('modelFilter').onchange = (e) => {
    modelFilter = e.target.value;
    modelRows();
  };
  modelRows();
}
function limitText(n) {
  return n % 1000000 === 0 ? n / 1000000 + 'M' : n % 1000 === 0 ? n / 1000 + 'K' : n.toLocaleString('en-US');
}
function modelRows() {
  const p = provider,
    query = modelQuery.trim().toLowerCase();
  const matches = p.models.filter(
    (m) =>
      (m.name + ' ' + m.id).toLowerCase().includes(query) &&
      (modelFilter === '全部模型' ||
        (modelFilter === '已启用' && m.on) ||
        (modelFilter === '已停用' && !m.on) ||
        (modelFilter === '不可用' && !available(p, m))),
  );
  const area = $('modelRows');
  if (!p.configured) {
    area.innerHTML = empty('配置服务商后即可启用模型', btn('配置连接', 'providerTab:1'));
    return;
  }
  if (scene === '空目录' || !p.models.length) {
    area.innerHTML = empty('暂无模型', p.custom ? btn('手动添加模型', 'addModel', '', blocked()) : '');
    return;
  }
  if (!matches.length) {
    area.innerHTML = empty('没有匹配的模型', btn('清除筛选', 'clearModels', 'link'));
    return;
  }
  area.innerHTML =
    '<div class="model thead"><span>模型名称</span><span>能力</span><span>上下文</span><span>启用</span><span></span></div>' +
    matches
      .map((m) => {
        const i = p.models.indexOf(m);
        return `<div class="model"><div><span class="flex"><b class="clip" title="${esc(m.name)}">${esc(m.name)}</b>${m === defaultModel ? '<span class="defaultMark">默认</span>' : ''}</span>
      <span class="mono clip" title="${esc(m.id)}">${esc(m.id)}</span></div><span class="cap">${m.cap}</span>
      <span title="${m.context} Token">${limitText(m.context)}</span>${sw('启用 ' + m.name, m.on, 'enableModel:' + i, blocked() || !p.on)}${more('modelMenu:' + i, m.name + ' 的操作')}</div>`;
      })
      .join('');
}
actions.clearModels = () => {
  modelQuery = '';
  modelFilter = '全部模型';
  showModels();
};
actions.enableModel = (i) => {
  const m = provider.models[i];
  m.on = !m.on;
  modelRows();
};
actions.modelMenu = (i, source) => {
  const m = provider.models[i];
  const items = [
    [
      '设为默认模型',
      () => {
        defaultModel = m;
        modelRows();
        message('已设为默认模型');
      },
      '',
      blocked() || !available(provider, m) || m === defaultModel,
    ],
    [
      '验证模型',
      () =>
        ask(
          '验证模型？',
          `正式验证会向 ${m.name} 发送一次短文本请求，可能产生费用。此处只演示结果。`,
          '模拟验证',
          () => message(scene === '检查失败' ? '文本验证失败' : '文本验证通过 · 286 ms'),
          false,
        ),
      '',
      blocked() || !available(provider, m),
    ],
    [
      '查看模型详情',
      () =>
        showModal(
          esc(m.name),
          row('模型 ID', `<code>${esc(m.id)}</code>`) +
            row('上下文', m.context) +
            row('最大输出', m.output) +
            row('能力', m.cap) +
            row('来源', m.source || (provider.custom ? '手动配置' : '内置目录')),
          btn('关闭', 'cancel', 'primary'),
        ),
    ],
    [
      '复制模型 ID',
      async () => {
        try {
          await navigator.clipboard.writeText(m.id);
          message('已复制模型 ID');
        } catch {
          showModal('模型 ID', `<pre>${esc(m.id)}</pre>`, btn('关闭', 'cancel'));
        }
      },
    ],
  ];
  if (provider.custom)
    items.push(
      ['编辑模型', () => editModel(m), '', blocked()],
      [],
      [
        '删除模型',
        () =>
          ask('删除模型？', `删除 ${m.name} 的配置，保留历史消息。`, '删除', () => {
            provider.models.splice(i, 1);
            modelRows();
          }),
        'bad',
        blocked(),
      ],
    );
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
  $('probe').textContent = '检查连接';
  dirty = draft.key || ['url', 'api', 'directory'].some((key) => provider[key] !== draft[key]);
  $('connectionSave').hidden = !dirty;
  $('probe').disabled = dirty || blocked() || !provider.configured;
  $('connectionError').textContent = '';
  $('detail').querySelector('.detailTitle small').innerHTML = dirty ? '有未保存的修改' : providerStatus();
  $('probeStatus').textContent = dirty ? '请先保存修改。' : provider.check || '尚未检查';
}
function showConnection() {
  const p = provider,
    off = blocked();
  $('providerBody').innerHTML = `<div class="form" id="connection">
    ${p.custom ? field('服务地址', input('providerUrl', p.url, 'https://example.com/v1', disabled(off))) : ''}
    ${row('API Key', btn(p.configured ? '更换密钥' : '配置密钥', 'key', '', off), p.configured ? '已配置，密钥不会回显。' : '尚未配置密钥。')}
    <label class="choice" id="credential" hidden><input id="demoKey" type="checkbox" ${disabled(off)}>使用示例密钥，不输入真实凭据</label>
    ${row('连接检查', `<button id="probe" data-act="probe" ${disabled(off || !p.configured)}>检查连接</button>`, `<span id="probeStatus">${p.check || '尚未检查'}</span>`)}
    ${p.custom ? `<details><summary>高级配置</summary>${field('接口类型', select('providerApi', '接口类型', apiTypes, p.api, off))}${field('目录协议', select('directory', '目录协议', directories, p.directory, off))}</details>` : ''}
    <div role="alert" class="error" id="connectionError"></div></div>`;
  $('detail').insertAdjacentHTML(
    'beforeend',
    `<div id="connectionSave" hidden class="actions savebar"><small>有未保存的修改</small>${btn('取消', 'cancelConnection', 'plain')}${btn('保存修改', 'saveConnection', 'primary', off)}</div>`,
  );
  $('connection').oninput = connectionChanged;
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
    $('connectionError').textContent = '请输入有效的 HTTP 或 HTTPS 地址，不包含凭据、查询参数或片段。';
    $('providerUrl').focus();
    return;
  }
  if (scene === '保存失败') {
    $('connectionError').textContent = '保存失败，修改已保留。请稍后重试。';
    return;
  }
  if (draft.key && !provider.configured) {
    provider.configured = true;
    provider.on = true;
    if (!provider.custom && !provider.models.length)
      provider.models = directoryExamples(provider).slice(0, 2);
  }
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
