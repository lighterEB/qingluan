// 仅供设计评审。所有操作留在当前页面，不使用本地存储或真实服务。
const $ = (id) => document.getElementById(id);
const esc = (value) =>
  String(value ?? '').replace(
    /[&<>"']/g,
    (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c],
  );
const groups = [
  ['personal', 'appearance', 'shortcuts'],
  ['providers', 'models', 'assistants', 'prompts'],
  ['skills', 'mcp', 'extensions'],
  ['permissions', 'network', 'data'],
  ['about'],
];
const pages = {
  personal: [
    '偏好设置',
    'M3 7h5m4 0h9M3 17h10m4 0h4M8 4h4v6H8zM13 14h4v6h-4z',
    '默认助手 新建对话 工作区 工具权限 发送 后续消息 引导 排队 折叠 上下文 自动压缩 思考',
  ],
  appearance: [
    '外观',
    'M12 3a9 9 0 1 0 0 18h2a2 2 0 0 0 0-4 3 3 0 0 1 0-6h4a3 3 0 0 0 3-3 9 9 0 0 0-9-5 M7 9h.2 M11 6h.2 M16 7h.2 M6 14h.2',
    '主题 字号 深色 浅色 紧凑 思考',
  ],
  shortcuts: ['快捷键', 'M3 5h18v14H3z M6 9h.1 M10 9h.1 M14 9h.1 M18 9h.1 M7 14h10', '键盘 录制 命令面板'],
  providers: [
    '模型服务商',
    'm12 3 10 5-10 5L2 8z M2 12l10 5 10-5 M2 16l10 5 10-5',
    '服务商 API Key 密钥 连接 端点 OpenAI',
  ],
  models: [
    '模型',
    'm12 2 3 7 7 .5-5.5 5L18 22l-6-4-6 4 1.5-7.5L2 9.5 9 9Z',
    '默认模型 思考深度 快速 Fast 继承 上下文 预算 能力 检测',
  ],
  assistants: [
    '助手',
    'M4 7h16v13H4z M12 3v4 M9 12h.1 M15 12h.1 M9 16h6 M2 12v3 M22 12v3',
    '角色 协作 流水线',
  ],
  prompts: ['提示词与规则', 'M6 3h9l4 4v14H6z M9 11h7 M9 15h7', '模板 指令 AGENTS SYSTEM'],
  skills: ['技能', 'm10 4 2.5 6 6 2.5-6 2.5L10 21l-2.5-6-6-2.5 6-2.5z M19 2v6 M16 5h6', 'skill 命令'],
  mcp: ['MCP 服务', 'M8 3v6 M16 3v6 M5 9h14v3a7 7 0 0 1-14 0z M12 19v3', '工具 传输 Stdio Codemode'],
  extensions: ['扩展', 'm12 3 9 5v9l-9 5-9-5V8z M3 8l9 5 9-5 M12 13v9', '安装 包 导入 重载 npm'],
  permissions: ['权限与安全', 'm12 2 8 4v6q0 6-8 10Q4 18 4 12V6z M8 12l3 3 5-6', '审批 信任 工作区 白名单'],
  network: [
    '网络与运行',
    'M3 8q9-9 18 0 M6 12q6-6 12 0 M9 16q3-3 6 0 M12 20h.1',
    'HTTP 代理 缓存 重试 上下文 压缩 网络',
  ],
  data: [
    '数据管理',
    'M4 5c0-4 16-4 16 0v14c0 4-16 4-16 0z M4 5c0 4 16 4 16 0 M4 12c0 4 16 4 16 0',
    '归档 历史 草稿 清理',
  ],
  about: [
    '关于青鸾',
    'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M12 11v5m0-9v.5',
    '状态 诊断 重启 运行环境 连接 脱敏 版本 更新 反馈 许可',
  ],
};
const paths = {
  search: 'M18 10a8 8 0 1 1-16 0 8 8 0 1 1 16 0m-2 6 6 6',
  plus: 'M5 12h14M12 5v14',
  back: 'M20 12H4m7-7-7 7 7 7',
  more: 'M5 12h.3M12 12h.3M19 12h.3',
  theme: 'M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0M12 2v20M15 4v16M18 6v12',
  sliders: 'M3 7h5m4 0h9M3 17h10m4 0h4M8 4h4v6H8zM13 14h4v6h-4z',
  next: 'm9 6 6 6-6 6',
  tick: 'm5 12 4 4L19 6',
  refresh: 'M20 5v6h-6M4 19v-6h6M20 10a8 8 0 0 0-15-2M4 14a8 8 0 0 0 15 2',
};
const icon = (name) =>
  `<svg class="icon glyph-${name}" viewBox="0 0 24 24" aria-hidden="true"><path d="${paths[name] || pages[name][1]}"/></svg>`;
const entryArrow = () => `<span class="entryArrow">${icon('next')}</span>`;
const disabled = (v) => (v ? 'disabled' : '');
const btn = (text, act, kind = '', off = false) =>
  `<button class="${kind}" data-act="${act}" ${disabled(off)}>${text}</button>`;
const more = (act, label) =>
  `<button class="icon" data-act="${act}" aria-label="${esc(label)}" title="${esc(label)}" aria-haspopup="true">•••</button>`;
const sw = (label, on, act, off = false) =>
  `<button class="switch" role="switch" aria-label="${esc(label)}" aria-checked="${on}" data-act="${act}" ${disabled(off)}></button>`;
const search = (id, label, value = '') =>
  `<label class="search">${icon('search')}<input type="search" id="${id}" placeholder="${label}" aria-label="${label}" value="${esc(value)}"></label>`;
const select = (id, label, options, value, off = false) =>
  `<select id="${id}" aria-label="${label}" ${disabled(off)}>${options
    .map((x) => {
      const [v, text] = Array.isArray(x) ? x : [x, x];
      return `<option value="${esc(v)}" ${v === value ? 'selected' : ''}>${esc(text)}</option>`;
    })
    .join('')}</select>`;
const field = (label, control) => `<label class="field"><span>${label}</span>${control}</label>`;
const input = (id, value = '', hint = '', extra = '') =>
  `<input autocomplete="off" id="${id}" value="${esc(value)}" placeholder="${esc(hint)}" ${extra}>`;
const row = (title, control, desc = '') =>
  `<div class="row"><div><strong>${title}</strong>${desc ? `<small>${desc}</small>` : ''}</div>${control}</div>`;
const group = (title, html) =>
  `<section class="group"><h3>${title}</h3><div class="cluster">${html}</div></section>`;
const tabs = (names, index, act) =>
  `<div class="tabs">${names.map((name, i) => `<button aria-pressed="${i === index}" class="tab ${i === index ? 'active' : ''}" data-act="${act}:${i}">${name}</button>`).join('')}</div>`;
const empty = (text, action = '') => `<div class="empty">${text}${action}</div>`;
const actions = {};
const systemDark = matchMedia('(prefers-color-scheme:dark)');
const narrow = matchMedia('(max-width:1079px)');
let page = 'personal',
  scene = '正常',
  theme = '跟随系统',
  detailOpen = false,
  dirty = false;
let toastTimer,
  menuSource,
  menuItems = [],
  onConfirm,
  modalDirty = false;
const offline = () => scene === '断连';
const blocked = () => offline() || scene === '任务中';
function message(text) {
  clearTimeout(toastTimer);
  $('toast').textContent = text;
  $('toast').hidden = false;
  toastTimer = setTimeout(() => ($('toast').hidden = true), 2000);
}
function showModal(title, body, buttons, wide = false) {
  $('toast').hidden = true;
  const box = $('modal');
  box.classList.toggle('wide', wide);
  box.innerHTML = `<h2 id="dialogTitle" class="dialogTitle">${title}</h2><div class="modalBody">${body}<p class="error" role="alert" id="dialogError"></p></div><div class="modalFoot">${buttons}</div>`;
  modalDirty = false;
  if (!box.open) box.showModal();
  box.querySelector('input:not([readonly]),textarea,select,button:not(:disabled)')?.focus();
}
const closeModal = () => {
  $('modal').close();
  $('modal').replaceChildren();
  modalDirty = false;
};
const cancelButton = () => btn('取消', 'cancel', 'plain');
function ask(title, body, label, fn, danger = true, cancel = '取消') {
  $('toast').hidden = true;
  onConfirm = fn;
  $('confirm').innerHTML =
    `<h2 class="dialogTitle" id="confirmTitle">${esc(title)}</h2><div class="modalBody"><p>${esc(body)}</p></div><div class="modalFoot">${btn(cancel, 'stay', 'plain')}${btn(label, 'yes', danger ? 'destructive' : 'primary')}</div>`;
  $('confirm').showModal();
}
actions.yes = () => {
  $('confirm').close();
  onConfirm();
};
actions.stay = () => $('confirm').close();
actions.cancel = () =>
  modalDirty
    ? ask('放弃修改？', '关闭后不会保留本次填写的内容。', '放弃修改', closeModal, true, '继续编辑')
    : closeModal();
function guard(fn) {
  if (!dirty) return fn();
  ask(
    '放弃未保存的修改？',
    '离开后将恢复到上次保存的内容。',
    '放弃修改',
    () => {
      dirty = false;
      draw();
      fn();
    },
    true,
    '继续编辑',
  );
}
function hideMenu() {
  if ($('menu').hidden) return;
  $('menu').hidden = true;
  menuSource?.focus({ preventScroll: true });
}
function menu(source, items) {
  menuSource = source;
  menuItems = items;
  const box = $('menu');
  box.innerHTML = items
    .map(([label, fn, kind, off], i) =>
      label ? btn(label, 'pick:' + i, 'menuOption ' + (kind || ''), off) : '<hr>',
    )
    .join('');
  box.hidden = false;
  const rect = source.getBoundingClientRect();
  box.style.left =
    Math.max(8, Math.min(innerWidth - box.offsetWidth - 8, rect.right - box.offsetWidth)) + 'px';
  box.style.top =
    (rect.bottom + box.offsetHeight + 8 > innerHeight ? rect.top - box.offsetHeight - 4 : rect.bottom + 4) +
    'px';
  box.querySelector('button:enabled')?.focus({ preventScroll: true });
}
actions.pick = (i) => {
  hideMenu();
  menuItems[i][1]();
};
function navigation() {
  const q = $('navSearch').value.trim().toLowerCase();
  $('sections').innerHTML =
    groups
      .map((ids) => {
        const matches = ids.filter((id) => (pages[id][0] + pages[id][2]).toLowerCase().includes(q));
        return matches.length
          ? '<div class="navGroup">' +
              matches
                .map(
                  (id) =>
                    `<button class="navButton ${id === page ? 'active' : ''}" ${id === page ? 'aria-current="page"' : ''} data-act="nav:${id}">${icon(id)}${pages[id][0]}</button>`,
                )
                .join('') +
              '</div>'
          : '';
      })
      .join('') || empty('没有匹配的设置');
}
function go(id) {
  if (page === id && !editingModel) return;
  guard(() => {
    editingModel = null;
    if (id === 'models') resetCatalog();
    page = id;
    detailOpen = false;
    draw();
    $('sections').querySelector('.active')?.scrollIntoView({ block: 'nearest' });
  });
}
actions.nav = go;
function draw() {
  $('toast').hidden = true;
  hideMenu();
  navigation();
  const captions = {
    personal: '设置新对话的默认选项和任务执行时的消息处理方式。',
    appearance: '调整工作台和对话的显示方式。',
    providers: '管理连接、凭据和模型目录。',
    models: '设置默认选项，管理各服务商的模型。',
  };
  $('heading').classList.toggle('fullWidth', !!libraries[page] || page === 'providers');
  $('heading').innerHTML =
    `<div><h1>${pages[page][0]}</h1>${captions[page] ? `<small>${captions[page]}</small>` : ''}</div><div class="actions" id="actions"></div>`;
  const local = ['shortcuts', 'appearance'].includes(page);
  const showScene =
    scene !== '正常' &&
    !local &&
    (offline() ||
      page === 'providers' ||
      page === 'models' ||
      page === 'about' ||
      (scene === '检查失败' && page === 'mcp'));
  const hints = {
    断连: '运行环境已断开，暂时无法保存设置。',
    任务中: '服务商正在执行任务，结束后可修改配置。',
    检查失败: '模拟连接检查和目录请求失败。',
    空目录: '模拟服务商没有返回模型。',
    保存失败: '模拟保存失败，输入的内容将保留。',
  };
  $('banner').hidden = !showScene;
  if (showScene)
    $('banner').innerHTML =
      `<div class="between"><span>${hints[scene]}</span>${btn(offline() ? '重新连接' : '恢复正常', 'resetScene', 'link')}</div>`;
  $('page').replaceChildren();
  if (page === 'models') {
    if (editingModel) showModelDetail();
    else showCatalog();
  } else if (page === 'providers') showProviders();
  else if (libraries[page]) showLibrary();
  else if (page === 'prompts') showPrompts();
  else showPreference();
  $('page').scrollTop = 0;
}
function split(label, query, onSearch) {
  $('page').innerHTML =
    `<div class="split ${detailOpen ? 'opened' : ''}" id="split"><section class="library">${search('objectSearch', '搜索' + label, query)}<div class="list" id="objects"></div></section><section class="detail" id="detail"></section></div>`;
  $('objectSearch').oninput = (e) => onSearch(e.target.value);
}
function detailTitle(mark, title, status, controls = '') {
  return (
    btn(icon('back') + '返回列表', 'list', 'backList link') +
    `<div class="detailTitle flex">${mark}<div class="grow"><h2 title="${esc(title)}">${esc(title)}</h2><small>${status}</small></div>${controls}</div>`
  );
}
function openDetail() {
  detailOpen = true;
  $('split').classList.add('opened');
  if (narrow.matches) $('detail').querySelector('.backList')?.focus();
  else $('objects').querySelector('.active')?.focus({ preventScroll: true });
}
actions.list = () =>
  guard(() => {
    detailOpen = false;
    $('split').classList.remove('opened');
    ($('objects').querySelector('.active') || $('objectSearch')).focus();
  });
function applyTheme(value) {
  theme = value;
  document.documentElement.dataset.theme =
    value === '深色' || (value === '跟随系统' && systemDark.matches) ? 'dark' : 'light';
  syncAppearance();
  if (page === 'appearance' && !$('settingsView').hidden) draw();
}
function startSettings() {
  $('back').innerHTML = icon('back') + '返回应用';
  $('back').onclick = () => guard(returnToWorkbench);
  $('searchSlot').innerHTML = search('navSearch', '搜索设置');
  $('navSearch').oninput = navigation;
  $('navSearch').onkeydown = (e) => {
    if (!e.isComposing && e.key === 'Enter') $('sections').querySelector('button')?.click();
  };
  $('theme').innerHTML = icon('theme');
  $('theme').onclick = () =>
    applyTheme(document.documentElement.dataset.theme === 'dark' ? '浅色' : '深色');
  $('scenes').innerHTML = icon('sliders');
  $('scenes').onclick = () =>
    menu(
      $('scenes'),
      ['正常', '断连', '任务中', '检查失败', '空目录', '保存失败'].map((value) => [
        (scene === value ? '✓ ' : '') + value,
        () => {
          scene = value;
          changeScene();
        },
      ]),
    );
  actions.resetScene = () => {
    scene = '正常';
    changeScene();
  };
  systemDark.onchange = () => {
    if (theme === '跟随系统') applyTheme(theme);
  };
  narrow.onchange = () => {
    if (!$('split')) return;
    if (!narrow.matches) {
      if (document.activeElement.classList.contains('backList')) $('objectSearch').focus();
      return;
    }
    if (dirty || document.activeElement.closest('.detail')) {
      detailOpen = true;
      $('split').classList.add('opened');
    } else if (document.activeElement.closest('.library')) {
      detailOpen = false;
      $('split').classList.remove('opened');
    }
  };
  $('modal').oncancel = (e) => {
    e.preventDefault();
    actions.cancel();
  };
  $('modal').oninput = (event) => {
    if (event.target.type !== 'search') modalDirty = true;
  };
  document.addEventListener('pointerdown', (e) => {
    if (!e.target.closest('#menu')) hideMenu();
  });
  document.addEventListener('click', (e) => {
    const button = e.target.closest('[data-act]');
    if (!button || button.disabled) return;
    const [name, arg] = button.dataset.act.split(':');
    actions[name](arg, button);
  });
  document.addEventListener('keydown', (e) => {
    if (e.isComposing || $('settingsView').hidden) return;
    if (document.querySelector('dialog[open]')) {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 's') e.preventDefault();
      return;
    }
    if (e.key === 'Escape') {
      if (!$('menu').hidden) hideMenu();
      else if (e.target.type === 'search' && e.target.value) return;
      else if (editingModel) actions.modelList();
      else if (narrow.matches && detailOpen && $('split')) actions.list();
    }
    if ((e.metaKey || e.ctrlKey) && e.key === ',') {
      e.preventDefault();
      $('navSearch').focus();
    }
    if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 's') {
      e.preventDefault();
      $('page').querySelector('.savebar .primary:enabled')?.click();
    }
    if (!$('menu').hidden && ['ArrowDown', 'ArrowUp'].includes(e.key)) {
      e.preventDefault();
      const options = [...$('menu').querySelectorAll('button:enabled')];
      options[
        (options.indexOf(document.activeElement) + (e.key === 'ArrowDown' ? 1 : -1) + options.length) %
          options.length
      ]?.focus();
    }
    if (e.key === 'Tab' && !$('menu').hidden) hideMenu();
  });
  window.addEventListener('resize', hideMenu);
  const params = new URLSearchParams(location.search);
  if (Object.hasOwn(pages, params.get('page'))) page = params.get('page');
  $('page').addEventListener('scroll', hideMenu, true);
  applyTheme(
    params.get('theme') === 'dark' ? '深色' : params.get('theme') === 'light' ? '浅色' : '跟随系统',
  );
}
function changeScene() {
  $('scenes').classList.toggle('accent', scene !== '正常');
  if (editingModel && dirty) {
    const draft = readSpecs();
    draw();
    restoreSpecs(draft);
  } else if (page === 'providers' && dirty) {
    const draft = connectionDraft();
    draw();
    restoreConnection(draft);
  } else if (page === 'prompts' && dirty) {
    const value = $('rules').value;
    draw();
    $('rules').value = value;
    rulesChanged();
  } else draw();
}
