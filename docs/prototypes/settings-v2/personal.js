const followUpHints = {
  发送后选择: '发送后逐条选择引导或排队。',
  引导当前任务: '在下一个执行节点补充要求。',
  加入队列: '当前任务和引导结束后再处理。',
};
function personal() {
  const roles = assistants.flatMap((role, i) => (role.primary ? [[String(i), role.name]] : []));
  const missing = !prefs.assistant.primary || !assistants.includes(prefs.assistant);
  if (missing) roles.unshift(['missing', '默认助手不可用']);
  const picker = select(
    'initialRole',
    '默认助手',
    roles,
    missing ? 'missing' : String(assistants.indexOf(prefs.assistant)),
    offline(),
  );
  return (
    group(
      '常规',
      preferencePicker(
        'startSpace',
        '新建对话位置',
        spaces.map((s, i) => [String(i), s]),
        '已有草稿和附件保留在原工作区。',
      ) +
        row('默认助手', picker) +
        preferencePicker(
          'policy',
          '默认工具权限',
          ['每次询问', '自动审批', '主代理自动审批'],
          '审批范围和白名单可在「权限与安全」中查看。',
        ),
    ) +
    group(
      '对话与输入',
      preferencePicker('sendKey', '发送消息', ['Enter', mod + ' + Enter'], 'Shift + Enter 换行。') +
        preferencePicker(
          'followUp',
          '后续消息行为',
          Object.keys(followUpHints),
          `<span id="behaviorHint">${followUpHints[prefs.followUp]}</span>`,
        ) +
        preferenceSwitch('thinking', '显示思考摘要', '只展示模型提供的摘要。') +
        preferenceSwitch('foldTools', '默认折叠工具调用', '等待审批和执行失败始终可见。') +
        preferenceSwitch('followLatest', '自动跟随最新消息', '向上滚动阅读时暂停跟随。'),
    ) +
    group(
      '上下文',
      preferenceSwitch('compress', '自动压缩上下文', '达到阈值时压缩，保留对话历史。') +
        preferenceSwitch('showUsage', '在顶栏显示上下文用量'),
    )
  );
}
function activeCount() {
  if (offline()) return '未知';
  const count = sessions.filter((s) => ['running', 'approval', 'stopping'].includes(s.status)).length;
  return scene === '任务中' ? Math.max(1, count) : count;
}
function about() {
  const project = 'https://github.com/lighterEB/qingluan';
  return (
    updates() +
    diagnostics() +
    group(
      '项目与反馈',
      row('开源许可', webLink(project + '/blob/main/LICENSE', 'MIT')) +
        row('项目主页', webLink(project, 'GitHub')) +
        row('问题反馈', webLink(project + '/issues', '查看问题')),
    )
  );
}
