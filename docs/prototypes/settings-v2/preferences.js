const prefs = {
  compact: false,
  thinking: true,
  font: '标准',
  depth: '标准',
  policy: '每次询问',
  trust: '首次询问',
  trusted: true,
  proxy: '',
  transport: '自动',
  retry: true,
  compress: true,
  warm: '关闭',
};
const preferenceSwitch = (key, title, desc = '') =>
  row(title, sw(title, prefs[key], 'pref:' + key, page !== 'appearance' && offline()), desc);
const preferencePicker = (key, title, items, desc = '') =>
  row(title, select(key, title, items, prefs[key], page !== 'appearance' && offline()), desc);
actions.pref = (key) => {
  prefs[key] = !prefs[key];
  document.documentElement.classList.toggle('compact', prefs.compact);
  document.querySelector(`[data-act="pref:${key}"]`).setAttribute('aria-checked', prefs[key]);
};
$('page').addEventListener('change', (e) => {
  if (e.target.tagName === 'SELECT' && Object.hasOwn(prefs, e.target.id))
    prefs[e.target.id] = e.target.value;
});
function showPreference() {
  const views = { appearance, shortcuts, defaults, permissions, network, data, diagnostics, updates };
  $('page').innerHTML = `<div class="content">${views[page]()}</div>`;
  if (page === 'shortcuts') $('shortcutFilter').oninput = shortcutRows;
  if (page === 'defaults')
    $('defaultPicker').onchange = (e) => {
      defaultModel = availableModels()[+e.target.value]?.m || null;
      draw();
    };
}
function appearance() {
  const sample = (kind) =>
    `<div class="sample ${kind}"><aside><i></i><i></i><i></i></aside><article><b></b><i></i><i></i><span></span></article></div>`;
  return (
    group(
      '主题',
      `<div class="previewGrid">${['浅色', '深色', '跟随系统'].map((v, i) => `<button class="preview" aria-pressed="${theme === v}" data-act="theme:${v}"><div class="mini">${i === 2 ? sample('') + sample('dark') : sample(i ? 'dark' : '')}</div>${v}</button>`).join('')}</div>`,
    ) +
    group('界面', preferenceSwitch('compact', '紧凑模式', '减少列表和控件之间的间距。')) +
    group(
      '对话',
      preferencePicker('font', '对话字号', ['小', '标准', '大'], '仅调整对话正文。') +
        preferenceSwitch('thinking', '显示思考过程', '仅展示模型实际返回的思考内容或摘要。'),
    )
  );
}
actions.theme = applyTheme;
const keyNames = ['新建对话', '命令面板', '显示或隐藏侧栏', '发送消息', '插入换行', '关闭弹层'];
const mod = /Mac/.test(navigator.platform) ? '⌘' : 'Ctrl';
const initialKeys = ['N', 'K', 'B'].map((s) => mod + ' ' + s).concat(['Enter', 'Shift Enter', 'Esc']);
let keys = [...initialKeys];
function shortcuts() {
  $('actions').innerHTML = btn('恢复默认', 'resetKeys');
  return (
    search('shortcutFilter', '搜索操作') +
    '<div id="keyRows" style="margin-top:20px">' +
    keyList('') +
    '</div>'
  );
}
function keyList(query) {
  return (
    keyNames
      .map((name, i) =>
        name.includes(query)
          ? row(
              name,
              `<div class="flex"><kbd>${keys[i]}</kbd>${i < 3 ? btn('修改', 'record:' + i, 'link') : '<small style="padding:0 8px">固定</small>'}</div>`,
            )
          : '',
      )
      .join('') || empty('没有匹配的快捷键')
  );
}
function shortcutRows() {
  $('keyRows').innerHTML = keyList($('shortcutFilter').value.trim());
}
actions.resetKeys = () =>
  ask(
    '恢复默认快捷键？',
    '这会替换当前自定义快捷键。',
    '恢复默认',
    () => {
      keys = [...initialKeys];
      shortcutRows();
    },
    false,
  );
