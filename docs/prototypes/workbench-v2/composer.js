const composerField = $('message');
function menuButton(menu, label, contents, off = false) {
  return `<button data-menu="${menu}" aria-expanded="false" title="${esc(label)}" aria-label="${esc(label)}" ${disabled(off)}>${contents}</button>`;
}
function renderComposer() {
  const home = current === blank;
  const fixed = busy() || offline();
  const { model: entry, role, policy, level, fast } = resolveConfig();
  const available = canSubmit();
  const depth =
    available && entry?.levels.length > 1
      ? menuButton(
          'depth',
          '思考深度',
          `${icon('brain')}<span>${level}</span>`,
          fixed,
        )
      : '';
  const speed =
    available && entry?.fast
      ? `<button data-action="fast" aria-label="快速模式" aria-pressed="${fast}" title="快速模式 · 可能增加费用" ${disabled(fixed)}>${icon('bolt')}${fast ? '快速' : ''}</button>`
      : '';
  const modelName = entry?.name || '选择模型';
  const modelButton = menuButton(
    'model',
    `选择模型 · ${modelName}`,
    `<span>${esc(modelName)}</span>${icon('caret')}`,
    fixed,
  );
  $('controls').innerHTML =
    menuButton('attach', '添加引用或提示', icon('plus'), busy()) +
    `<i></i>${modelButton}${depth}${speed}<span class="grow"></span><span id="primaryAction"></span>`;
  $('attachments').innerHTML = current.ref
    ? `<span>${icon('file')}${current.ref}${tool('close', '移除引用', 'removeRef')}</span>`
    : '';
  const space = home
    ? menuButton(
        'space',
        '选择工作区',
        `${icon('folder')}${current.group === 2 ? '选择工作区' : spaces[current.group]}${icon('caret')}`,
      )
    : '';
  $('scope').innerHTML =
    space +
    menuButton(
      'role',
      `选择助手 · ${role.name}`,
      avatar(role) + `<span>${esc(role.name)}</span>` + icon('caret'),
      fixed,
    ) +
    menuButton(
      'policy',
      '工具审批',
      icon('shield') + policy + icon('caret'),
      fixed,
    ) +
    (busy()
      ? `<span class="grow"></span><small>${prefs.followUp === '发送后选择' ? '发送后选择引导或排队' : '发送后' + prefs.followUp}</small>`
      : '');
  composerField.placeholder = home
    ? '描述任务，输入 / 选择提示，@ 引用工作区文件'
    : busy()
      ? '补充要求，或输入下一项任务…'
      : '继续对话…';
  composerField.value = current.draft;
  fitInput();
  if (home) renderSuggestions();
}
function renderSuggestions() {
  const favorites = assistants.filter((a) => a.primary).slice(0, 4);
  const cards = favorites
    .map((role) =>
      option(
        `${avatar(role)}<span>${esc(role.name)}<small>${specialties[role.avatar] || '自定义助手'}</small></span>`,
        'selectRole',
        assistants.indexOf(role),
        role === current.role,
      ),
    )
    .join('');
  $('suggestions').innerHTML =
    `<div class="promptRow">${prompts.map(([glyph, name], i) => option(icon(glyph) + name, 'prompt', i)).join('')}</div>` +
    (cards
      ? `<div class="sectionLabel">常用助手<span class="grow"></span>${menuButton('role', '查看全部助手', '全部助手' + icon('right'))}</div><div id="favorites">${cards}</div>`
      : '');
}
function imageBlocked() {
  return (
    current.ref === '示例图片' &&
    selectedModel(current)?.inputType !== '文本和图片'
  );
}
function sendDisabled() {
  return locked() || !current.draft.trim() || !canSubmit() || imageBlocked();
}
function updatePrimary() {
  const writing = !!current.draft.trim();
  const stopping = current.status === 'stopping';
  const stop = busy() && (!writing || stopping);

  const task = $('taskControls');
  $('primaryAction').innerHTML = stop
    ? tool(
        'stop',
        stopping ? '正在停止' : '停止任务',
        'stop',
        disabled(locked()),
      )
    : tool('send', '发送', 'send', disabled(sendDisabled()));
  if (!canSubmit()) {
    const roleMissing =
      !current.role.primary || !assistants.includes(current.role);
    task.innerHTML = roleMissing
      ? '当前助手不可用，请切换助手。'
      : '所选模型不可用，请切换模型或打开设置。';
    task.innerHTML += '<button data-action="settings">设置</button>';
  } else if (imageBlocked()) {
    task.textContent = '此模型未配置图片输入，请移除图片或切换模型。';
  } else if (busy() && !stop) {
    task.innerHTML = `<span>${offline() ? '执行状态待确认' : statuses[current.status][1]}</span><button data-action="stop" ${disabled(locked())}>停止任务</button>`;
  } else task.replaceChildren();
}
function fitInput() {
  composerField.style.height = 'auto';
  composerField.style.height = `${composerField.scrollHeight}px`;
  updatePrimary();
  if (current !== blank) sizePanel();
}
function appendDraft(text) {
  current.draft = [current.draft, text].filter(Boolean).join('\n\n');
  renderComposer();
  composerField.focus();
  composerField.setSelectionRange(
    composerField.value.length,
    composerField.value.length,
  );
}
menus.space = () =>
  spaces
    .map((name, i) =>
      option(
        icon(i === 2 ? 'chat' : 'folder') + name,
        'space',
        i,
        current.group === i,
      ),
    )
    .join('');
