function pendingRow(text, i) {
  const disabled = locked() ? 'disabled' : '';
  return `<div class="decision"><span class="flag">待选择</span><details><summary title="${escapeText(text)}">${escapeText(text)}</summary><div>${escapeText(text)}</div></details>
    <button data-action="steer" data-value="${i}" title="在下一次可处理时补充当前任务" ${disabled}>${icon('steer')}引导</button>
    <button data-action="later" data-value="${i}" title="在当前任务和引导结束后处理" ${disabled}>${icon('queue')}排队</button>
    ${tool('undo', '放回草稿', 'restore', `data-value="${i}"`)}</div>`;
}
function renderTray() {
  const { pending, queue, returned } = current;
  const open = $('tray').querySelector('.accepted[open]');
  const guides = queue.filter((item) => item.kind === 'steer').length;
  const badges = [
    guides ? `引导 ${guides}` : '',
    queue.length - guides ? `排队 ${queue.length - guides}` : '',
    returned.length ? `待取回 ${returned.length}` : '',
  ].filter(Boolean);
  const items = queue.concat(
    returned.map((text) => ({ kind: 'return', text })),
  );
  const labels = { steer: '引导', later: '排队', return: '待取回' };
  $('tray').innerHTML =
    (items.length
      ? `<div class="summary"><details class="accepted" ${open ? 'open' : ''}><summary>${icon('caret')}${badges.join('　')}</summary>${items.map((item) => `<div><small>${labels[item.kind]}</small> ${escapeText(item.text)}</div>`).join('')}</details><button data-action="retrieve" ${locked() ? 'disabled' : ''}>取回草稿</button></div>`
      : '') + pending.map(pendingRow).join('');
  if (pending.length) $('tray').scrollTop = $('tray').scrollHeight;
  sizePanel();
  const step = document.querySelector('.activity b');
  if (step) step.textContent = stepLabel();
  renderNav();
}
function prepend(texts) {
  current.draft = [...texts, current.draft].filter(Boolean).join('\n\n');
  renderTray();
  renderComposer();
  composerField.focus();
}
actions.restore = (index) => prepend(current.pending.splice(Number(index), 1));
actions.retrieve = () => {
  if (locked()) return;
  prepend([
    ...current.returned.splice(0),
    ...current.queue.splice(0).map((item) => item.text),
  ]);
};
function classify(kind, index) {
  if (locked() || !busy()) return;
  const [text] = current.pending.splice(Number(index), 1);
  current.queue.push({ kind, text });
  renderTray();
  notify(
    kind === 'steer'
      ? '已加入引导，将在下一个执行节点处理。'
      : '已排队，将在当前任务和引导结束后处理。',
  );
  composerField.focus();
}
actions.steer = (index) => classify('steer', index);
actions.later = (index) => classify('later', index);
function returnUnsent(session) {
  session.returned.push(
    ...session.queue.map((item) => item.text),
    ...session.pending,
  );
  session.queue = [];
  session.pending = [];
}
function newTurn(question, ref = '') {
  return {
    question,
    ref,
    config: turnConfig(),
    time: new Date().toTimeString().slice(0, 5),
    progress: '正在分析任务',
    reply: '',
  };
}
actions.send = () => {
  const text = current.draft;
  if (sendDisabled()) return;
  if (busy()) {
    if (current.ref || /^\s*[/@]/.test(text))
      return notify('执行中只能补充普通文本，草稿已保留。');
    if (prefs.followUp === '发送后选择') current.pending.push(text);
    else
      current.queue.push({
        kind: prefs.followUp === '引导当前任务' ? 'steer' : 'later',
        text,
      });
    current.draft = '';
    renderTray();
    renderComposer();
    composerField.focus();
    return;
  }
  if (current === blank) {
    current.title = Array.from(text).slice(0, 22).join('');
    sessions.unshift(current);
    blank = launch();
    $('filter').value = '';
  }
  current.turns.push(newTurn(text, current.ref));
  current.ref = '';
  current.draft = '';
  current.status = 'running';
  render(true);
  composerField.focus();
};
actions.stop = () => {
  if (locked() || !busy()) return;
  const session = current;
  session.status = 'stopping';
  render();
  setTimeout(() => {
    session.status = 'stopped';
    session.turns.at(-1).end = '已停止';
    returnUnsent(session);
    if (session === current && !$('workbench').hidden) render();
    else renderNav();
  }, 420);
};
actions.approve = (decision) => {
  if (offline() || current.status !== 'approval') return;
  last().decision = decision === 'yes' ? '已允许执行测试' : '已拒绝执行测试';
  last().progress =
    decision === 'yes' ? '正在运行测试' : '正在整理未执行的检查项';
  current.status = 'running';
  render(true);
};
actions.advance = () => {
  if (offline() || current.status !== 'running') return;
  const turn = last();
  const next = current.queue.findIndex((item) => item.kind === 'steer');
  if (next !== -1) {
    const [guide] = current.queue.splice(next, 1);
    turn.guides ??= [];
    turn.guides.push(guide.text);
    turn.progress = '正在根据引导调整任务';
  } else {
    turn.reply =
      turn.decision === '已拒绝执行测试'
        ? '已跳过测试。'
        : turn.decision
          ? '相册测试通过。'
          : turn.tools
            ? '列表里的其他图片也在解码原图。已保留原图预览，没有改动文件。'
            : '本轮演示已结束。';
    turn.end = '已完成';
    if (current.queue.length) {
      const item = current.queue.shift();
      current.turns.push({ ...newTurn(item.text), fromQueue: true });
    } else {
      current.status = 'done';
      returnUnsent(current);
    }
  }
  render(prefs.followLatest && $('latest').hidden);
};
actions.retry = () => {
  if (!offline() && canSubmit()) {
    last().config = turnConfig();
    last().progress = '正在重新请求模型';
    current.status = 'running';
    render(true);
  }
};
