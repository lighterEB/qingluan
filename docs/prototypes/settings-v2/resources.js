const assistants = [
  ['默认助手', 'general', '处理日常问答和工作区任务。'],
  ['代码评审', 'reviewer', '审查代码变更，按严重性列出问题并注明位置。'],
  ['架构设计', 'architect', '分析模块职责，比较方案和迁移成本。'],
  ['排障调试', 'debugger', '先收集错误堆栈和最小复现，再提出修复方案。'],
  ['产品设计', 'designer', '检查界面布局、文案和关键交互。'],
  ['深度研究', 'research', '交叉核对来源，区分结论和待验证项。'],
  ['数据分析', 'analyst', '分析数据并说明假设与限制。'],
  ['构建运维', 'devops', '核对构建环境和发布产物。'],
].map(([name, avatar, text]) => ({
  name,
  avatar,
  text,
  primary: true,
  delegate: avatar !== 'general',
  skills: '全部可用技能',
  model: null,
  scope: '内置',
}));
const skill = (name, id, scope, text, on = true) => ({ name, scope, id, on, text: `# ${name}\n\n${text}` });
const libraries = {
  assistants: { label: '助手', add: '新建助手', items: assistants },
  skills: {
    label: '技能',
    add: '新建技能',
    items: [
      skill(
        '代码评审',
        'review',
        '个人',
        '1. 阅读变更与相关测试。\n2. 按风险列出问题，注明文件与行号。\n3. 说明未验证项。',
      ),
      skill('整理文档', 'docs', '工作区', '核对用户文档与实际行为，标记失效链接。'),
      skill('构建检查', 'build', '扩展包', '检查平台、依赖和版本号。不要自动发布。', false),
    ],
  },
  mcp: {
    label: '服务',
    add: '添加服务',
    items: [
      {
        name: 'Filesystem',
        kind: 'Stdio',
        scope: '个人',
        url: 'workspace-files',
        on: true,
        tools: ['read_file', 'list_directory'],
        result: '测试成功 · 94 ms',
      },
      {
        name: 'Issue Tracker',
        kind: 'Streamable HTTP',
        scope: '工作区',
        url: 'https://issues.example.com/mcp',
        on: true,
        tools: [],
      },
      { name: 'Browser', kind: 'Stdio', scope: '个人', url: 'browser-tools', on: false, tools: [] },
    ],
  },
  extensions: {
    label: '扩展包',
    add: '安装扩展包',
    items: [
      {
        name: '开发工具集',
        kind: 'npm',
        scope: '个人',
        url: 'npm:@example/dev-tools',
        version: '1.2.0',
        on: true,
      },
      {
        name: '项目辅助工具',
        kind: 'Git',
        scope: '工作区',
        url: 'https://example.com/project-tools.git',
        version: '0.6.1',
        on: true,
      },
      { name: '本地扩展', kind: '本地文件', scope: '个人', url: 'extensions/format.ts', on: false },
    ],
  },
};
const libraryViews = {};
const libView = () =>
  (libraryViews[page] ??= { index: 0, filter: '', scope: '全部来源', tab: 0, scroll: 0 });