actions.space = (value) => {
  current.group = Number(value);
  current.ref = '';
  renderComposer();
};
menus.attach = () =>
  (canSubmit() && selectedModel(current)?.inputType === '文本和图片'
    ? option(icon('plus') + '添加示例图片', 'ref', '示例图片')
    : '') +
  `<h4>快捷提示</h4>${prompts.map(([glyph, name], i) => option(icon(glyph) + name, 'prompt', i)).join('')}` +
  (current.group === 1
    ? `<h4>引用文件</h4>${Object.keys(files)
        .map((name) => option(icon('file') + name, 'ref', name))
        .join('')}`
    : '');
actions.ref = (name) => {
  if (current.draft === '@') current.draft = '';
  current.ref = name;
  renderComposer();
  composerField.focus();
};
actions.removeRef = () => actions.ref('');
actions.prompt = (index) => {
  if (current.draft === '/') current.draft = '';
  appendDraft(prompts[index][2]);
};
menus.role = () =>
  assistants
    .map((role, i) =>
      role.primary
        ? option(
            avatar(role) + esc(role.name),
            'selectRole',
            i,
            current.role === role,
          )
        : '',
    )
    .join('') || '<h4>暂无可用助手</h4>';
actions.selectRole = (value) => {
  const previous = selectedModel(current);
  current.role = assistants[Number(value)];
  if (previous !== selectedModel(current)) resetOptions(current);
  refreshSelection();
};
menus.policy = () =>
  ['每次询问', '自动审批', '主代理自动审批']
    .map((name) =>
      option(
        icon('shield') + name,
        'selectPolicy',
        name,
        resolveConfig().policy === name,
      ),
    )
    .join('');
actions.selectPolicy = (value) => {
  current.policy = value;
  renderComposer();
};
menus.depth = () => {
  const {
    model: { levels },
    level,
  } = resolveConfig();
  const position = levels.indexOf(level);
  return `<div class="depth"><b>思考深度</b><output>${level}</output>
    <input type="range" min="0" max="${levels.length - 1}" value="${position}" aria-label="思考深度" aria-valuetext="${level}">
    <div>${levels.map((item, i) => `<button data-action="level" data-stay data-value="${i}" aria-pressed="${i === position}">${item}</button>`).join('')}</div>
    <button data-action="level" data-value="default">${icon('undo')}跟随默认设置</button></div>`;
};
actions.level = (value) => {
  const { levels } = selectedModel(current);
  current.level = value === 'default' ? null : levels[value];
  const level = resolveConfig().level;
  document.querySelector('[data-menu=depth] span').textContent = level;
  const slider = popup.querySelector('input');
  slider.value = levels.indexOf(level);
  slider.setAttribute('aria-valuetext', level);
  popup.querySelector('output').textContent = level;
  popup
    .querySelectorAll('[data-stay]')
    .forEach((button) =>
      button.setAttribute(
        'aria-pressed',
        button.dataset.value === slider.value,
      ),
    );
};
popup.addEventListener('input', (event) => {
  if (event.target.type === 'range') actions.level(event.target.value);
});
actions.fast = () => {
  if (resolveConfig().fast) {
    current.fast = false;
    renderComposer();
    return;
  }
  dialog(
    '开启快速模式？',
    '<p>优先处理请求，可能增加费用。思考深度保持不变。</p><footer><button data-action="close">取消</button><button class="primary" data-action="enableFast">开启快速模式</button></footer>',
  );
};
actions.enableFast = () => {
  actions.close();
  current.fast = true;
  renderComposer();
};
composerField.addEventListener('input', () => {
  const hadDraft = Boolean(current.draft);
  current.draft = composerField.value;
  if (hadDraft !== Boolean(current.draft)) renderNav();
  fitInput();
  if (busy()) return;
  if (current.draft === '/' || current.draft === '@') {
    if (current.draft === '@' && current.group !== 1) {
      notify('请先选择有示例文件的「拾光相册」工作区。');
      return;
    }
    toggleMenu(document.querySelector('[data-menu=attach]'));
  }
});
composerField.addEventListener('keydown', (event) => {
  if (
    event.key !== 'Enter' ||
    event.isComposing ||
    event.keyCode === 229 ||
    event.shiftKey ||
    (prefs.sendKey !== 'Enter' && !event.metaKey && !event.ctrlKey)
  )
    return;
  event.preventDefault();
  if (!event.repeat) actions.send();
});
