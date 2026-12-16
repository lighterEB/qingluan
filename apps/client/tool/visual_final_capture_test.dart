import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';

import '../test/workbench/workbench_test_support.dart';
import 'qa_frames.dart';

const _boundary = Key('stage5-qa-boundary');

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  await saveQaFrame(
    tester,
    find.byKey(_boundary),
    Directory(
      Platform.environment['QINGLUAN_QA_OUTPUT_DIR'] ??
          'build/stage0-5-final-qa',
    ),
    name,
  );
}

FakeRuntimeState _finalFakeState() {
  return FakeRuntimeState()
    ..workspaces.single['name'] = 'qingluan'
    ..assistants.clear()
    ..assistants.addAll([
      {
        'id': 'builtin-default',
        'name': '默认助手',
        'description': '通用对话、编码与跨角色任务协调',
        'icon': 'general',
        'isBuiltin': true,
      },
      {
        'id': 'builtin-reviewer',
        'name': '代码评审',
        'description': '审查变更风险、边界条件与工程规范',
        'icon': 'reviewer',
        'isBuiltin': true,
      },
      {
        'id': 'builtin-architect',
        'name': '架构设计',
        'description': '梳理模块边界、数据模型与技术取舍',
        'icon': 'architect',
        'isBuiltin': true,
      },
      {
        'id': 'builtin-debugger',
        'name': '排障调试',
        'description': '定位故障根因、复现问题与验证修复',
        'icon': 'debugger',
        'isBuiltin': true,
      },
      {
        'id': 'builtin-designer',
        'name': '产品设计',
        'description': '打磨界面信息层级、交互流程与文案',
        'icon': 'designer',
        'isBuiltin': true,
      },
      {
        'id': 'builtin-research',
        'name': '深度研究',
        'description': '检索源码文档、对比方案并提炼依据',
        'icon': 'research',
        'isBuiltin': true,
      },
      {
        'id': 'builtin-analyst',
        'name': '数据分析',
        'description': '解析日志指标、统计数据与性能瓶颈',
        'icon': 'analyst',
        'isBuiltin': true,
      },
      {
        'id': 'builtin-devops',
        'name': '构建运维',
        'description': '处理构建脚本、CI 流水线与环境检查',
        'icon': 'devops',
        'isBuiltin': true,
      },
    ])
    ..sessions.add({
      'id': 'sess-ws',
      'title': '工作区协作任务',
      'workspaceId': 'ws-1',
      'status': 'completed',
    });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadQaFonts);

  testWidgets('capture final stage 0-5 visual QA screenshots', (tester) async {
    final container = await pumpWorkbench(
      tester,
      _finalFakeState(),
      size: const Size(1280, 800),
      captureBoundaryKey: _boundary,
    );
    await container
        .read(appearanceProvider.notifier)
        .update(const AppearanceSettings(themeMode: ThemeMode.light));
    await _capture(tester, 'final-launchpad-8roles-light');

    await tester.tap(find.byTooltip('添加工作区'));
    await _capture(tester, 'final-add-workspace-dual-light');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('工作区协作任务'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('切换检视器'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('协作'));
    await _capture(tester, 'final-inspector-subagents-light');

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('MCP 服务'));
    await _capture(tester, 'final-settings-mcp-light');

    await container
        .read(appearanceProvider.notifier)
        .update(const AppearanceSettings(themeMode: ThemeMode.dark));
    await tester.tap(find.text('提示词与规则'));
    await _capture(tester, 'final-settings-prompts-dark');

    expect(tester.takeException(), isNull);
  });
}