actions.record = (i) => {
  showModal(
    '修改快捷键',
    `<p>${keyNames[i]}</p><p class="hint">按下 ${mod} 和一个字母或数字，按 Esc 取消。</p><kbd id="recorded">${keys[i]}</kbd>`,
    cancelButton() + btn('确认', 'applyKey', 'primary', true),
  );
  const keyBox = $('recorded');
  const listen = (e) => {
    if (
      e.isComposing ||
      !(e.metaKey || e.ctrlKey) ||
      e.altKey ||
      e.shiftKey ||
      !/^([a-z]|\d)$/i.test(e.key)
    )
      return;
    e.preventDefault();
    const value = mod + ' ' + e.key.toUpperCase();
    const invalid =
      keys.some((k, index) => index !== +i && k === value) || 'ACVXZQW'.includes(e.key.toUpperCase());
    keyBox.textContent = value;
    $('dialogError').textContent = invalid ? '此组合键已占用或由系统保留。' : '';
    $('modal').querySelector('[data-act=applyKey]').disabled = invalid;
  };
  $('modal').addEventListener('keydown', listen);
  $('modal').addEventListener('close', () => $('modal').removeEventListener('keydown', listen), {
    once: true,
  });
  actions.applyKey = () => {
    keys[i] = keyBox.textContent;
    closeModal();
    shortcutRows();
  };
};
const availableModels = () =>
  providers.flatMap((p) =>
    p.models.filter((m) => available(p, m)).map((m) => ({ m, p, label: m.name + ' · ' + p.name })),
  );
function defaults() {
  const models = availableModels(),
    index = models.findIndex((x) => x.m === defaultModel),
    missing = !!defaultModel && index === -1;
  const levels = (defaultModel ?? models[0]?.m)?.levels ?? [];
  const values = [['-1', '自动选择可用模型'], ...models.map((x, i) => [String(i), x.label])];
  if (missing) values.unshift(['missing', defaultModel.name + ' · 不可用']);
  const picker = select(
    'defaultPicker',
    '默认模型',
    values,
    missing ? 'missing' : String(index),
    offline(),
  );
  return (
    group(
      '应用默认',
      row(
        '默认模型',
        picker,
        missing
          ? '<span class="bad">指定的模型不可用，请重新选择。</span>'
          : '用于没有单独指定模型的助手与会话。',
      ) +
        (!levels.length || missing
          ? row('思考深度', '<small>当前模型未提供可选档位</small>')
          : row(
              '默认思考深度',
              select(
                'depth',
                '默认思考深度',
                levels,
                levels.includes(prefs.depth) ? prefs.depth : levels[0],
                offline(),
              ),
            )),
    ) +
    group(
      '配置优先级',
      row(
        '会话指定 → 助手默认 → 应用默认',
        btn('管理模型服务', 'nav:providers', 'link'),
        '切换默认模型不会改变正在执行的任务。',
      ),
    )
  );
}
function permissions() {
  const policies = [
    ['每次询问', '每次调用工具前请求确认。'],
    ['自动审批', '放行工作区内的常规文件操作和只读检索，其他操作仍需确认。'],
    ['主代理自动审批', '按安全规则和白名单放行，其余操作仍需确认。'],
  ];
  return (
    group(
      '默认工具权限',
      policies
        .map(
          ([name, desc], i) =>
            `<label class="choice"><input type="radio" name="policy" data-act="policy:${i}" ${prefs.policy === name ? 'checked' : ''} ${disabled(offline())}><div><strong>${name}</strong><small>${desc}</small></div></label>`,
        )
        .join('') +
        (prefs.policy === policies[2][0]
          ? row('自动审批白名单', btn('查看规则', 'allowlist'), '高风险红线操作始终需要确认。')
          : ''),
    ) +
    group(
      '工作区信任',
      preferencePicker('trust', '工作区本地资源', ['首次询问', '始终拒绝']) +
        row(
          'qingluan',
          btn(prefs.trusted ? '撤销信任' : '信任工作区', 'trust', '', offline()),
          prefs.trusted ? '已信任' : '未信任',
        ),
    ) +
    '<p class="note">工具使用当前应用的系统权限。审批和工作区信任不提供系统沙箱。完全访问只能在会话中开启。</p>'
  );
}
actions.policy = (i) => {
  prefs.policy = ['每次询问', '自动审批', '主代理自动审批'][i];
  draw();
};
actions.allowlist = () =>
  showModal(
    '自动审批白名单',
    row('只读搜索', 'grep · find') +
      row('查看状态', 'git status') +
      '<p class="hint">示例规则不允许命令串接、管道或重定向。</p>',
    btn('关闭', 'cancel'),
  );
