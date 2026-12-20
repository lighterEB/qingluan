let wizard;
const steps = (step) =>
  `<div class="steps">${['选择服务商', '配置连接', '选择模型'].map((name, i) => `<span class="${step === i ? 'current' : ''}">${i + 1}　${name}</span>`).join('<i></i>')}</div>`;
function beginWizard() {
  wizard = {
    target: null,
    custom: { ...vendor('', ''), custom: true },
    chosen: new Set(),
    limits: {},
    query: '',
  };
  showModal(
    '添加服务商',
    steps(0) + search('findProvider', '搜索服务商') + '<div id="choices"></div>',
    btn(icon('plus') + '添加自定义兼容端点', 'configure:new', 'link left') + cancelButton(),
    true,
  );
  $('findProvider').oninput = () => {
    const q = $('findProvider').value.trim().toLowerCase();
    $('choices').innerHTML =
      providers
        .filter((p) => !p.configured && p.name.toLowerCase().includes(q))
        .map((p) =>
          btn(
            brand(p) + `<span class="clip">${esc(p.name)}</span>` + icon('next'),
            'configure:' + providers.indexOf(p),
            'option',
          ),
        )
        .join('') || empty('没有匹配的服务商');
  };
  $('findProvider').oninput();
}
actions.wizard = () => guard(beginWizard);
actions.configure = (i) => {
  wizard.original = i === 'new' ? null : providers[i];
  wizard.target = wizard.original ? { ...wizard.original } : wizard.custom;
  const p = wizard.target;
  showModal(
    '配置连接',
    steps(1) +
      (p.custom
        ? `
    ${field('名称', input('newName', p.name, '例如：团队网关'))}
    ${field('服务地址', input('newUrl', p.url, 'https://example.com/v1'))}
    ${field('接口类型', select('newApi', '接口类型', apiTypes, p.api))}
    <details><summary>高级配置</summary>${field('目录协议', select('newDirectory', '目录协议', directories, p.directory))}</details>`
        : `<h3 class="flex">${brand(p)}${esc(p.name)}</h3>`) +
      '<label class="choice"><input id="useKey" type="checkbox" checked>使用示例 API Key</label><small>此原型不连接真实服务，请勿填写真实凭据。</small>',
    cancelButton() + btn('上一步', 'wizardBack', 'plain') + btn('获取模型', 'discover', 'primary'),
    true,
  );
  modalDirty = true;
};
actions.wizardBack = () =>
  ask('重新选择服务商？', '已填写的连接信息不会保留。', '重新选择', beginWizard, false, '继续填写');
function readWizard() {
  const p = wizard.target;
  if (!$('useKey').checked) {
    $('dialogError').textContent = '请勾选示例 API Key。';
    return false;
  }
  if (p.custom) {
    const name = $('newName').value.trim(),
      url = $('newUrl').value.trim();
    if (!name || providers.some((x) => x !== wizard.original && x.name === name)) {
      $('dialogError').textContent = '请填写不重复的名称。';
      $('newName').focus();
      return false;
    }
    if (!validAddress(url)) {
      $('dialogError').textContent = '请填写有效的服务地址。';
      $('newUrl').focus();
      return false;
    }
    Object.assign(p, { name, url, api: $('newApi').value, directory: $('newDirectory').value });
  }
  return true;
}
function directoryExamples(p) {
  const prefix = p.custom ? 'Gateway' : p.name;
  return [
    model(prefix + ' Chat', 'chat', 128000, '图片'),
    model(prefix + ' Reasoning', 'reasoning', 64000, '思考'),
    model(prefix + ' Mini', 'mini', null, '待确认', true, null),
  ];
}
function loadDirectory(source, refresh) {
  const p = wizard.target;
  source.disabled = true;
  source.textContent = '获取中…';
  const controls = [...$('modal').querySelectorAll('.modalBody input,.modalBody select')];
  for (const el of controls) el.disabled = true;
  $('dialogError').textContent = '';
  setTimeout(() => {
    if (!source.isConnected || !$('modal').open) return;
    for (const el of controls) el.disabled = false;
    if (scene === '检查失败' || scene === '空目录') {
      source.disabled = false;
      source.textContent = '重新获取';
      $('dialogError').innerHTML =
        (scene === '空目录' ? '目录中没有模型。' : '获取失败，请检查地址或密钥。') +
        (p.custom ? btn('手动添加模型', 'manualWizard', 'link') : '');
      return;
    }
    wizard.entries = refresh
      ? directoryExamples(p).filter((m) => !p.models.some((old) => old.id === m.id))
      : p.models.length
        ? p.models
        : directoryExamples(p);
    if (!wizard.entries.length) {
      $('dialogError').textContent = '目录中没有新增模型。';
      source.hidden = true;
      return;
    }
    wizard.chosen.clear();
    wizard.refresh = refresh;
    wizard.limits = {};
    wizard.query = '';
    chooseModels();
  }, 450);
}
actions.discover = (_, source) => {
  if (readWizard()) loadDirectory(source, false);
};
actions.refresh = () => {
  wizard = { target: provider, refresh: true, chosen: new Set() };
  showModal(
    '刷新模型目录',
    `<p>从 ${esc(provider.name)} 查找新模型，不会覆盖已有模型。</p>`,
    cancelButton() + btn('刷新目录', 'loadNew', 'primary'),
  );
};
actions.loadNew = (_, source) => loadDirectory(source, true);
actions.manualWizard = () => {
  wizard.entries = [];
  wizard.chosen.clear();
  wizard.query = '';
  wizard.limits = {};
  editModel(null, true);
};
function chooseModels() {
  const w = wizard;
  showModal(
    '选择模型',
    (w.refresh ? '' : steps(2)) +
      `<p class="note">${esc(w.target.name)} · 仅添加勾选的模型</p>
    <div class="tool">${search('importSearch', '搜索模型')}${btn('全选', 'allModels', 'link')}${btn('清空', 'clearImport', 'plain')}</div><div id="importList"></div>
    <div class="pair" id="limits" hidden>${field('上下文上限', input('ctx', w.limits.ctx, '仅补充缺失值', 'type="number" min="1"'))}${field('最大输出 Token', input('out', w.limits.out, '仅补充缺失值', 'type="number" min="1"'))}</div>`,
    '<small class="count" id="count"></small>' +
      cancelButton() +
      (w.refresh
        ? ''
        : btn('上一步', 'configure:' + (w.original ? providers.indexOf(w.original) : 'new'), 'plain')) +
      btn('确认添加', 'commitWizard', 'primary'),
    true,
  );
  modalDirty = true;
  $('importSearch').oninput = (e) => {
    w.query = e.target.value;
    renderImport();
  };
  $('importList').onchange = (e) => {
    const i = Number(e.target.value);
    if (e.target.checked) w.chosen.add(i);
    else w.chosen.delete(i);
    importState();
  };
  renderImport();
}
function renderImport() {
  const w = wizard;
  $('importList').innerHTML =
    w.entries
      .map((m, i) =>
        (m.name + ' ' + m.id).toLowerCase().includes(w.query.trim().toLowerCase())
          ? `<label class="choice"><input type="checkbox" value="${i}" ${w.chosen.has(i) ? 'checked' : ''}><span class="grow">${esc(m.name)}<small class="mono">${esc(m.id)}</small></span><small>${m.cap}</small><span>${m.context ? limitText(m.context) : '未知'}</span></label>`
          : '',
      )
      .join('') || empty('没有匹配的模型');
  importState();
}
function importState() {
  const w = wizard;
  $('count').textContent = `已选 ${w.chosen.size} 个`;
  $('limits').hidden = ![...w.chosen].some((i) => !w.entries[i].context);
  $('modal').querySelector('[data-act=commitWizard]').disabled = !w.chosen.size;
  $('dialogError').textContent = '';
}
actions.allModels = () => {
  for (const el of $('importList').querySelectorAll('input')) wizard.chosen.add(+el.value);
  renderImport();
};
actions.clearImport = () => {
  wizard.chosen.clear();
  renderImport();
};
const validLimits = (ctx, out) =>
  Number.isSafeInteger(ctx) && Number.isSafeInteger(out) && out > 0 && ctx >= out;
