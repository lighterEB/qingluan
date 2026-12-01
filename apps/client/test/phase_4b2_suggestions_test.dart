import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/features/session/session_provider.dart';

import 'phase_4b2_test_support.dart';

void main() {
  _registerReferenceTests();
  _registerCommandTests();
}

void _registerReferenceTests() {
  testWidgets('自由草稿可从 @ 选择工作区并添加文件引用芯片', (tester) async {
    final container = await pumpPhase4b2Workbench(
      tester,
      Phase4b2RuntimeFake(),
    );
    await showPhase4b2Suggestions(tester, '@REA');
    expect(find.text('选择工作区后即可引用文件'), findsOneWidget);
    await tester.tap(find.text('demo-repo').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(container.read(sessionsProvider).draft.workspaceId, 'ws-1');
    expect(find.text('README.md'), findsOneWidget);

    await tester.tap(find.text('README.md'));
    await tester.pumpAndSettle();
    expect(container.read(sessionsProvider).draft.fileRefs, ['README.md']);
    expect(find.text('@README.md'), findsOneWidget);
  });

  testWidgets('自由对话的 @ 引导提供在工作区中继续入口', (tester) async {
    final fake = Phase4b2RuntimeFake(sessions: [phase4b2SessionJson('free-1')]);
    final container = await pumpPhase4b2Workbench(tester, fake);
    await selectPhase4b2Session(tester, container, 'free-1');
    await showPhase4b2Suggestions(tester, '@');
    expect(find.text('自由对话未绑定工作区，无法引用文件'), findsOneWidget);
    await tester.tap(find.text('在工作区中继续'));
    await tester.pumpAndSettle();
    expect(find.text('同时归档原自由对话'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '确定'));
    await tester.pumpAndSettle();
    expect(fake.lastContinueBody, {
      'workspaceId': 'ws-1',
      'archiveSource': true,
    });
  });
}

void _registerCommandTests() {
  testWidgets('动态命令包含内置与技能，键盘可选择并执行命令', (tester) async {
    final fake = Phase4b2RuntimeFake(
      sessions: [phase4b2SessionJson('sess-1', 'ws-1')],
    );
    final container = await pumpPhase4b2Workbench(tester, fake);
    await selectPhase4b2Session(tester, container, 'sess-1');
    await showPhase4b2Suggestions(tester, '/');
    expect(find.text('内置'), findsWidgets);
    expect(find.text('技能'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('重命名'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, '新名称');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();
    expect(fake.lastRenameBody?['title'], '新名称');

    await showPhase4b2Suggestions(tester, '/compact');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(fake.compactCount, 1);

    await showPhase4b2Suggestions(tester, '/skill:');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(phase4b2ComposerField(tester).controller!.text, '/skill:review ');

    await showPhase4b2Suggestions(tester, '/new');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(container.read(sessionsProvider).selectedSession, isNull);
    expect(container.read(sessionsProvider).draft.workspaceId, 'ws-1');
    expect(phase4b2ComposerField(tester).controller!.text, isEmpty);
  });
}
