const input = $('message');
function menuButton(menu, label, contents, disabled = false) {
  return `<button data-menu="${menu}" aria-expanded="false" title="${label}" aria-label="${label}" ${disabled ? 'disabled' : ''}>${contents}</button>`;
}
function renderComposer() {
  const home = current === blank;
  const fixed = busy() || offline;
  const active = model();
  const depth = active.levels.length
    ? menuButton(
        'depth',
        '思考深度',
        `${icon('brain')}<span>${current.level}</span>`,
        fixed,
      )
    : '';
  const fast = active.fast
    ? `<button data-action="fast" aria-label="快速模式" aria-pressed="${current.fast}" title="快速模式 · 可能增加费用" ${fixed ? 'disabled' : ''}>${icon('bolt')}${current.fast ? '快速' : ''}</button>`
    : '';
  $('controls').innerHTML =
    menuButton('attach', '添加引用或提示', icon('plus'), busy()) +
    `<i></i>${menuButton('model', '选择模型', `${active.name}${icon('caret')}`, fixed)}${depth}${fast}<span class="grow"></span>` +
    (busy()
      ? tool('stop', '停止任务', 'stop', locked() ? 'disabled' : '')
      : '') +
    tool('send', '发送', 'send');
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
      '选择助手',
      avatar(current.role) + assistants[current.role][1] + icon('caret'),
      fixed,
    ) +
    menuButton(
      'policy',
      '工具审批',
      icon('shield') + current.policy + icon('caret'),
      fixed,
    ) +
    (busy()
      ? '<span class="grow"></span><small>发送后选择引导或排队</small>'
      : '');
  input.placeholder = home
    ? '描述任务，输入 / 选择提示，@ 引用工作区文件'
    : busy()
      ? '补充要求，或输入下一项任务…'
      : '继续对话…';
  input.value = current.draft;
  fitInput();
  if (home) renderSuggestions();
}
function renderSuggestions() {
  $('suggestions').innerHTML =
    `<div class="promptRow">${prompts.map(([glyph, name], i) => option(icon(glyph) + name, 'prompt', i)).join('')}</div>
  <div class="sectionLabel">常用助手<span class="grow"></span>${menuButton('role', '查看全部助手', '全部助手' + icon('right'))}</div>
  <div id="favorites">${assistants
    .slice(0, 4)
    .map(([, name, hint], i) =>
      option(
        `${avatar(i)}<span>${name}<small>${hint}</small></span>`,
        'role',
        i,
        current.role === i,
      ),
    )
    .join('')}</div>`;
}
function fitInput() {
  input.style.height = 'auto';
  input.style.height = `${input.scrollHeight}px`;
  $('controls').querySelector('[data-action="send"]').disabled =
    locked() || !input.value.trim();
  if (current !== blank) sizePanel();
}
function appendDraft(text) {
  current.draft = [current.draft, text].filter(Boolean).join('\n\n');
  renderComposer();
  input.focus();
  input.setSelectionRange(input.value.length, input.value.length);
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
  input.focus();
};
actions.removeRef = () => actions.ref('');
actions.prompt = (index) => {
  if (current.draft === '/') current.draft = '';
  appendDraft(prompts[index][2]);
};
menus.role = () =>
  assistants
    .map(([, name], i) =>
      option(avatar(i) + name, 'role', i, current.role === i),
    )
    .join('');
actions.role = (value) => {
  current.role = Number(value);
  renderComposer();
};
menus.policy = () =>
  ['每次询问', '自动审批', '主代理自动审批']
    .map((name) =>
      option(icon('shield') + name, 'policy', name, current.policy === name),
    )
    .join('');
actions.policy = (value) => {
  current.policy = value;
  renderComposer();
};
menus.model =
  () => `<h4>选择模型</h4>${models.map((item, i) => option(`${item.name}<small>${item.provider}</small>`, 'model', i, i === current.model)).join('')}
  <hr>${option(icon('settings') + '模型能力与上下文', 'spec')}`;
actions.model = (value) => {
  if (Number(value) === current.model) return;
  current.model = Number(value);
  current.limit = 0;
  current.fast = false;
  current.level = model().levels.includes(current.level)
    ? current.level
    : model().levels[0] || '';
  renderComposer();
  renderBar();
  renderPanel();
};
menus.depth = () => {
  const levels = model().levels;
  const position = levels.indexOf(current.level);
  return `<div class="depth"><b>思考深度</b><output>${current.level}</output>
    <input type="range" min="0" max="${levels.length - 1}" value="${position}" aria-label="思考深度" aria-valuetext="${current.level}">
    <div>${levels.map((level, i) => `<button data-action="level" data-stay data-value="${i}" aria-pressed="${i === position}">${level}</button>`).join('')}</div>
    <button data-action="level" data-value="${levels.indexOf('标准')}">${icon('undo')}恢复助手默认</button></div>`;
};
actions.level = (value) => {
  current.level = model().levels[value];
  document.querySelector('[data-menu=depth] span').textContent = current.level;
  const slider = popup.querySelector('input');
  slider.value = value;
  slider.setAttribute('aria-valuetext', current.level);
  popup.querySelector('output').textContent = current.level;
  popup
    .querySelectorAll('[data-stay]')
    .forEach((button) =>
      button.setAttribute(
        'aria-pressed',
        button.dataset.value === String(value),
      ),
    );
};
popup.addEventListener('input', (event) => {
  if (event.target.type === 'range') actions.level(event.target.value);
});
actions.fast = () => {
  if (current.fast) {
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
input.addEventListener('input', () => {
  const hadDraft = Boolean(current.draft);
  current.draft = input.value;
  if (hadDraft !== Boolean(current.draft)) renderNav();
  fitInput();
  if (busy()) return;
  if (input.value === '/' || input.value === '@') {
    if (input.value === '@' && current.group !== 1) {
      notify('请先选择有示例文件的「拾光相册」工作区。');
      return;
    }
    toggleMenu(document.querySelector('[data-menu=attach]'));
  }
});
input.addEventListener('keydown', (event) => {
  if (
    event.key !== 'Enter' ||
    event.isComposing ||
    event.keyCode === 229 ||
    event.shiftKey
  )
    return;
  event.preventDefault();
  if (!event.repeat) actions.send();
});
