import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/chat/attachment_models.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/chat/composer.dart';
import 'package:qingluan/features/session/session_provider.dart';
import 'package:qingluan/features/session/sidebar_sections.dart';

import '../test/workbench/workbench_test_support.dart';
import 'qa_frames.dart';

const _frame = Key('workbench-density');
const _desktop = Size(1280, 800);
const _small = Size(900, 600);

FakeRuntimeState _fixture() {
  final fake = FakeRuntimeState();
  fake.assistants.single['description'] = '通用对话、编码与跨角色任务协调';
  for (final (icon, name, description) in const [
    ('reviewer', '代码评审', '审查变更风险、边界条件与工程规范'),
    ('architect', '架构设计', '梳理模块边界、数据模型与技术取舍'),
    ('debugger', '排障调试', '定位故障根因、复现问题与验证修复'),
    ('designer', '产品设计', '打磨界面信息层级、交互流程与文案'),
    ('research', '深度研究', '检索源码文档、对比方案并提炼依据'),
    ('analyst', '数据分析', '解析日志指标、统计数据与性能瓶颈'),
    ('devops', '构建运维', '处理构建脚本、CI 流水线与环境检查'),
  ]) {
    fake.assistants.add({
      'id': 'builtin-$icon',
      'icon': icon,
      'name': name,
      'description': description,
      'isBuiltin': true,
      if (const {
        'reviewer',
        'architect',
        'designer',
        'research',
      }.contains(icon))
        'allowedTools': ['read', 'grep', 'find', 'ls'],
    });
  }
  fake.workspaces.add({
    'id': 'ws-2',
    'name': 'docs-site',
    'path': '/tmp/docs-site',
    'exists': true,
  });
  const titles = [
    '汇总桌面端兼容性测试结果',
    '构建检查：定位依赖解析失败的原因',
    '收集运行日志',
    '排查 WebSocket 重连超时',
    '评审待合并的变更',
    '更新首页使用示例',
    '检查文档链接',
    '整理安装指南',
    '梳理快速入门章节',
    '校对常见问题',
  ];
  for (final (index, title) in titles.indexed) {
    fake.sessions.add({
      'id': 'session-$index',
      'title': title,
      'workspaceId': index < 5 ? 'ws-1' : 'ws-2',
      'assistantId': fake.assistants[index % fake.assistants.length]['id'],
      'status': switch (index) {
        1 => 'failed',
        2 => 'running',
        _ => 'idle',
      },
    });
  }
  fake.sessions.add({'id': 'notes', 'title': '整理会议纪要', 'status': 'idle'});
  fake.messagesBySession['session-0'] = [
    _message('user', titles.first),
    _message('assistant', '''
### 本轮验证范围

窗口缩至 **900 × 600** 后，优先检查输入、检视器和长标题。保留同一份草稿，依次切换以下布局，观察文本换行和按钮位置。

| 窗口 | 检视器 | 重点 |
| --- | --- | --- |
| 900 × 600 | 浮窗 | 输入区与附件 |
| 1280 × 800 | 停靠 | 导航与阅读列 |

> 切换窗口后，检查当前阅读位置是否保留。

下一步：对照 `README.md` 的快捷键说明，逐项核对键盘操作。'''),
  ];
  fake.messagesBySession['session-1'] = [
    _message('user', titles[1]),
    {
      ..._message('assistant', ''),
      'stopReason': 'error',
      'errorMessage': '网络超时',
    },
  ];
  fake.messagesBySession['notes'] = [
    _message('user', '明早十点开会，议题是确认新版首页。帮我写一条简短的提醒。'),
    _message('assistant', '明早 10 点一起确认新版首页。请提前看一下两版设计，带上你最想讨论的问题。'),
  ];
  return fake;
}

Map<String, dynamic> _message(String role, String text) => {
  'id': role,
  'role': role,
  'text': text,
  if (role == 'assistant') ...{
    'assistantName': '默认助手',
    'modelId': 'gpt-4o-mini',
    'stopReason': 'stop',
  },
  'timestamp': '2026-12-09T01:40:00Z',
};

void main() {
  QaScreenshotBinding();
  setUpAll(loadQaFonts);
  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('capture ${theme.name} workbench density', (tester) async {
      final container = await pumpWorkbench(
        tester,
        _fixture(),
        captureBoundaryKey: _frame,
      );
      await container
          .read(appearanceProvider.notifier)
          .update(AppearanceSettings(themeMode: theme));
      final sessions = container.read(sessionsProvider.notifier);
      final output = Directory(
        Platform.environment['QINGLUAN_QA_OUTPUT_DIR'] ?? 'build/visual-qa',
      );
      Future<void> capture(String scene, Size size) async {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        final viewport = '${size.width.toInt()}x${size.height.toInt()}';
        await saveQaFrame(
          tester,
          find.byKey(_frame),
          output,
          'density-$scene-$viewport-${theme.name}',
        );
      }

      final logo = theme == ThemeMode.dark ? 'logo-white' : 'logo';
      await tester.runAsync(
        () => precacheImage(
          AssetImage('assets/brand/$logo.png'),
          tester.element(find.byType(ChatComposer)),
        ),
      );
      for (final size in [_desktop, _small]) {
        await capture('launch', size);
        debugPrint(
          '${theme.name} $size composer: ${tester.getRect(find.byType(ChatComposer))}',
        );
      }
      final workspace = find.widgetWithText(SidebarWorkspaceGroup, 'demo-repo');
      await tester.tap(
        find.descendant(of: workspace, matching: find.byTooltip('新建对话')),
      );
      await tester.pumpAndSettle();
      expect(container.read(sessionsProvider).draft.workspaceId, 'ws-1');
      await capture('workspace', _desktop);
      sessions.addDraftAttachment(
        ComposerAttachment.fromBytes(
          id: 'note',
          name: '构建日志.txt',
          bytes: utf8.encode('构建中断'),
        ),
      );
      await tester.enterText(
        find.byType(TextField).last,
        '请检查构建日志。\n先定位出错的步骤。\n再给出复现方法。',
      );
      await capture('draft', _small);
      sessions.setInspectorOpen(true);
      await capture('overlay', _small);
      sessions.setInspectorOpen(false);
      await tester.pumpAndSettle();
      await tester.tap(find.text('分析这段报错日志，定位可能原因'));
      await capture('prompt', _small);
      expect(container.read(sessionsProvider).draft.attachments, hasLength(1));
      for (final (id, scene) in [
        ('notes', 'chat'),
        ('session-0', 'article'),
        ('session-1', 'failure'),
      ]) {
        sessions.selectSession(id);
        await container.read(chatProvider.notifier).loadSession(id);
        await capture(scene, _desktop);
        await capture(scene, _small);
      }
    });
  }
}
