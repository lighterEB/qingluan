const $ = (id) => document.getElementById(id);
const params = new URLSearchParams(location.search);
const actions = {};
const menus = {};
const paths = {
  panel: 'M3 4h18v16H3z M9 4v16',
  side: 'M3 4h18v16H3z M15 4v16',
  new: 'M20 11.5V6a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v10a2 2 0 0 0 2 2h6M6.5 8h9M18 15.5v6M15 18.5h6',
  search: 'M17 10a7 7 0 1 1-14 0 7 7 0 1 1 14 0M15 15l6 6',
  plus: 'M12 5v14M5 12h14',
  close: 'M6 6l12 12M18 6 6 18',
  check: 'M4 12l5 5L20 6',
  right: 'M9 6l6 6-6 6',
  caret: 'M6 9l6 6 6-6',
  down: 'M12 4v16M5 13l7 7 7-7',
  send: 'M21 3L10.5 13.5M21 3l-6.5 18-4-8-8-4z',
  play: 'M6 4l13 8-13 8z',
  stop: 'M6 6h12v12H6z',
  moon: 'M20 15A9 9 0 0 1 9 4a9 9 0 1 0 11 11Z',
  sun: 'M17 12a5 5 0 1 1-10 0 5 5 0 1 1 10 0M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1 1m12 12 1 1M5 19l1-1M18 6l1-1',
  folder:
    'M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2zM8 14h7',
  file: 'M5 3h9l5 5v13H5zM14 3v6h5M9 13h6m-6 4h4',
  copy: 'M9 9h12v12H9zM5 15H3V3h12v2',
  quote: 'M4 6h6v7l-4 5m-2-6h6m4-6h6v7l-4 5m-2-6h6',
  bolt: 'M13 2 4 14h7l-1 8 10-13h-8z',
  link: 'M14 4h6v6m0-6L9 15M10 5H4v15h15v-6',
  shield: 'M12 2 4 5v6q0 7 8 11 8-4 8-11V5zM9 12l2 2 4-4',
  brain:
    'M12 6a3 3 0 0 0-6 0 4 4 0 0 0-2 6 4 4 0 0 0 2 6 3 3 0 0 0 6 0V6a3 3 0 0 1 6 0 4 4 0 0 1 2 6 4 4 0 0 1-2 6 3 3 0 0 1-6 0M6 6l2 2m10-2-2 2M4 12h3m10 0h3M9 16l3-3 3 3',
  code: 'M7 7l-5 5 5 5m10-10 5 5-5 5M14 4l-4 16',
  branch: 'M6 3v12m0 1a3 3 0 1 0 .1 0M18 4a3 3 0 1 0 .1 0M18 10q0 7-10 7',
  steer: 'M5 20v-6q0-6 6-6h9m-5-5 5 5-5 5',
  queue: 'M3 5h16M3 11h10M3 17h7m8-4v8m-4-4h8',
  undo: 'M9 4 3 10l6 6m-6-6h12a6 6 0 0 1 6 6v3',
  alert: 'M12 3 2 21h20zM12 9v5m0 3v.1',
  settings:
    'M3 7h6m4 0h8M3 17h10m4 0h4M9 7a2 2 0 1 0 4 0 2 2 0 1 0-4 0M13 17a2 2 0 1 0 4 0 2 2 0 1 0-4 0',
  chat: 'M4 4h16v13H9l-5 4z',
  layers: 'm12 3 10 5-10 5L2 8zM2 12l10 5 10-5M2 16l10 5 10-5',
};
function icon(name) {
  return `<svg class="icon glyph-${name}" viewBox="0 0 24 24" aria-hidden="true"><path d="${paths[name]}"/></svg>`;
}
function escapeText(text) {
  return String(text)
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
}
function tool(name, label, action, extra = '') {
  return `<button title="${escapeText(label)}" aria-label="${escapeText(label)}" data-action="${action}" ${extra}>${icon(name)}</button>`;
}
function option(label, action, value = '', selected = false) {
  return `<button data-action="${action}" data-value="${escapeText(value)}" class="${selected ? 'chosen' : ''}">${label}${selected ? icon('check') : ''}</button>`;
}
let toastTimer;
function notify(message) {
  $('toast').textContent = message;
  $('toast').hidden = false;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => ($('toast').hidden = true), 2700);
}
const popup = $('popup');
let anchor;
function closeMenu(restore = false) {
  if (!anchor) return;
  popup.hidden = true;
  anchor.setAttribute('aria-expanded', 'false');
  if (restore) anchor.focus();
  anchor = null;
}
function positionMenu() {
  if (!anchor) return;
  const rect = anchor.getBoundingClientRect();
  const up = rect.top > innerHeight - rect.bottom;
  popup.style.maxHeight = `${(up ? rect.top : innerHeight - rect.bottom) - 16}px`;
  popup.style.left = `${Math.min(innerWidth - popup.offsetWidth - 10, Math.max(10, rect.left + rect.width / 2 - popup.offsetWidth / 2))}px`;
  popup.style.top = `${up ? rect.top - popup.offsetHeight - 6 : rect.bottom + 6}px`;
}
function toggleMenu(button) {
  if (button === anchor) return closeMenu(true);
  closeMenu();
  anchor = button;
  anchor.setAttribute('aria-expanded', 'true');
  popup.innerHTML = menus[button.dataset.menu]();
  popup.hidden = false;
  positionMenu();
  popup.querySelector('input,button')?.focus({ preventScroll: true });
}
function dialog(title, body) {
  $('modal').innerHTML =
    `<header><b id="dialogTitle">${title}</b>${tool('close', '关闭', 'close')}</header>${body}`;
  $('modal').showModal();
}
actions.close = () => $('modal').close();
document.addEventListener('click', (event) => {
  const button = event.target.closest('button');
  if (button?.dataset.menu) return toggleMenu(button);
  if (
    !popup.contains(event.target) ||
    (button && !button.hasAttribute('data-stay'))
  )
    closeMenu();
  if (button?.dataset.action)
    actions[button.dataset.action](button.dataset.value, button);
});
document.addEventListener('keydown', (event) => {
  if (event.key !== 'Escape' || event.isComposing || $('modal').open) return;
  if (anchor) closeMenu(true);
  else if (!$('inspector').hidden) actions.hidePanel();
});
document.addEventListener('focusin', (event) => {
  if (
    anchor &&
    !popup.contains(event.target) &&
    !event.target.closest('[data-menu]')
  )
    closeMenu();
});
window.addEventListener('resize', positionMenu);
document.querySelectorAll('[data-icon]').forEach((item) => {
  item.insertAdjacentHTML('afterbegin', icon(item.dataset.icon));
  if (item.title) item.setAttribute('aria-label', item.title);
});
