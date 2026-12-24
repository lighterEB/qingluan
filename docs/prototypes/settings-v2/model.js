function limitField(id, label, value) {
  const values =
    id === 'ctx'
      ? [32000, 64000, 128000, 200000, 256000, 400000, 512000, 1000000]
      : [4096, 8192, 16000, 32000, 64000, 128000];
  const options = [['', '选择上限'], ...values.map((n) => [String(n), limitText(n)]), ['custom', '自定义']];
  const preset = !value ? '' : values.includes(value) ? String(value) : 'custom';
  return `<div>${field(label, select(id + 'Preset', label, options, preset))}${input(id, value, '自定义 Token 数', `type="number" min="1" aria-label="自定义${label}" ${preset === 'custom' ? '' : 'hidden'}`)}</div>`;
}
function wireLimits() {
  for (const id of ['ctx', 'out'])
    $(id + 'Preset').onchange = ({ target }) => {
      const custom = target.value === 'custom';
      $(id).hidden = !custom;
      if (custom) $(id).focus();
      else $(id).value = target.value;
    };
}
const thinkingSteps = ['关闭', '低', '标准', '高', '极高'];
const probeNames = ['短文本', '图片识别', '函数调用'];
function probeRows(p, m) {
  return (
    group(
      '分项检测',
      probeNames
        .map((title, i) =>
          row(
            title,
            btn('模拟检测', 'testPart:' + i, 'link', blocked() || !available(p, m)),
            `<span id="result${i}" role="status">${m.checks[i] || '未检测'}</span>`,
          ),
        )
        .join(''),
    ) + '<p class="note">检测结果只用于本次演示，不会改写模型配置。</p>'
  );
}
actions.testPart = (i) => {
  const { m } = editingModel;
  const results = [
    '模拟通过 · 返回文本，286 ms',
    '模拟通过 · 正确识别测试图形',
    '模拟通过 · 返回结构化调用，未执行函数',
  ];
  const timeout = scene === '检查失败' || (m.id === 'studio-chat' && i === '1');
  m.checks[i] = timeout ? '请求超时 · 能力仍未确认' : results[i];
  $('result' + i).textContent = m.checks[i];
};
function modelFields(entry) {
  const levels = thinkingSteps
    .map(
      (name) =>
        `<label><input type="checkbox" name="level" value="${name}" ${entry?.levels.includes(name) ? 'checked' : ''}>${name}</label>`,
    )
    .join('');
  const basics =
    field('模型 ID', input('modelId', entry?.id, '服务商提供的标识', entry ? 'readonly' : '')) +
    field('显示名称', input('modelName', entry?.name, '留空时使用模型 ID'));
  const options = ['未确认', '支持', '不支持'];
  return (
    group('基本信息', `<div class="pair">${basics}</div>`) +
    group(
      '模型规格',
      `<div class="pair">${limitField('ctx', '上下文上限', entry?.context)}${limitField('out', '最大输出 Token', entry?.output)}</div>`,
    ) +
    group(
      '模型能力',
      row(
        '输入类型',
        select('inputType', '输入类型', ['待确认', '仅文本', '文本和图片'], entry?.inputType ?? '待确认'),
      ) +
        row(
          '工具调用',
          select('toolSupport', '工具调用', options, entry?.toolSupport ?? '未确认'),
          '记录端点声明，不改变工具审批。',
        ) +
        row(
          '原生联网搜索',
          select('nativeSearch', '原生联网搜索', options, entry?.nativeSearch ?? '未确认'),
          '由服务商执行，不等同于本地搜索工具。',
        ) +
        row(
          '快速模式',
          `<label class="flex"><input type="checkbox" id="supportsFast" ${entry?.fast ? 'checked' : ''}>支持 Fast</label>`,
          '支持时，输入区可单独选择运行速度。',
        ),
    ) +
    group(
      '思考档位',
      `<div class="levels">${levels}</div><small>仅选择端点支持的档位。少于两档时隐藏滑块。</small>`,
    )
  );
}
function readSpecs() {
  return {
    id: $('modelId').value.trim(),
    name: $('modelName').value.trim(),
    context: Number($('ctx').value),
    output: Number($('out').value),
    inputType: $('inputType').value,
    fast: $('supportsFast').checked,
    toolSupport: $('toolSupport').value,
    nativeSearch: $('nativeSearch').value,
    levels: [...document.querySelectorAll('#specFields [name=level]:checked')].map((el) => el.value),
  };
}
function restoreSpecs(draft) {
  $('specFields').innerHTML = modelFields(draft);
  wireLimits();
  dirty = true;
}
function showModelDetail() {
  const { p, m } = editingModel;
  $('heading').innerHTML =
    `<div class="flex detailHeading">${btn(icon('back') + '模型', 'modelList', 'plain')}<span>/</span><h1 class="clip">${esc(m.name)}</h1></div><div class="actions savebar"><small id="specStatus"></small>${btn('保存修改', 'commitModel', 'primary', blocked())}</div>`;
  $('page').innerHTML =
    `<div class="content specs"><div class="ownerTitle flex">${brand(p)}${btn(esc(p.name) + icon('next'), 'ownerSettings', 'link')}<small>${m.source || (p.custom ? '自定义端点' : '内置目录')} · 示例配置</small></div>
    <p id="specError" role="alert" class="error"></p><fieldset id="specFields" ${disabled(blocked())}>${modelFields(m)}</fieldset>${probeRows(p, m)}</div>`;
  wireLimits();
  $('specStatus').textContent = dirty ? '有未保存的修改' : '';
  $('specFields').oninput = () => {
    dirty = true;
    $('specError').textContent = '';
    $('specStatus').textContent = '有未保存的修改';
  };
  actions.commitModel = () => saveSpecs(p, m, false);
}
actions.ownerSettings = () =>
  guard(() => {
    provider = editingModel.p;
    providerQuery = '';
    editingModel = null;
    page = 'providers';
    detailOpen = true;
    draw();
  });
