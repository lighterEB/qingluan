// 设置与输入框使用相同的模型对象，名称只用于显示，不能用作选择键。
function selectedModel(session) {
  return (
    session.override ??
    session.role.model ??
    defaultModel ??
    availableModels()[0]?.m
  );
}
function canSubmit() {
  if (busy()) return true;
  const selected = selectedModel(current);
  return (
    assistants.includes(current.role) &&
    current.role.primary &&
    availableModels().some(({ m }) => m === selected)
  );
}
function depthFor(entry, level) {
  if (!entry?.levels.length) return '';
  if (entry.levels.includes(level)) return level;
  return entry.levels.includes(prefs.depth) ? prefs.depth : entry.levels[0];
}
function resolveConfig() {
  if (busy()) return last().config;
  const entry = selectedModel(current);
  return {
    model: entry,
    role: current.role,
    level: depthFor(entry, current.level),
    fast: !!entry?.fast && (current.fast ?? entry.preferFast ?? false),
    policy: current.policy ?? prefs.policy,
    limit: current.limit ?? entry?.preferBudget ?? 0,
  };
}
function turnConfig() {
  const config = resolveConfig();
  return { ...config, model: { ...config.model }, role: { ...config.role } };
}
function budget() {
  const config = resolveConfig();
  return config.limit || config.model?.context || 0;
}
function resetOptions(session) {
  session.level = null;
  session.fast = null;
  session.limit = null;
}
function refreshSelection() {
  renderComposer();
  renderBar();
  renderPanel();
}
menus.model = () => {
  const selected = selectedModel(current);
  const choices = availableModels();
  const options = choices
    .map(({ m, p }, i) =>
      option(
        `<span title="${esc(m.id)}">${esc(m.name)}</span><small>${esc(p.name)}</small>`,
        'model',
        i,
        selected === m,
      ),
    )
    .join('');
  const filter =
    choices.length > 8
      ? '<input type="search" id="filterModels" aria-label="搜索模型或服务商" placeholder="搜索模型或服务商">'
      : '<h4>选择模型</h4>';
  const follow = current.override
    ? option(icon('undo') + '跟随助手默认', 'model', 'default')
    : '';
  const limits = choices.some((x) => x.m === selected)
    ? option(
        icon('layers') + '上下文预算' + `<small>${units(budget())}</small>`,
        'spec',
      )
    : '';
  return `${filter}<div class="modelChoices">${options}<small id="noModels" ${choices.length ? 'hidden' : ''}>暂无可用模型</small></div><hr>${follow}${limits}${option(icon('settings') + '管理模型', 'manage')}`;
};
popup.addEventListener('input', (event) => {
  if (event.target.id !== 'filterModels') return;
  const query = event.target.value.trim().toLowerCase();
  const rows = popup.querySelectorAll('.modelChoices button');
  for (const row of rows)
    row.hidden = !(row.textContent + row.firstElementChild.title)
      .toLowerCase()
      .includes(query);
  $('noModels').hidden = [...rows].some((row) => !row.hidden);
  positionMenu();
});
actions.model = (value) => {
  const previous = selectedModel(current);
  current.override =
    value === 'default' ? null : availableModels()[Number(value)].m;
  if (selectedModel(current) !== previous) resetOptions(current);
  refreshSelection();
};
function syncAppearance() {
  const dark = document.documentElement.dataset.theme === 'dark';
  document.documentElement.classList.toggle('dark', dark);
  document.documentElement.classList.toggle('wrapCode', prefs.wrapCode);
  document.documentElement.style.setProperty(
    '--code-size',
    { 小: 12, 标准: 13, 大: 14 }[prefs.codeFont] + 'px',
  );
  document.querySelector('#rail [data-action=toggleTheme]').innerHTML = icon(
    dark ? 'sun' : 'moon',
  );
  document.documentElement.style.setProperty(
    '--message-size',
    { 小: 13, 标准: 14, 大: 15 }[prefs.font] + 'px',
  );
}
const sheets = [
  ...document.querySelectorAll('link[rel=stylesheet],style[media]'),
].map((sheet) => ({ sheet, settings: sheet.media === 'not all' }));
function switchView(settings) {
  $('toast').hidden = true;
  $('workbench').hidden = settings;
  $('settingsView').hidden = !settings;
  for (const item of sheets)
    item.sheet.media = item.settings === settings ? 'all' : 'not all';
}
let savedSelection;
function openSettings(manage) {
  closeMenu();
  savedSelection = new Map(
    [...sessions, blank].map((s) => [s, selectedModel(s)]),
  );
  switchView(true);
  $('navSearch').value = '';
  const selected = selectedModel(current);
  detailOpen = false;
  editingModel = null;
  if (manage) {
    page = 'models';
    resetCatalog();
    editingModel = catalog().find(({ m }) => m === selected) ?? null;
  } else if (page === 'models') resetCatalog();
  draw();
  $('back').focus();
}
actions.settings = () => openSettings(false);
actions.manage = () => openSettings(true);
function returnToWorkbench() {
  hideMenu();
  for (const [session, previous] of savedSelection) {
    const entry = selectedModel(session);
    if (entry !== previous) resetOptions(session);
    if (!entry?.fast) session.fast = null;
    if (!entry?.levels.includes(session.level)) session.level = null;
    if (!entry || session.limit > entry.context) session.limit = null;
  }
  savedSelection = null;
  editingModel = null;
  switchView(false);
  syncAppearance();
  render();
  composerField.focus({ preventScroll: true });
}
