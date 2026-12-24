let editingModel = null;
let catalogOwner = null,
  modelQuery = '',
  modelFilter = '全部模型',
  catalogScroll = 0;
const limitText = (n) =>
  n % 1000000 === 0 ? n / 1000000 + 'M' : n % 1000 === 0 ? n / 1000 + 'K' : n.toLocaleString('en-US');
const catalog = () =>
  providers.flatMap((p) => p.models.map((m) => ({ p, m, label: m.name + ' · ' + p.name })));
const availableModels = () => catalog().filter(({ p, m }) => available(p, m));
function resetCatalog(owner = null) {
  catalogOwner = owner;
  modelQuery = '';
  modelFilter = '全部模型';
  catalogScroll = 0;
}
function openCatalog(owner = null) {
  resetCatalog(owner);
  page = 'models';
  editingModel = null;
  detailOpen = false;
  draw();
  if (owner) $('collection').scrollIntoView({ block: 'start' });
}
function effectiveDefault() {
  return defaultModel ?? availableModels()[0]?.m;
}
function defaults() {
  const models = availableModels();
  const index = models.findIndex((x) => x.m === defaultModel);
  const missing = !!defaultModel && index === -1;
  const entry = effectiveDefault();
  const values = [['-1', '自动选择可用模型'], ...models.map((x, i) => [String(i), x.label])];
  if (missing) values.unshift(['missing', defaultModel.name + ' · 不可用']);
  const picker = select(
    'defaultPicker',
    '默认模型',
    values,
    missing ? 'missing' : String(index),
    blocked(),
  );
  let html = row(
    '默认模型',
    picker,
    missing ? '<span class="bad">指定的模型不可用，请重新选择。</span>' : '会话和助手未指定模型时使用。',
  );
  if (!missing && entry) {
    const levels = entry.levels;
    if (levels.length > 1) {
      const depth = depthFor(entry, null);
      html += row(
        '默认思考深度',
        `<div class="defaultDepth"><input type="range" id="defaultDepth" aria-label="默认思考深度" aria-valuetext="${depth}" min="0" max="${levels.length - 1}" value="${levels.indexOf(depth)}" ${disabled(blocked())}><output for="defaultDepth" id="depthName">${depth}</output></div>`,
      );
    }
    if (entry.fast)
      html += row(
        '默认运行速度',
        select(
          'defaultSpeed',
          '默认运行速度',
          ['默认', '快速'],
          entry.preferFast ? '快速' : '默认',
          blocked(),
        ),
        '快速模式可能增加费用。',
      );
    const budgets = [
      ['0', `自动 · ${limitText(entry.context)}`],
      ...[32000, 64000, 128000, 200000, 256000, 400000, 512000]
        .filter((n) => n < entry.context)
        .map((n) => [String(n), limitText(n)]),
    ];
    html += row(
      '默认上下文预算',
      select('defaultBudget', '默认上下文预算', budgets, String(entry.preferBudget || 0), blocked()),
      '仅用于此模型，不改变模型上限。',
    );
  }
  return group('默认配置', html);
}
function showCatalog() {
  const owners = [
    ['-1', '全部服务商'],
    ...providers.flatMap((p, i) => (p.models.length ? [[String(i), p.name]] : [])),
  ];
  $('actions').innerHTML = btn('管理服务商', 'nav:providers');
  $('page').innerHTML =
    `<div class="content">${defaults()}<section id="collection"><h3>模型管理</h3><div class="tool">${search('modelSearch', '搜索模型、ID 或服务商', modelQuery)}${select('owner', '按服务商筛选', owners, String(providers.indexOf(catalogOwner)))}${select('modelFilter', '筛选模型', ['全部模型', '已启用', '已停用', '不可用'], modelFilter)}</div><div id="modelRows"></div></section></div>`;
  $('defaultPicker').onchange = (e) => {
    defaultModel = availableModels()[Number(e.target.value)]?.m ?? null;
    draw();
  };
  if ($('defaultDepth'))
    $('defaultDepth').oninput = ({ target }) => {
      prefs.depth = effectiveDefault().levels[target.value];
      $('depthName').textContent = prefs.depth;
      target.setAttribute('aria-valuetext', prefs.depth);
    };
  if ($('defaultBudget'))
    $('defaultBudget').onchange = (e) => (effectiveDefault().preferBudget = Number(e.target.value));
  if ($('defaultSpeed'))
    $('defaultSpeed').onchange = (e) => (effectiveDefault().preferFast = e.target.value === '快速');
  $('modelSearch').oninput = (e) => {
    modelQuery = e.target.value;
    modelRows();
  };
  $('owner').onchange = (e) => {
    catalogOwner = providers[e.target.value] ?? null;
    modelRows();
  };
  $('modelFilter').onchange = (e) => {
    modelFilter = e.target.value;
    modelRows();
  };
  modelRows();
}
function modelRows() {
  const query = modelQuery.trim().toLowerCase();
  const rows = catalog()
    .map(({ p, m, label }, i) => {
      if (catalogOwner && catalogOwner !== p) return '';
      if (!(label + ' ' + m.id).toLowerCase().includes(query)) return '';
      if (
        (modelFilter === '已启用' && !m.on) ||
        (modelFilter === '已停用' && m.on) ||
        (modelFilter === '不可用' && available(p, m))
      )
        return '';
      const status = m === defaultModel ? '<span class="defaultMark">默认</span>' : '';
      const info = !p.on || !p.configured ? '服务商不可用' : m.cap + (m.fast ? ' · 快速' : '');
      return `<div class="catalogRow">${btn(`${brand(p)}<span class="clip"><b>${esc(m.name)}</b><small class="clip">${esc(p.name)} · ${esc(m.id)}</small></span>${status}<span class="cap">${info}</span><span>${limitText(m.context)}</span>`, 'specs:' + i, 'modelName plain')}${sw('启用 ' + m.name, m.on, 'enableModel:' + i, blocked() || !p.on)}${more('modelMenu:' + i, m.name + ' 的操作')}</div>`;
    })
    .join('');
  $('modelRows').innerHTML =
    scene === '空目录'
      ? empty('暂无模型')
      : rows
        ? `<div class="cluster">${rows}</div>`
        : empty('没有匹配的模型', btn('清除筛选', 'clearModels', 'link'));
}
function redrawCatalog() {
  const top = $('page').scrollTop;
  draw();
  $('page').scrollTop = top;
}
actions.clearModels = () => {
  resetCatalog();
  redrawCatalog();
};
actions.enableModel = (i) => {
  const { m } = catalog()[i];
  m.on = !m.on;
  redrawCatalog();
};
actions.specs = (i) => {
  const { p, m } = catalog()[i];
  catalogScroll = $('page').scrollTop;
  editingModel = { p, m };
  draw();
};
actions.modelList = () =>
  guard(() => {
    editingModel = null;
    draw();
    $('page').scrollTop = catalogScroll;
  });
actions.modelMenu = (i, source) => {
  const { p, m } = catalog()[i];
  const items = [
    [
      '设为默认模型',
      () => {
        defaultModel = m;
        redrawCatalog();
        message('已设为默认模型');
      },
      '',
      blocked() || !available(p, m) || m === defaultModel,
    ],
    ['模型配置与检测', () => actions.specs(i)],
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
  if (p.custom)
    items.push(
      [],
      [
        '删除模型',
        () =>
          ask('删除模型？', `删除 ${m.name} 的配置，保留历史消息。`, '删除', () => {
            p.models.splice(p.models.indexOf(m), 1);
            if (!p.models.length) catalogOwner = null;
            redrawCatalog();
          }),
        'bad',
        blocked(),
      ],
    );
  menu(source, items);
};
