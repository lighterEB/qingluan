function statusMark(session) {
  const [glyph, label] = statuses[session.status];
  return `<span class="mark ${session.status}" title="${label}" aria-label="${label}">${icon(glyph)}</span>`;
}
const folded = new Set();
function renderNav() {
  const query = $('filter').value.trim().toLowerCase();
  const groups = ['待处理', ...spaces];
  $('sessions').innerHTML =
    groups
      .map((name, index) => {
        const items = sessions.filter((item) => {
          const pending = ['approval', 'failed'].includes(item.status);
          return (
            (pending ? 0 : item.group + 1) === index &&
            `${item.title} ${spaces[item.group]}`.toLowerCase().includes(query)
          );
        });
        if (!items.length) return '';
        const expanded = query || !folded.has(index);
        const label =
          icon(['layers', 'folder', 'folder', 'chat'][index]) +
          name +
          icon(expanded ? 'caret' : 'right');
        const rows = items
          .map(
            (session) =>
              `<button data-action="select" data-value="${sessions.indexOf(session)}" class="session ${current === session ? 'chosen' : ''}">${statusMark(session)}<span>${escapeText(session.title)}</span>${session.pending.length ? `<small>${session.pending.length} 待选</small>` : session.draft ? '<small>草稿</small>' : ''}</button>`,
          )
          .join('');
        return `<section><button class="group" data-action="group" data-value="${index}">${label}</button>${expanded ? rows : ''}</section>`;
      })
      .join('') || '<p>没有匹配的会话</p>';
}
function renderBar() {
  const collapsed = document.body.classList.contains('collapsed');
  const prefix = collapsed
    ? tool('panel', '展开侧栏', 'collapse') + tool('new', '新建对话', 'launch')
    : '';
  const home = current === blank;
  const state = home ? '' : statusMark(current);
  const crumb = home
    ? ''
    : `<span class="crumb">${spaces[current.group]}　/</span>`;
  const amount = current.usage === null || !budget() ? '未知' : percent() + '%';
  const context = `<button data-action="panel" data-value="上下文" title="上下文占用 · ${amount}"><i class="meter" style="--load:${percent()}%"></i>${amount}</button>`;
  const changes =
    current.group === 1
      ? `<button data-action="panel" data-value="变更">${icon('branch')}变更</button>`
      : '';
  const right = home
    ? ''
    : changes +
      (prefs.showUsage ? context : '') +
      tool('side', '检视器', 'panel', 'data-value="文件"');
  $('bar').innerHTML =
    `${prefix}${crumb}<strong>${escapeText(current.title)}</strong>${state}<span class="grow"></span>${right}${collapsed ? tool('settings', '设置', 'settings') : ''}${menuButton('demo', '演示场景', icon('play'))}`;
}
function render(follow = false) {
  const home = current === blank;
  $('stage').classList.toggle('home', home);
  $('welcome').hidden = $('suggestions').hidden = !home;
  $('reading').hidden = home;
  $('offline').hidden = !offline();
  renderBar();
  renderTray();
  renderComposer();
  if (home) panel.hidden = true;
  else {
    renderFlow(follow);
    renderPanel();
  }
}
function switchTo(session) {
  selectedFile = '';
  panel.hidden = true;
  current = session;
  render();
}
actions.select = (value) => switchTo(sessions[value]);
actions.launch = () => switchTo(blank);
actions.group = (value) => {
  const i = Number(value);
  if (folded.has(i)) folded.delete(i);
  else folded.add(i);
  renderNav();
};
actions.collapse = () => {
  document.body.classList.toggle('collapsed');
  renderBar();
};
actions.toggleTheme = () =>
  applyTheme(
    document.documentElement.dataset.theme === 'dark' ? '浅色' : '深色',
  );
actions.connection = () => {
  scene = offline() ? '正常' : '断连';
  render();
};
menus.demo = () => `<h4>青鸾 · 示例数据</h4>
 ${current.status === 'running' && !offline() ? option(icon('play') + '推进一次执行', 'advance') : ''}
 ${option(icon('new') + '发射台', 'launch')}
 ${option(icon('steer') + '发送后选择', 'scene', 'decision')}
 ${option(icon('queue') + '引导与排队', 'scene', 'queue')}
 ${option(icon('shield') + '等待审批', 'scene', 'approval')}
 ${option(icon('link') + '链接与来源', 'scene', 'links')}
 ${option(icon('layers') + '上下文构成', 'scene', 'context')}
 ${option(icon('alert') + '失败与重试', 'scene', 'error')}
 <hr>${option(icon('branch') + (offline() ? '恢复连接' : '模拟断连'), 'connection')}
 ${option(icon('moon') + '切换明暗主题', 'toggleTheme')}`;
actions.scene = (name) => {
  const target = new URL(location.href);
  target.searchParams.set('mode', name);
  target.searchParams.set(
    'theme',
    document.documentElement.classList.contains('dark') ? 'dark' : 'light',
  );
  window.open(target.href, '_blank', 'noopener,noreferrer');
};
$('filter').oninput = renderNav;
document.addEventListener('keydown', (event) => {
  if (event.key === 'Tab') document.body.classList.add('keyboard');
  if (event.isComposing || $('wbModal').open || $('workbench').hidden) return;
  if ((event.metaKey || event.ctrlKey) && event.key === ',') {
    event.preventDefault();
    actions.settings();
    return;
  }
  if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 'n') {
    event.preventDefault();
    closeMenu();
    actions.launch();
  }
});
document.addEventListener('pointerdown', () =>
  document.body.classList.remove('keyboard'),
);
startSettings();
render(true);
if (!mode || mode === 'settings' || params.has('page')) actions.settings();
if (mode === 'context') actions.panel('上下文');
if (mode === 'depth') toggleMenu(document.querySelector('[data-menu=depth]'));