const activeItem = () => libraries[page].items[libView().index];
function resourceMark(item) {
  return item.avatar
    ? `<span class="mark avatar"><img src="../../apps/client/assets/avatars/avatar-${item.avatar}.svg" alt=""></span>`
    : `<span class="mark custom">${icon(page)}</span>`;
}
function showLibrary() {
  const view = libView(),
    lib = libraries[page];
  $('actions').innerHTML =
    (page === 'assistants' ? btn('协作流水线', 'pipelines') : '') +
    (page === 'extensions' ? btn('重载资源', 'reload', '', offline()) : '') +
    (['mcp', 'skills'].includes(page) ? btn('导入', 'importResource', '', offline()) : '') +
    btn(icon('plus') + lib.add, 'createResource', 'primary', offline());
  split(lib.label, view.filter, (q) => {
    view.filter = q;
    resourceList();
  });
  if (page !== 'assistants') {
    const scopes = ['全部来源', ...new Set(lib.items.map((item) => item.scope))];
    $('objects').insertAdjacentHTML(
      'beforebegin',
      `<div style="margin:6px 14px">${select('originFilter', '来源', scopes, view.scope)}</div>`,
    );
    $('originFilter').onchange = (e) => {
      view.scope = e.target.value;
      resourceList();
    };
  }
  resourceList();
  resourceDetail();
  $('objects').scrollTop = view.scroll;
  $('objects').onscroll = (e) => {
    view.scroll = e.target.scrollTop;
  };
}
function resourceList() {
  const view = libView(),
    lib = libraries[page];
  const matches = lib.items.filter(
    (m) =>
      (m.name + ' ' + (m.id || '')).toLowerCase().includes(view.filter.trim().toLowerCase()) &&
      (view.scope === '全部来源' || m.scope === view.scope),
  );
  $('objects').innerHTML = matches.length
    ? `<div class="label">${lib.label} · ${matches.length}</div>` +
      matches
        .map((item) => {
          const i = lib.items.indexOf(item),
            active = i === view.index;
          const info = item.kind || (item.id ? '/skill:' + item.id : '');
          return `<button class="item ${active ? 'active' : ''}" aria-pressed="${active}" data-act="object:${i}">${resourceMark(item)}<span class="clip">${esc(item.name)}<small class="clip">${esc([item.scope, info].filter(Boolean).join(' · '))}</small></span>${item.on === false ? '<small>停用</small>' : ''}${entryArrow()}</button>`;
        })
        .join('')
    : empty('没有匹配的内容');
}
actions.object = (i) => {
  const view = libView();
  view.index = Number(i);
  view.tab = 0;
  resourceList();
  resourceDetail();
  openDetail();
};
function resourceDetail() {
  const item = activeItem(),
    v = libView();
  if (!item) {
    $('detail').innerHTML = empty('暂无' + libraries[page].label);
    return;
  }
  const status = [
    item.scope,
    item.on === false ? '已停用' : item.on ? '已启用' : '',
    item.pending ? '待重载' : '',
  ]
    .filter(Boolean)
    .join(' · ');
  const labels = { assistants: ['基本设置', '角色指令', '技能'], mcp: ['概览', '工具', '配置'] }[page];
  $('detail').innerHTML =
    detailTitle(
      resourceMark(item),
      item.name,
      status,
      (page === 'assistants' ? '' : sw('启用 ' + item.name, item.on, 'resourceToggle', offline())) +
        more('resourceMenu', '更多操作'),
    ) +
    (labels ? tabs(labels, v.tab, 'resourceTab') : '') +
    '<div class="scroller" id="resourceBody"></div>';
  const render = { assistants: assistantBody, skills: skillBody, mcp: mcpBody, extensions: extensionBody };
  $('resourceBody').innerHTML = render[page](item, v.tab);
  if ($('assistantModel'))
    $('assistantModel').onchange = (e) => {
      item.model = availableModels()[Number(e.target.value)]?.m ?? null;
    };
  if ($('skillMode'))
    $('skillMode').onchange = (e) => {
      item.skills = e.target.value;
      resourceDetail();
    };
  if ($('exposure'))
    $('exposure').onchange = (e) => {
      item.exposure = e.target.value;
    };
}
actions.resourceTab = (i) => {
  libView().tab = Number(i);
  resourceDetail();
};
function assistantBody(item, tab) {
  if (tab === 1)
    return group(
      '角色指令',
      `<pre>${esc(item.text)}</pre><div class="actions">${btn('编辑指令', 'editResource', '', offline())}</div>`,
    );
  if (tab === 2)
    return (
      group(
        '技能范围',
        row(
          '技能选择',
          select('skillMode', '技能选择', ['全部可用技能', '指定技能'], item.skills, offline()),
        ) +
          (item.skills === '指定技能'
            ? libraries.skills.items
                .map(
                  (s, i) =>
                    `<label class="choice"><input type="checkbox" data-skill="${i}" ${item.chosen?.includes(s.id) ? 'checked' : ''} ${disabled(offline())}>${esc(s.name)} <small>${s.on ? s.scope : '已停用'}</small></label>`,
                )
                .join('')
            : ''),
      ) + '<p class="note">技能选择不会授予额外的工具权限。</p>'
    );
  const choices = availableModels();
  const index = choices.findIndex((x) => x.m === item.model);
  const options = [['-1', '跟随应用默认'], ...choices.map((x, i) => [String(i), x.label])];
  const missing = item.model && index < 0;
  if (missing) options.unshift(['missing', item.model.name + ' · 不可用']);
  const readOnly = ['reviewer', 'architect', 'designer', 'research'].includes(item.avatar);
  return (
    group(
      '模型',
      row(
        '默认模型',
        select('assistantModel', '助手默认模型', options, missing ? 'missing' : String(index), offline()),
      ) + row('思考深度', '跟随应用默认'),
    ) +
    group(
      '角色与权限',
      row('可作为主对话助手', sw('可作为主对话助手', item.primary, 'role:primary', offline())) +
        row('允许被委派为子代理', sw('允许被委派为子代理', item.delegate, 'role:delegate', offline())) +
        row('工具范围', readOnly ? '只读工具' : '跟随会话权限'),
    ) +
    group('角色指令', `<p>${esc(item.text)}</p>`)
  );
}
actions.role = (key) => {
  const item = activeItem();
  item[key] = !item[key];
  resourceDetail();
};
function skillBody(item) {
  const cmd = '/skill:' + item.id;
  return (
    row('调用命令', `<code>${esc(cmd)}</code>`) +
    row('使用范围', item.scope) +
    `<div class="between" style="margin:20px 0 10px"><h3>技能正文</h3>${item.scope === '个人' ? btn('编辑技能', 'editResource', '', offline()) : '<small>只读</small>'}</div><pre>${esc(item.text)}</pre>` +
    (item.pending ? btn('重载资源', 'reload', 'link', offline()) : '')
  );
}
function mcpBody(item, tab) {
  if (tab === 1)
    return item.tools.length
      ? group(
          '最近探测到的工具',
          item.tools.map((name) => row(`<code>${esc(name)}</code>`, '继承服务设置')).join(''),
        )
      : empty('尚未获取工具列表', btn('测试连接', 'mcpCheck', '', offline() || !item.on));
  if (tab === 2)
    return (
      group(
        '连接配置',
        row('传输方式', item.kind) +
          row(item.kind === 'Stdio' ? '启动命令' : '服务地址', `<code>${esc(item.url)}</code>`) +
          row('作用范围', item.scope),
      ) + btn('编辑配置', 'editResource', '', offline())
    );
  return (
    group(
      '服务信息',
      row('传输方式', item.kind) +
        row('作用范围', item.scope) +
        row('最近测试', btn('测试连接', 'mcpCheck', '', offline() || !item.on), item.result || '尚未测试'),
    ) +
    group(
      '工具',
      row(
        '工具暴露方式',
        select(
          'exposure',
          '工具暴露方式',
          ['按需发现', '直接提供', '通过脚本调用', '隐藏'],
          item.exposure || '按需发现',
          offline(),
        ),
      ),
    ) +
    '<p class="note">测试结束后关闭连接，测试结果不代表持续在线。</p>'
  );
}
actions.mcpCheck = (_, source) => {
  const item = activeItem();
  source.disabled = true;
  source.textContent = '测试中…';
  setTimeout(() => {
    if (!source.isConnected) return;
    item.result = scene === '检查失败' ? '连接超时' : '测试成功 · 126 ms';
    if (scene !== '检查失败' && !item.tools.length) item.tools = ['list_items', 'get_item'];
    resourceDetail();
  }, 550);
};
function extensionBody(item) {
  return (
    group(
      '安装信息',
      row('来源', `<code>${esc(item.url)}</code>`) +
        row('版本', esc(item.version || '未知')) +
        row('作用范围', item.scope) +
        row('加载状态', item.pending ? '待重载' : item.on ? '已加载' : '已停用'),
    ) +
    (item.kind === '本地文件'
      ? ''
      : group(
          '包含的资源',
          row('技能', btn('查看技能', 'nav:skills', 'link'), '技能正文与启停在技能页管理。'),
        )) +
    btn(item.kind === '本地文件' ? '移除引用' : '卸载扩展包', 'removeResource', 'plain bad', offline())
  );
}
actions.resourceToggle = () => {
  const item = activeItem();
  item.on = !item.on;
  if (page !== 'mcp') item.pending = true;
  resourceList();
  resourceDetail();
};
actions.reload = () => {
  for (const lib of [libraries.skills, libraries.extensions])
    for (const item of lib.items) item.pending = false;
  resourceDetail();
  message('已重载示例资源');
};
actions.pipelines = () =>
  showModal(
    '协作流水线',
    group(
      '规划、实现与评审',
      row('01　规划', '架构设计') + row('02　实现', '默认助手') + row('03　评审', '代码评审'),
    ) +
      group(
        '定位、修复与核验',
        row('01　定位', '排障调试') + row('02　修复', '默认助手') + row('03　核验', '构建运维'),
      ),
    btn('关闭', 'cancel'),
  );
