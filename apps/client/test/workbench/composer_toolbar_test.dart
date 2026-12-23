import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/features/chat/composer_actions.dart';
import 'package:qingluan/features/chat/composer_triggers.dart';
import 'package:qingluan/features/session/session_models.dart';
import 'package:qingluan/features/session/session_provider.dart';

import 'workbench_test_support.dart';

void main() {
  _registerFreeChatToolbarTest();
  _registerBusyToolbarTest();
}

void _registerFreeChatToolbarTest() {
  testWidgets('检视器压缩对话区时模型与发送同排，环境选择位于下方', (tester) async {
    final container = await pumpWorkbench(
      tester,
      FakeRuntimeState(),
      size: const Size(1080, 768),
    );
    container.read(sessionsProvider.notifier).setInspectorOpen(true);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('inspector_docked')), findsOneWidget);
    expect(tester.getSize(find.byType(ComposerActions)).height, lessThan(40));
    _expectSingleRow(tester, _configurationControls());
    expect(
      find.descendant(
        of: find.byType(ComposerWorkspaceTrigger),
        matching: find.text('选择工作区'),
      ),
      findsOneWidget,
    );
  });
}

void _registerBusyToolbarTest() {
  testWidgets('停靠检视器时长工作区名称和队列操作不会挤到下一行', (tester) async {
    const workspaceName = 'Quarterly platform migration and integration tests';
    final fake = FakeRuntimeState()..workspaces.single['name'] = workspaceName;
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(1080, 768),
    );
    final sessions = container.read(sessionsProvider.notifier);
    sessions.startNewDraft(workspaceId: 'ws-1');
    sessions.setInspectorOpen(true);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('inspector_docked')), findsOneWidget);
    final workspace = find.byType(ComposerWorkspaceTrigger);
    _expectSingleRow(tester, _configurationControls());
    expect(
      find.descendant(of: workspace, matching: find.text(workspaceName)),
      findsOneWidget,
    );
    await tester.tap(workspace);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(MenuItemButton, workspaceName), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, '核对构建配置');
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer_primary_action')));
    await tester.pumpAndSettle();
    expect(fake.submitCount, 1);
    sessions.applyStatusEvent(
      sessionId: 'sess-1',
      status: SessionRunStatus.running,
    );
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, '也核对锁文件');
    await tester.pump();

    final queue = find.widgetWithText(TextButton, '排队');
    expect(
      find.byKey(const Key('composer_stop_with_draft')).hitTestable(),
      findsOneWidget,
    );
    _expectSingleRow(tester, _configurationControls());
    expect(find.byType(ComposerWorkspaceTrigger), findsNothing);
    expect(queue, findsNothing);
    await tester.tap(find.byKey(const Key('composer_primary_action')));
    await tester.pump();
    expect(find.byTooltip('停止执行').hitTestable(), findsOneWidget);
    expect(find.text('引导').hitTestable(), findsOneWidget);
    expect(fake.queueRequests, isEmpty);
    await tester.tap(queue);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(fake.queueRequests.single['mode'], 'followUp');
    expect(fake.stopCount, 0);
  });
}

List<Finder> _configurationControls() => [
  find.byType(ComposerModelTrigger),
  find.byType(ComposerThinkingTrigger),
];

void _expectSingleRow(WidgetTester tester, List<Finder> controls) {
  final primary = find.byKey(const Key('composer_primary_action'));
  final center = tester.getCenter(primary).dy;
  final scope = find.byType(ComposerAssistantTrigger);
  expect(tester.getCenter(scope).dy, greaterThan(center));
  expect(
    tester.getCenter(find.byTooltip('选择工具权限')).dy,
    closeTo(tester.getCenter(scope).dy, 1),
  );
  for (final control in controls) {
    expect(tester.getCenter(control).dy, closeTo(center, 1));
  }
  expect(tester.takeException(), isNull);
}