// 新增时沿用向导；已存在的模型只在独立详情页编辑。
function addModel(addingProvider = false) {
  const target = addingProvider ? wizard.target : provider;
  showModal(
    '手动添加模型',
    `<fieldset id="specFields">${modelFields(null)}</fieldset>`,
    cancelButton() + btn('确认添加', 'commitModel', 'primary'),
    true,
  );
  wireLimits();
  actions.commitModel = () => saveSpecs(target, null, addingProvider);
}
function saveSpecs(target, m, addingProvider) {
  const next = readSpecs();
  const error = m ? $('specError') : $('dialogError');
  if (!next.id || target.models.some((other) => other !== m && other.id === next.id))
    error.textContent = '请填写不重复的模型 ID。';
  else if (!validLimits(next.context, next.output))
    error.textContent = '请输入正整数，最大输出不能超过上下文上限。';
  else if (scene === '保存失败') error.textContent = '保存失败，修改已保留。';
  else error.textContent = '';
  if (error.textContent) {
    error.scrollIntoView({ block: 'nearest' });
    return;
  }
  next.name ||= next.id;
  next.source = '手动配置';
  next.cap =
    [next.inputType === '文本和图片' ? '图片' : '', next.levels.length ? '思考' : '']
      .filter(Boolean)
      .join(' · ') || (next.inputType === '待确认' ? '待确认' : '文本');
  if (m) {
    if (!next.fast) m.preferFast = false;
    if (m.preferBudget >= next.context) m.preferBudget = 0;
    Object.assign(m, next);
    dirty = false;
    actions.modelList();
  } else {
    Object.assign(next, { on: true, checks: {} });
    if (addingProvider) return finishWizard([next]);
    target.models.push(next);
    closeModal();
    if (scene === '空目录') scene = '正常';
    openCatalog(target);
  }
  message('模型配置已保存');
}
actions.addModel = () => guard(() => addModel());
