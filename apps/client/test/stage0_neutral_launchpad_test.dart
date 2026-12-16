import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/assistant_avatar.dart';
import 'package:qingluan/features/chat/launch_pad_assistants.dart';
import 'package:qingluan/features/session/session_provider.dart';

import 'workbench/workbench_test_support.dart';

void main() {
  testWidgets('侧栏顶部仅保留搜索，分组右侧 + 仅对可用工作区显示', (tester) async {
    final fake = FakeRuntimeState()
      ..workspaces.add({
        'id': 'ws-missing',
        'name': '已移除目录',
        'path': '/tmp/missing',
        'exists': false,
      });
    await pumpWorkbench(tester, fake, size: const Size(1280, 800));

    expect(find.widgetWithText(OutlinedButton, '新建对话'), findsNothing);
    expect(find.widgetWithText(TextField, '搜索对话'), findsOneWidget);
    // 自由对话 1 个 + 可用工作区 1 个 = 2 个；目录缺失的工作区不展示 +。
    expect(find.byTooltip('新建对话'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('发射台展示多助手头像快切与卡片网格，点击可切换草稿助手', (tester) async {
    final fake = FakeRuntimeState()
      ..assistants.addAll([
        {
          'id': 'assistant-reviewer',
          'name': '代码审查',
          'description': '检查安全与回归风险',
          'icon': 'reviewer',
          'systemPrompt': '审查代码',
          'isBuiltin': false,
          'createdAt': '2026-12-01T00:00:00Z',
          'updatedAt': '2026-12-01T00:00:00Z',
        },
        {
          'id': 'assistant-architect',
          'name': '架构师',
          'description': '模块设计与边界拆分',
          'icon': 'architect',
          'systemPrompt': '架构设计',
          'isBuiltin': false,
          'createdAt': '2026-12-01T00:00:00Z',
          'updatedAt': '2026-12-01T00:00:00Z',
        },
      ]);
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(1280, 800),
    );

    expect(find.byType(LaunchPadAssistantStrip), findsOneWidget);
    expect(find.byType(LaunchPadAssistantGrid), findsOneWidget);
    expect(find.byType(AssistantAvatarBanner), findsNWidgets(3));

    await tester.tap(find.text('代码审查').last);
    await tester.pumpAndSettle();
    expect(
      container.read(sessionsProvider).draft.assistantId,
      'assistant-reviewer',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('设置导航收敛为应用、能力与定制、系统三分组', (tester) async {
    final fake = FakeRuntimeState();
    await pumpWorkbench(tester, fake, size: const Size(1280, 800));
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    expect(find.text('应用'), findsOneWidget);
    expect(find.text('能力与定制'), findsOneWidget);
    expect(find.text('系统'), findsOneWidget);
    expect(find.text('自定义'), findsNothing);
    expect(find.text('Agent'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
