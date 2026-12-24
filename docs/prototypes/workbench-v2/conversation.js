const flutter = 'https://api.flutter.dev/flutter/';
function webLink(url, label) {
  return `<a href="${escapeText(url)}" title="${escapeText(url)}" target="_blank" rel="noopener noreferrer">${escapeText(label)}${icon('link')}</a>`;
}
function richText(text) {
  const links =
    /\[([^\]\n]+)\]\((https?:\/\/[^\s)]+)\)|https?:\/\/[^\s<>"，。！？、；：（）【】]+/gi;
  let result = '',
    offset = 0;
  for (const match of text.matchAll(links)) {
    const token = match[0];
    const raw = match[2] || token.replace(/[.,;:!?\])]+$/, '');
    const url = URL.canParse(raw) ? new URL(raw) : null;
    result += escapeText(text.slice(offset, match.index));
    if (url && url.hostname && !url.username && !url.password) {
      result +=
        webLink(url.href, match[1] || raw) +
        (match[2] ? '' : token.slice(raw.length));
    } else result += escapeText(token);
    offset = match.index + token.length;
  }
  return result + escapeText(text.slice(offset));
}
function fileButton(name) {
  return `<button class="fileLink" data-action="file" data-value="${name}">${icon('file')}${name}</button>`;
}
function codeBlock(code, language = 'Dart') {
  return `<section class="snippet"><header>${language}${tool('copy', '复制代码', 'copyCode')}</header><pre>${escapeText(code).replace(/\b(final|return|const)\b/g, '<em>$1</em>')}</pre></section>`;
}
function sampleReply() {
  const docs = flutter + 'widgets/Image/Image.network.html';
  const code =
    'final ratio = MediaQuery.devicePixelRatioOf(context);\nfinal pixels = (96 * ratio).round();\nreturn Image.network(url, cacheWidth: pixels);';
  return `<p>建议按<strong>实际显示尺寸 × 像素比</strong>解码。以 3 倍屏为例，96 逻辑像素只需要 288 个物理像素，不必加载整张原图。</p>
    <p>在 ${fileButton('thumbnail.dart')} 给 ${webLink(docs, 'Image.network')} 传入 <code>cacheWidth</code>：</p>
    ${codeBlock(code)}
    <div class="sources">参考资料 ${webLink(flutter + 'widgets/MediaQuery/devicePixelRatioOf.html', '设备像素比')} ${webLink(flutter + 'painting/ImageCache-class.html', '图片缓存')}</div>`;
}
function process(turn) {
  const tools = turn.sample
    ? ['读取 thumbnail.dart', '查看 Flutter 图片解码文档']
    : turn.tools;
  if (!tools) return '';
  return `<details class="process"><summary>${icon('right')}执行过程 · ${tools.length} 次工具调用</summary>
    ${prefs.thinking && turn.sample ? '<div>思考摘要 · 对比显示尺寸和原图解码开销。</div>' : ''}
    ${tools.map((text) => `<div>${icon('check')}${text}</div>`).join('')}</details>`;
}
function stepLabel() {
  if (current.queue.some((item) => item.kind === 'steer')) return '处理引导';
  return current.queue.length ? '完成并继续' : '完成本轮';
}
function liveState() {
  const disabled = locked() ? 'disabled' : '';
  if (current.status === 'approval')
    return `<section class="approval"><strong>${icon('shield')}等待审批 · 运行测试</strong><pre>flutter test test/gallery_test.dart</pre><footer>拾光相册 · 每次询问<span class="grow"></span><button data-action="approve" data-value="no" ${disabled}>拒绝</button><button class="primary" data-action="approve" data-value="yes" ${disabled}>允许</button></footer></section>`;
  if (current.status === 'failed')
    return `<div class="failed">${icon('alert')}模型请求超时<button data-action="retry" ${disabled}>重试</button></div>`;
  if (!busy()) return '';
  if (offline()) return '<small>连接断开，执行状态待确认</small>';
  return `<div class="activity"><span></span>${locked() ? '正在停止' : last().progress}${locked() ? '' : `<button data-action="advance" title="推进演示，不执行真实任务">演示：<b>${stepLabel()}</b>${icon('right')}</button>`}</div>`;
}
function turnView(turn, index) {
  const latest = turn === last();
  const attachment =
    turn.ref === '示例图片'
      ? '<img class="logo" src="../../assets/brand/logo.svg" alt="示例图片">'
      : turn.ref
        ? fileButton(turn.ref)
        : '';
  const content = turn.sample
    ? sampleReply()
    : `<div class="plain">${richText(turn.reply)}</div>`;
  const meta = [
    esc(turn.config.role.name),
    esc(turn.config.model.name),
    turn.config.level,
    turn.config.fast ? '快速' : '',
    prefs.showTime ? turn.time : '',
  ]
    .filter(Boolean)
    .join(' · ');
  return `<article id="turn-${index}">
    <div class="question">${turn.fromQueue ? '<small>来自排队</small>' : ''}${attachment}${richText(turn.question)}</div>
    <section class="reply">
      ${process(turn)}<div class="bodyText">${content}</div>
      ${turn.guides?.map((text) => `<div class="guide">${icon('steer')}已引导<span>${richText(text)}</span></div>`).join('') || ''}
      ${latest ? liveState() : ''}
      ${turn.end === '已停止' ? '<small>已停止</small>' : ''}
      ${(!latest || !busy()) && (turn.reply || turn.sample) ? `<footer>${tool('copy', '复制回复', 'copyReply')}${tool('quote', '引用回复', 'quote')}<small>${meta}</small></footer>` : ''}
    </section></article>`;
}
function renderFlow(follow) {
  const flow = $('flow');
  const at = current.scroll;
  const expanded = current.turns.map((turn) => turn.expanded);
  $('timeline').innerHTML = current.turns.map(turnView).join('');
  $('ruler').innerHTML =
    prefs.ruler && current.turns.length >= 3
      ? current.turns
          .map(
            (turn, i) =>
              `<button data-action="jump" data-value="${i}" title="${escapeText(turn.question)}" aria-label="第 ${i + 1} 轮"></button>`,
          )
          .join('')
      : '';
  $('timeline')
    .querySelectorAll('.process')
    .forEach((details) => {
      const index = Number(details.closest('article').id.split('-')[1]);
      const turn = current.turns[index];
      details.open = expanded[index] ?? !prefs.foldTools;
      details.ontoggle = () => {
        turn.expanded = details.open;
        trackFlow();
      };
    });
  flow.scrollTop = follow || at === null ? flow.scrollHeight : at;
  trackFlow();
}
function trackFlow() {
  const flow = $('flow');
  if (current === blank || $('workbench').hidden) return;
  current.scroll = flow.scrollTop;
  $('latest').hidden =
    flow.scrollHeight - flow.clientHeight - flow.scrollTop < 40;
  $('ruler').hidden = flow.scrollHeight - flow.clientHeight < 120;
  const active = [...$('timeline').children].findLastIndex(
    (node) => node.offsetTop <= flow.scrollTop + flow.clientHeight / 2,
  );
  [...$('ruler').children].forEach((button, i) =>
    button.classList.toggle('here', i === active),
  );
}
$('flow').addEventListener('scroll', trackFlow);
new ResizeObserver(() => {
  if (current === blank || $('workbench').hidden) return;
  if (prefs.followLatest && $('latest').hidden) actions.bottom();
  trackFlow();
}).observe($('flow'));
actions.jump = (value) => $(`turn-${value}`).scrollIntoView({ block: 'start' });
actions.bottom = () => ($('flow').scrollTop = $('flow').scrollHeight);
async function copyText(text) {
  try {
    await navigator.clipboard.writeText(text);
    notify('已复制');
  } catch {
    notify('浏览器未允许访问剪贴板，请选中文字后复制。');
  }
}
const replyText = (button) =>
  button.closest('.reply').querySelector('.bodyText').innerText;
actions.copyCode = (_, button) =>
  copyText(button.closest('.snippet').querySelector('pre').textContent);
actions.copyReply = (_, button) => copyText(replyText(button));
actions.quote = (_, button) =>
  appendDraft(
    replyText(button)
      .split('\n')
      .map((line) => '> ' + line)
      .join('\n') + '\n',
  );