actions.trust = () => {
  const action = prefs.trusted ? '撤销信任' : '信任工作区';
  ask(
    `${action}？`,
    '此设置影响 qingluan 本地技能和扩展的加载，不改变工具审批策略。',
    action,
    () => {
      prefs.trusted = !prefs.trusted;
      draw();
    },
    prefs.trusted,
  );
};
function network() {
  return (
    group(
      '网络',
      row('HTTP 代理', btn('配置…', 'proxy', '', offline()), esc(prefs.proxy || '跟随系统')) +
        preferencePicker('transport', '传输方式', ['自动', 'SSE', 'WebSocket', 'WebSocket（缓存会话）']),
    ) +
    group('请求', preferenceSwitch('retry', '失败后自动重试')) +
    group(
      '上下文',
      preferenceSwitch('compress', '自动压缩', '达到压缩阈值时整理上下文，保留原始对话历史。') +
        preferencePicker('warm', '缓存预热', ['关闭', '流式期间', '空闲期间']),
    )
  );
}
actions.proxy = () =>
  showModal(
    '设置代理',
    field('代理地址', input('proxyUrl', prefs.proxy, 'http://127.0.0.1:7890')) +
      '<p class="note">留空时跟随系统设置。请勿在地址中填写密码。</p>',
    cancelButton() + btn('保存修改', 'saveProxy', 'primary'),
  );
actions.saveProxy = () => {
  const url = $('proxyUrl').value.trim();
  if (url && !validAddress(url))
    return ($('dialogError').textContent = '请输入有效的 HTTP 或 HTTPS 地址。');
  prefs.proxy = url;
  closeModal();
  draw();
};
const archives = [
  '代码结构检查',
  '整理项目文档',
  '模型目录验证',
  '历史会话恢复',
  '修正主题颜色',
  '窗口尺寸检查',
];
function data() {
  return (
    group(
      '对话数据',
      row('对话数量', 22 + archives.length) +
        row(
          '已归档对话',
          `<div class="flex">${archives.length}${btn('查看归档', 'archives', 'link', !archives.length)}</div>`,
        ) +
        row('未发送草稿', 2),
    ) +
    group(
      '清理数据',
      row(
        '清空已归档对话',
        btn('清空归档', 'clearArchive', 'plain bad', !archives.length || offline()),
        '不会删除工作区中的文件或未归档对话。',
      ),
    )
  );
}
actions.archives = () =>
  showModal(
    '已归档对话',
    archives.map((title) => row(title, '<small>只读</small>')).join(''),
    btn('关闭', 'cancel'),
  );
actions.clearArchive = () =>
  ask(
    '清空归档？',
    `将删除 ${archives.length} 条示例归档记录和相关草稿，不影响真实数据。`,
    '清空归档',
    () => {
      archives.length = 0;
      draw();
    },
  );
function diagnostics() {
  const active = offline() ? '未知' : scene === '任务中' ? '1' : '0';
  const status = offline() ? '连接断开' : '正常';
  return (
    group(
      '运行状态',
      row('运行环境', `<span class="${offline() ? 'bad' : 'ok'}">${status}</span>`) +
        row('运行模式', '桌面本地') +
        row('活动任务', active),
    ) +
    group(
      '诊断',
      row('脱敏诊断摘要', btn('预览摘要', 'summary'), '不含凭据、地址、路径、日志或对话内容。') +
        row('运行环境', btn('重启运行环境', 'restart', '', offline())),
    ) +
    '<details><summary>技术详情</summary>' +
    row('内置 Node.js', '26.13.1') +
    row('Pi SDK', '1.10.0') +
    '</details>'
  );
}
actions.summary = () =>
  showModal(
    '诊断摘要',
    `<pre>青鸾 · 设计预览\n模式：桌面本地\n连接：${offline() ? '断开' : '正常'}\n活动任务：${offline() ? '未知' : scene === '任务中' ? 1 : 0}</pre>`,
    btn('关闭', 'cancel') + btn('复制摘要', 'copySummary', 'primary'),
  );
actions.copySummary = async () => {
  try {
    await navigator.clipboard.writeText($('modal').querySelector('pre').textContent);
    closeModal();
    message('已复制摘要');
  } catch {
    $('dialogError').textContent = '无法访问剪贴板，请选中文字复制。';
  }
};
actions.restart = () =>
  ask(
    '重启运行环境？',
    scene === '任务中' ? '正在执行的示例任务将停止。' : '此操作只模拟重启，不会中断真实任务。',
    '模拟重启',
    () => {
      scene = '正常';
      draw();
      message('模拟重启完成');
    },
    scene === '任务中',
  );
