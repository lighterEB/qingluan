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
  return Math.round((current.usage / budget()) * 100);
}
function sizePanel() {
  if (!panel.hidden)
    panel.style.setProperty('--dock', `${$('dock').offsetHeight + 18}px`);
}
new ResizeObserver(sizePanel).observe($('dock'));
function contextView() {
  const used = current.usage;
  const available = budget();
  const known = used !== null;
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
    ${known ? `<progress value="${used}" max="${available}"></progress><small>已用 ${units(used)} / ${units(available)} Token · 剩余 ${units(available - used)}</small>` : '<p>压缩后等待下一轮用量。</p>'}
    <div class="compress">自动压缩已开启<button data-action="compact" ${busy() || offline || !used ? 'disabled' : ''}>手动压缩</button></div></section>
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
  else input.focus();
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
function capabilities() {
  const rows = [
    ['文本推理', '未测试'],
    ['图片输入', current.model === 3 ? '未确认' : '目录声明'],
    ['工具调用', current.model === 3 ? '未确认' : '目录声明'],
    ['思考深度', model().levels.join(' / ') || '未确认'],
    ['原生联网搜索', '未确认'],
    ['快速模式', model().fast ? '目录声明' : '未确认'],
  ];
  return rows
    .map(([name, status]) => `<dt>${name}</dt><dd>${status}</dd>`)
    .join('');
}
actions.spec = () => {
  const limit = model().limit;
  const choices = [32000, 64000, 128000, 200000, 256000, 400000, 512000].filter(
    (n) => n < limit,
  );
  const custom = current.limit && !choices.includes(current.limit);
  dialog(
    '模型能力与上下文',
    `<p>${model().provider} / ${model().name} · 示例配置</p>
    <dl id="evidence">${capabilities()}</dl>
    <details class="tests"><summary>分项检测</summary>
    <small>仅模拟结果，不发起请求。实际检测可能产生费用。</small>
    <div>${['短文本', '图片识别', '函数调用'].map((name, index) => option(name, 'probe', index)).join('')}</div>
    <small role="status" id="probeResult"></small></details><hr>
    <label>会话上下文预算<select id="budget"><option value="0">自动 · ${units(limit)}</option>${choices.map((n) => `<option value="${n}" ${n === current.limit ? 'selected' : ''}>${units(n)}</option>`).join('')}<option value="custom" ${custom ? 'selected' : ''}>自定义</option></select></label>
    <input id="tokens" type="number" step="1" min="1" max="${limit}" aria-label="自定义 Token 数" value="${budget()}" ${custom ? '' : 'hidden'}>
    <small>模型窗口上限 ${limit.toLocaleString()} Token，不改写模型规格。</small><p id="invalid" role="alert"></p>
    <footer><button data-action="close">取消</button><button class="primary" data-action="applyBudget">应用</button></footer>`,
  );
  $('budget').onchange = () =>
    ($('tokens').hidden = $('budget').value !== 'custom');
};
actions.probe = (index) => {
  const results = [
    '返回有效文本，耗时 286 ms。',
    '正确识别了测试图形。',
    '返回了结构化调用，未执行函数。',
  ];
  const timeout = current.model === 3 && index === '1';
  $('evidence').querySelectorAll('dd')[index].textContent = timeout
    ? '检测失败 · 仍未确认'
    : '模拟通过';
  $('probeResult').textContent = timeout
    ? '请求超时，不能判断是否支持图片。'
    : results[index];
};
actions.applyBudget = () => {
  const custom = $('budget').value === 'custom';
  const value = Number(custom ? $('tokens').value : $('budget').value);
  if (
    custom &&
    (!Number.isSafeInteger(value) || value < 1 || value > model().limit)
  ) {
    $('invalid').textContent = '请输入模型窗口范围内的正整数。';
    return;
  }
  if (value && current.usage > value) {
    $('invalid').textContent = '预算低于当前占用，请先压缩上下文。';
    return;
  }
  current.limit = value;
  actions.close();
  renderBar();
  renderPanel();
  notify('上下文预算：' + units(budget()));
};