actions.resourceMenu = (_, source) => {
  const item = activeItem(),
    opts = [];
  if (page === 'assistants') opts.push(['复制助手', () => resourceForm(null, item), '', offline()]);
  if (page !== 'extensions' && (page !== 'skills' || item.scope === '个人'))
    opts.push(['编辑', 'editResource', '', offline()]);
  if (page === 'skills')
    opts.push([
      '查看命令',
      () => showModal('调用命令', `<pre>/skill:${esc(item.id)}</pre>`, btn('关闭', 'cancel')),
    ]);
  if (item.scope !== '内置' && !(page === 'skills' && item.scope !== '个人'))
    opts.push([page === 'extensions' ? '移除扩展' : '删除', 'removeResource', 'bad', offline()]);
  menu(
    source,
    opts.map(([label, fn, ...args]) => [label, typeof fn === 'string' ? actions[fn] : fn, ...args]),
  );
};
actions.removeResource = () => {
  const item = activeItem(),
    lib = libraries[page];
  const verb = page === 'extensions' ? (item.kind === '本地文件' ? '移除引用' : '卸载') : '删除';
  ask(
    `${verb}「${item.name}」？`,
    verb === '移除引用' ? '只移除引用，不删除本地文件。' : '此操作将移除当前示例配置。',
    verb,
    () => {
      lib.items.splice(lib.items.indexOf(item), 1);
      if (page === 'skills')
        for (const role of assistants) role.chosen = role.chosen?.filter((id) => id !== item.id);
      delete libraryViews[page];
      detailOpen = false;
      draw();
    },
  );
};
actions.createResource = () => resourceForm();
actions.editResource = () => resourceForm(activeItem());
function resourceForm(item, copy) {
  const lib = libraries[page],
    source = item || copy,
    assistant = page === 'assistants',
    isSkill = page === 'skills';
  const kind = page === 'mcp' ? ['Stdio', 'Streamable HTTP'] : ['npm', 'Git', '本地文件'];
  let fields = field(
    '名称',
    input('entryName', (source?.name || '') + (copy ? ' 副本' : ''), '', disabled(item?.scope === '内置')),
  );
  if (isSkill)
    fields += field('技能标识', input('entryId', item?.id, '小写字母、数字或连字符', disabled(item)));
  if (assistant || isSkill)
    fields += field(
      assistant ? '角色指令' : '技能正文',
      `<textarea id="entryText" rows="7">${esc(source?.text)}</textarea>`,
    );
  else
    fields +=
      field('类型', select('entryKind', '类型', kind, item?.kind)) +
      field('作用范围', select('entryScope', '作用范围', ['个人', '工作区'], item?.scope, !!item)) +
      field(page === 'mcp' ? '命令或服务地址' : '安装来源', input('entryUrl', item?.url)) +
      '<p class="note">仅使用示例信息，不输入凭据。原型不运行命令或安装软件。</p>';
  showModal(
    item ? '编辑' + lib.label : lib.add,
    fields,
    cancelButton() + btn(item ? '保存修改' : '确认添加', 'saveResource', 'primary'),
  );
  actions.saveResource = () => {
    const name = $('entryName').value.trim();
    if (!name || lib.items.some((x) => x !== item && x.name === name))
      return ($('dialogError').textContent = '请填写不重复的名称。');
    const next = { ...source, name, scope: item?.scope || '个人' };
    if (assistant || isSkill) {
      next.text = $('entryText').value.trim();
      if (!next.text) return ($('dialogError').textContent = '请填写正文。');
      if (isSkill) {
        next.id = $('entryId').value.trim();
        if (!/^[a-z0-9-]{1,64}$/.test(next.id) || lib.items.some((x) => x !== item && x.id === next.id))
          return ($('dialogError').textContent = '请填写有效且不重复的技能标识。');
        next.on ??= true;
      } else {
        next.primary ??= true;
        next.delegate ??= false;
        next.model ??= null;
        next.skills ??= '全部可用技能';
      }
    } else {
      next.url = $('entryUrl').value.trim();
      if (!next.url) return ($('dialogError').textContent = '请填写来源或连接信息。');
      next.kind = $('entryKind').value;
      next.scope = $('entryScope').value;
      next.on ??= true;
      next.tools = [];
      next.result = '';
    }
    if (!item) lib.items.push(next);
    else Object.assign(item, next);
    Object.assign(libView(), { index: lib.items.indexOf(item || next), filter: '', scope: '全部来源' });
    detailOpen = true;
    closeModal();
    draw();
    message('已保存');
  };
}
actions.importResource = () => {
  const isMcp = page === 'mcp';
  showModal(
    '导入' + libraries[page].label,
    `<p class="note">仅演示导入流程，不读取磁盘。</p><pre>${isMcp ? '示例服务 · Streamable HTTP' : '摘要整理 · SKILL.md'}</pre>`,
    cancelButton() + btn('导入示例', 'importExample', 'primary'),
  );
  actions.importExample = () => {
    const item = isMcp
      ? {
          name: '示例服务',
          kind: 'Streamable HTTP',
          scope: '个人',
          url: 'https://example.com/mcp',
          on: false,
          tools: [],
        }
      : skill('摘要整理', 'summary', '导入', '用三句话概括文档。');
    const lib = libraries[page];
    if (lib.items.some((x) => x.name === item.name || (!isMcp && x.id === item.id)))
      return ($('dialogError').textContent = '该示例已存在。');
    lib.items.push(item);
    delete libraryViews[page];
    libView().index = lib.items.length - 1;
    detailOpen = true;
    closeModal();
    draw();
  };
};
$('page').addEventListener('change', (event) => {
  if (event.target.dataset.skill === undefined) return;
  const item = activeItem(),
    id = libraries.skills.items[event.target.dataset.skill].id;
  item.chosen = event.target.checked ? [...(item.chosen || []), id] : item.chosen.filter((x) => x !== id);
});