let updateResult = '尚未检查';
function updates() {
  return (
    `<div class="flex" style="gap:14px;margin-bottom:30px"><img width="54" height="54" src="../../assets/icons/app-icon-128.png" alt=""><div><h2>青鸾</h2><small>桌面版 · 设计预览</small></div></div>` +
    group(
      '版本信息',
      row('更新渠道', '预览版') + row('更新状态', btn('检查更新', 'checkUpdate', 'primary'), updateResult),
    ) +
    group(
      '版本说明',
      '<p>模型服务可按名称搜索，连接状态与模型验证结果分别显示。</p><p class="hint">此处仅演示检查过程，不会下载或安装应用。</p>',
    )
  );
}
actions.checkUpdate = (_, source) => {
  source.disabled = true;
  source.textContent = '检查中…';
  setTimeout(() => {
    if (!source.isConnected) return;
    updateResult = '示例渠道暂无新版本';
    draw();
  }, 650);
};
const rules = [
  ['个人规则', '优先使用简体中文回答。\n\n涉及代码时，请说明修改位置与验证结果。'],
  ['全局追加指令', '先确认目标和范围，保留已有的用户数据。'],
  ['替换系统指令', ''],
];
const templates = [
  ['检查变更', '检查当前工作区中的 $1，说明变更影响。'],
  ['整理笔记', '整理以下笔记：$@'],
];
let ruleIndex = 0,
  promptTab = 0;
function showPrompts() {
  $('actions').innerHTML = promptTab
    ? btn(icon('plus') + '新建模板', 'template:new', 'primary', offline())
    : btn('预览', 'previewRules');
  $('page').innerHTML =
    `<div class="editPage">${tabs(['常驻规则', '提示词模板'], promptTab, 'promptTab')}<div class="scroller" id="editor"></div></div>`;
  if (promptTab) {
    $('editor').innerHTML = templates
      .map(([name, text], i) => row(esc(name), btn('编辑', 'template:' + i, '', offline()), esc(text)))
      .join('');
    return;
  }
  $('editor').innerHTML = `<div class="tool">${select(
    'ruleIndex',
    '编辑规则',
    rules.map(([name], i) => [String(i), name]),
    String(ruleIndex),
  )}<small>个人 · 所有工作区</small></div>
   <textarea id="rules" aria-label="规则内容" placeholder="留空时使用默认系统指令">${esc(rules[ruleIndex][1])}</textarea>
   <p class="hint">${ruleIndex === 2 ? '替换默认系统指令后，追加指令仍会生效。' : '保存后将在后续轮次生效。'}</p>
   <div class="actions savebar"><small id="ruleStatus"></small>${btn('放弃修改', 'discardRule', 'plain')}${btn('保存修改', 'saveRule', 'primary')}</div>`;
  $('rules').oninput = rulesChanged;
  $('ruleIndex').onchange = (e) => {
    const next = Number(e.target.value);
    e.target.value = String(ruleIndex);
    guard(() => {
      ruleIndex = next;
      draw();
    });
  };
  rulesChanged();
}
function rulesChanged() {
  dirty = $('rules').value !== rules[ruleIndex][1];
  $('ruleStatus').textContent = dirty ? '有未保存的修改' : '';
  $('editor').querySelector('.primary').disabled = !dirty || offline();
  $('editor').querySelector('.plain').disabled = !dirty;
}
actions.promptTab = (i) =>
  guard(() => {
    promptTab = Number(i);
    draw();
  });
actions.saveRule = () => {
  rules[ruleIndex][1] = $('rules').value;
  rulesChanged();
  $('ruleStatus').textContent = '已保存';
};
actions.discardRule = () => {
  dirty = false;
  draw();
};
actions.previewRules = () =>
  showModal(
    '规则预览',
    rules
      .map(([name, text], i) =>
        group(name, `<pre>${esc((i === ruleIndex ? $('rules').value : text) || '未设置')}</pre>`),
      )
      .join('') + '<small>仅预览当前个人配置，不包含工作区与助手指令。</small>',
    btn('关闭', 'cancel'),
    true,
  );
actions.template = (i) => {
  const [name, text] = templates[i] || ['', ''];
  showModal(
    i === 'new' ? '新建模板' : '编辑模板',
    field('名称', input('templateName', name)) +
      field('模板正文', `<textarea id="templateText" rows="8">${esc(text)}</textarea>`),
    cancelButton() + btn('保存修改', 'saveTemplate', 'primary'),
  );
  actions.saveTemplate = () => {
    const values = [$('templateName').value.trim(), $('templateText').value.trim()];
    if (!values.every(Boolean)) return ($('dialogError').textContent = '请填写名称和模板正文。');
    if (i === 'new') templates.push(values);
    else templates[i] = values;
    closeModal();
    draw();
  };
};
