// 目录规格是上限；会话预算只在工作台选择。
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
  for (const id of ['ctx', 'out']) {
    $(id + 'Preset').onchange = ({ target }) => {
      const custom = target.value === 'custom';
      $(id).hidden = !custom;
      if (custom) $(id).focus();
      else $(id).value = target.value;
    };
  }
}
const thinkingSteps = ['关闭', '低', '标准', '高', '极高'];
const probeNames = ['短文本', '图片识别', '函数调用'];
function probeRows(entry) {
  return `<details class="tests"><summary>分项检测</summary>
    <p class="note">仅模拟请求。文本通过不代表支持图片或工具，检测结果不会自动改写配置。</p>
    ${probeNames.map((title, i) => row(title, btn('模拟检测', 'testPart:' + i, 'link', blocked() || !available(provider, entry)), `<span id="result${i}" role="status">${entry.checks[i] || '未检测'}</span>`)).join('')}</details>`;
}
function modelFields(entry) {
  const levelOptions = thinkingSteps
    .map(
      (name) =>
        `<label><input type="checkbox" name="level" value="${name}" ${entry?.levels.includes(name) ? 'checked' : ''}>${name}</label>`,
    )
    .join('');
  const capabilities = ['待确认', '仅文本', '文本和图片'];
  const mode = entry?.inputType ?? '待确认';
  return `<div class="pair">${field('模型 ID', input('modelId', entry?.id, '服务商提供的标识', entry ? 'readonly' : ''))}${field('显示名称', input('modelName', entry?.name, '留空时使用模型 ID'))}</div>
    <div class="pair">${limitField('ctx', '上下文上限', entry?.context)}${limitField('out', '最大输出 Token', entry?.output)}</div>
    ${row('输入类型', select('inputType', '输入类型', capabilities, mode))}
    ${row('快速模式', `<label class="flex"><input type="checkbox" id="supportsFast" ${entry?.fast ? 'checked' : ''}>支持 Fast</label>`, '开启支持后，可在输入框单独选择。')}
    <div class="levels"><strong>思考档位</strong><div>${levelOptions}</div><small>不选时不显示思考入口。按端点实际支持的档位勾选。</small></div>`;
}
function editModel(entry, addingProvider = false) {
  const target = addingProvider ? wizard.target : provider;
  const readOnly = blocked();
  showModal(
    entry ? '模型配置与检测' : '手动添加模型',
    `<p class="note">${esc(target.name)} · ${entry?.source || (target.custom ? '自定义端点' : '内置目录')} · 示例配置</p>
    <fieldset class="specFields" ${disabled(readOnly)}>${modelFields(entry)}</fieldset>` +
      (entry ? probeRows(entry) : ''),
    cancelButton() + btn(entry ? '保存修改' : '确认添加', 'commitModel', 'primary', readOnly),
    true,
  );
  wireLimits();
  actions.testPart = (i) => {
    const results = [
      '模拟通过 · 返回文本，286 ms',
      '模拟通过 · 正确识别测试图形',
      '模拟通过 · 返回结构化调用，未执行函数',
    ];
    const timeout = scene === '检查失败' || (entry.id === 'studio-chat' && i === '1');
    entry.checks[i] = timeout ? '请求超时 · 能力仍未确认' : results[i];
    $('result' + i).textContent = entry.checks[i];
  };
  actions.commitModel = () => {
    const id = $('modelId').value.trim(),
      name = $('modelName').value.trim() || id;
    const context = Number($('ctx').value),
      output = Number($('out').value);
    if (!id || target.models.some((m) => m !== entry && m.id === id))
      return ($('dialogError').textContent = '请填写不重复的模型 ID。');
    if (!validLimits(context, output))
      return ($('dialogError').textContent = '请输入正整数，最大输出不能超过上下文上限。');
    if (scene === '保存失败') return ($('dialogError').textContent = '保存失败，修改已保留。');
    const levels = [...$('modal').querySelectorAll('[name=level]:checked')].map((el) => el.value);
    const image = $('inputType').value === '文本和图片';
    const cap =
      [image ? '图片' : '', levels.length ? '思考' : ''].filter(Boolean).join(' · ') ||
      ($('inputType').value === '待确认' ? '待确认' : '文本');
    const next = {
      name,
      id,
      context,
      output,
      cap,
      inputType: $('inputType').value,
      levels,
      fast: $('supportsFast').checked,
      source: '手动配置',
    };
    if (entry) Object.assign(entry, next);
    else {
      Object.assign(next, { on: true, checks: {} });
      if (addingProvider) return finishWizard([next]);
      target.models.push(next);
    }
    closeModal();
    if (scene === '空目录') scene = '正常';
    draw();
    message('模型配置已保存');
  };
}
actions.addModel = () => editModel(null);
actions.specs = (i) => editModel(provider.models[i]);