actions.commitWizard = () => {
  const w = wizard,
    ctx = Number($('ctx').value),
    out = Number($('out').value);
  if (!$('limits').hidden && !validLimits(ctx, out)) {
    $('dialogError').textContent = '请输入正整数，最大输出不能超过上下文上限。';
    return;
  }
  const added = [...w.chosen].map((i) => {
    const m = w.entries[i];
    return {
      ...m,
      context: m.context ?? ctx,
      output: m.output ?? out,
      source: m.source || (m.context ? '目录解析' : '手动补充'),
    };
  });
  finishWizard(added);
};
function finishWizard(added) {
  const p = wizard.original || wizard.target;
  if (scene === '保存失败') {
    $('dialogError').textContent = '保存失败，已保留当前选择。';
    return;
  }
  if (!providers.includes(p)) providers.push(p);
  if (!wizard.refresh) {
    Object.assign(p, wizard.target, { configured: true, on: true, failed: false, check: '' });
  }
  for (const next of added) {
    const prior = p.models.find((m) => m.id === next.id);
    if (prior) prior.on = true;
    else p.models.push(next);
  }
  closeModal();
  providerQuery = '';
  $('objectSearch').value = '';
  modelQuery = '';
  modelFilter = '全部模型';
  providerTab = 0;
  if (scene === '空目录') scene = '正常';
  chooseProvider(p);
  changeScene();
  message(`已添加 ${added.length} 个模型`);
}
function editModel(m, addingProvider = false) {
  showModal(
    m ? '编辑模型' : '手动添加模型',
    field('模型 ID', input('modelId', m?.id, '服务商提供的模型标识', m ? 'readonly' : '')) +
      field('显示名称', input('modelName', m?.name, '留空时使用模型 ID')) +
      `<div class="pair">${field('上下文上限', input('ctx', m?.context, 'Token', 'type=number'))}${field('最大输出', input('out', m?.output, 'Token', 'type=number'))}</div>` +
      field(
        '模型能力',
        select('cap', '模型能力', ['待确认', '文本', '图片', '思考', '图片 · 思考'], m?.cap || '待确认'),
      ),
    cancelButton() + btn(m ? '保存修改' : '确认添加', 'commitModel', 'primary'),
  );
  actions.commitModel = () => {
    const id = $('modelId').value.trim(),
      name = $('modelName').value.trim() || id;
    const ctx = Number($('ctx').value),
      out = Number($('out').value);
    const target = addingProvider ? wizard.target : provider;
    if (!id || target.models.some((entry) => entry !== m && entry.id === id)) {
      $('dialogError').textContent = '请填写不重复的模型 ID。';
      return;
    }
    if (!validLimits(ctx, out)) {
      $('dialogError').textContent = '请输入正整数，最大输出不能超过上下文上限。';
      return;
    }
    const next = { ...model(name, id, ctx, $('cap').value, m?.on ?? true, out), source: '手动配置' };
    if (addingProvider) return finishWizard([next]);
    if (m) Object.assign(m, next);
    else provider.models.push(next);
    closeModal();
    if (scene === '空目录') scene = '正常';
    draw();
    message('已保存');
  };
}
actions.addModel = () => editModel(null);
