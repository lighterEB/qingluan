const panel = $('inspector');
let panelTab = '上下文';
let selectedFile = '';
let panelTrigger;
function units(n) {
  return n >= 1000000
    ? n / 1000000 + 'M'
    : n >= 1000
      ? n / 1000 + 'K'
      : String(n);
}
function percent() {
  return budget() ? Math.round((current.usage / budget()) * 100) : 0;
}
function sizePanel() {
  if (!panel.hidden)
    panel.style.setProperty('--dock', `${$('dock').offsetHeight + 18}px`);
}
new ResizeObserver(sizePanel).observe($('dock'));
function contextView() {
  const used = current.usage;
  const available = budget();
  const known = used !== null && available > 0;
  const parts = [
    ['历史对话', 0.5],
    ['工具结果', 0.25],
    ['系统提示词', 0.15],
    ['文件与附件', 0.1],
  ];
  const rows = parts
    .map(
      ([name, share]) =>
        `<div class="part"><label>${name}<span>${units(used * share)} · ${Math.round(share * 100)}%</span></label><progress value="${share}" max="1"></progress></div>`,
    )
    .join('');
  return `<section><label>当前窗口<b>${known ? percent() + '%' : '未知'}</b></label>
    ${known ? `<progress value="${used}" max="${available}"></progress><small>已用 ${units(used)} / ${units(available)} Token · 剩余 ${units(Math.max(0, available - used))}</small>` : '<p>等待模型用量。</p>'}
    <div class="compress">自动压缩${prefs.compress ? '已开启' : '已关闭'}<button data-action="compact" ${busy() || offline() || !used ? 'disabled' : ''}>手动压缩</button></div></section>
    ${used ? `<section><label>已用上下文构成<small>估算</small></label>${rows}</section>` : ''}
    <section><label>会话累计</label><dl>${[
      ['输入', '186K'],
      ['输出', '32K'],
      ['缓存读取', '120K'],
      ['缓存写入', '24K'],
      ['参考费用', '$0.86'],
    ]
      .map(
        ([key, value]) =>
          `<dt>${key}</dt><dd>${current === gallery ? value : '未知'}</dd>`,
      )
      .join('')}</dl></section>
    <section><label>已加载的文件</label>${fileButton('SYSTEM.md')}${current.group === 1 ? fileButton('AGENTS.md') : ''}</section>`;
}
function renderPanel() {
  if (panel.hidden) return;
  const tabs = ['上下文', '文件', '变更'];
  let content = contextView();
  if (panelTab === '文件')
    content =
      `<section>${(current.group === 1 ? Object.keys(files) : ['SYSTEM.md']).map(fileButton).join('')}</section>` +
      (selectedFile
        ? `<section><label>${selectedFile}<small>只读</small></label>${codeBlock(files[selectedFile], selectedFile.endsWith('.md') ? 'Markdown' : 'Dart')}</section>`
        : '');
  if (panelTab === '变更')
    content =
      current.group === 1
        ? `<section><label>工作区变更<small>1 个文件</small></label>${fileButton('gallery.dart')}<pre class="diff"><del>− itemExtent: 120,</del><ins>+ itemExtent: 96,</ins></pre></section>`
        : '<p>暂无变更</p>';
  panel.innerHTML = `<header>${tabs.map((tab) => option(tab, 'panel', tab, tab === panelTab)).join('')}<span class="grow"></span>${tool('close', '关闭检视器', 'hidePanel')}</header><div class="inspectBody">${content}</div>`;
  sizePanel();
}
actions.panel = (tab, button) => {
  if (panel.hidden) panelTrigger = button;
  panelTab = tab || '上下文';
  panel.hidden = false;
  renderPanel();
  panel.querySelector('.chosen').focus({ preventScroll: true });
};
actions.file = (name, button) => {
  selectedFile = name;
  actions.panel('文件', button);
};
actions.hidePanel = () => {
  panel.hidden = true;
  if (panelTrigger?.isConnected) panelTrigger.focus();
  else composerField.focus();
};
actions.compact = () =>
  dialog(
    '压缩上下文？',
    '<p>保留对话历史，用摘要继续对话。</p><footer><button data-action="close">取消</button><button class="primary" data-action="compress">模拟压缩</button></footer>',
  );
actions.compress = () => {
  current.usage = null;
  actions.close();
  renderPanel();
  renderBar();
};
actions.spec = () => {
  const entry = selectedModel(current);
  const limit = entry.context;
  const choices = [32000, 64000, 128000, 200000, 256000, 400000, 512000].filter(
    (n) => n < limit,
  );
  const custom = current.limit && !choices.includes(current.limit);
  dialog(
    '上下文预算',
    `<p>${esc(entry.name)} · 最大输出 ${units(entry.output)} Token</p>
    <label>会话上下文预算<select id="budget"><option value="inherit">跟随默认 · ${units(entry.preferBudget || limit)}</option><option value="0" ${current.limit === 0 ? 'selected' : ''}>最大 · ${units(limit)}</option>${choices.map((n) => `<option value="${n}" ${n === current.limit ? 'selected' : ''}>${units(n)}</option>`).join('')}<option value="custom" ${custom ? 'selected' : ''}>自定义</option></select></label>
    <input id="tokens" type="number" step="1" min="1" max="${limit}" aria-label="自定义 Token 数" value="${budget()}" ${custom ? '' : 'hidden'}>
    <small>模型窗口上限 ${limit.toLocaleString()} Token，不改写模型规格。</small><p id="invalid" role="alert"></p>
    <footer><button data-action="close">取消</button><button class="primary" data-action="applyBudget">应用</button></footer>`,
  );
  $('budget').onchange = () =>
    ($('tokens').hidden = $('budget').value !== 'custom');
};
actions.applyBudget = () => {
  const custom = $('budget').value === 'custom';
  const value =
    $('budget').value === 'inherit'
      ? null
      : Number(custom ? $('tokens').value : $('budget').value);
  if (
    custom &&
    (!Number.isSafeInteger(value) ||
      value < 1 ||
      value > selectedModel(current).context)
  ) {
    $('invalid').textContent = '请输入模型窗口范围内的正整数。';
    return;
  }
  if (
    current.usage >
    ((value ?? selectedModel(current).preferBudget) ||
      selectedModel(current).context)
  ) {
    $('invalid').textContent = '预算低于当前占用，请先压缩上下文。';
    return;
  }
  current.limit = value;
  actions.close();
  renderBar();
  renderPanel();
  notify('上下文预算：' + units(budget()));
};
