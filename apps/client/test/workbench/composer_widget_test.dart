import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/features/session/session_models.dart';
import 'package:qingluan/features/session/session_provider.dart';

import 'workbench_test_support.dart';

void main() {
  testWidgets('单一未发送草稿跨自由对话与工作区保留，无模型提示并支持设置往返保留状态', (tester) async {
    final fake = FakeRuntimeState()..hasModels = false;
    final container = await pumpWorkbench(tester, fake);

    final field = find.byType(TextField).last;
    await tester.enterText(field, '保留中的草稿任务');
    await tester.pump();

    await tester.tap(find.widgetWithText(OutlinedButton, '新建对话'));
    await tester.pump();
    expect(container.read(sessionsProvider).draft.text, '保留中的草稿任务');
    expect(find.text('暂无可用模型，草稿已保留，配置模型服务商后可发送。'), findsOneWidget);

    await tester.tap(find.byTooltip('收起侧栏'));
    await tester.pumpAndSettle();
    expect(container.read(sessionsProvider).sidebarCollapsed, isTrue);

    await tester.tap(find.text('配置模型服务商'));
    await tester.pumpAndSettle();
    expect(find.text('返回对话'), findsOneWidget);
    expect(find.text('外观'), findsOneWidget);
    expect(find.text('模型服务商'), findsOneWidget);
    expect(find.text('模型'), findsOneWidget);
    expect(find.text('权限与安全'), findsOneWidget);
    expect(find.text('状态与诊断'), findsOneWidget);

    await tester.tap(find.text('返回对话'));
    await tester.pumpAndSettle();
    expect(container.read(sessionsProvider).sidebarCollapsed, isTrue);
    expect(container.read(sessionsProvider).draft.text, '保留中的草稿任务');
  });

  testWidgets('Enter 发送、Shift+Enter 换行、IME composing 不发送、运行中 Enter 不触发停止', (
    tester,
  ) async {
    final fake = FakeRuntimeState();
    final container = await pumpWorkbench(tester, fake);

    final composerField = find.byType(TextField).last;
    await tester.tap(composerField);
    await tester.enterText(composerField, '第一句草稿');
    await tester.pump();

    final editable = tester.widget<TextField>(composerField).controller!;
    editable.value = editable.value.copyWith(
      composing: const TextRange(start: 0, end: 2),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(fake.submitCount, 0);

    editable.value = editable.value.copyWith(composing: TextRange.empty);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(fake.submitCount, 0);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(fake.submitCount, 1);

    container
        .read(sessionsProvider.notifier)
        .applyStatusEvent(
          sessionId: 'sess-1',
          status: SessionRunStatus.running,
        );
    await tester.pump();
    await tester.tap(find.byType(TextField).last);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(fake.stopCount, 0);
  });

  testWidgets('权限菜单在自由对话与工作区草稿同步策略', (tester) async {
    final fake = FakeRuntimeState();
    final container = await pumpWorkbench(tester, fake);

    expect(find.byTooltip('选择工具权限'), findsOneWidget);
    expect(find.text('每次询问'), findsOneWidget);
    await selectComposerPolicy(tester, '自动审批');
    expect(find.text('自动审批'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, '需要读取文件');
    await tester.pump();
    await tester.tap(find.byTooltip('发送'));
    await tester.pumpAndSettle();
    expect(fake.lastSubmitBody?['approvalPolicy'], 'high_risk');
    expect(fake.sessions.single['approvalPolicy'], 'high_risk');

    await selectComposerPolicy(tester, '完全访问');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(fake.sessionPolicyPatchCount, 0);
    expect(find.text('自动审批'), findsOneWidget);

    await selectComposerPolicy(tester, '完全访问');
    expect(find.text('启用完全访问？'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '启用完全访问'));
    await tester.pumpAndSettle();
    expect(fake.sessionPolicyPatchCount, 1);
    expect(fake.lastSessionPolicy, 'full_access');
    expect(
      container.read(sessionsProvider).selectedSession?.approvalPolicy,
      'full_access',
    );
    final trigger = find.byKey(const Key('composer_permission_menu'));
    final button = tester.widget<TextButton>(trigger);
    final scheme = Theme.of(tester.element(trigger)).colorScheme;
    expect(button.style?.foregroundColor?.resolve({}), scheme.error);
    await selectComposerPolicy(tester, '每次询问');
    expect(fake.sessionPolicyPatchCount, 2);
    expect(fake.lastSessionPolicy, 'always');

    final sessions = container.read(sessionsProvider.notifier);
    sessions.startNewDraft();
    await tester.pumpAndSettle();
    await selectComposerPolicy(tester, '完全访问');
    await tester.tap(find.widgetWithText(FilledButton, '启用完全访问'));
    await tester.pumpAndSettle();
    expect(
      container.read(sessionsProvider).draft.approvalPolicy,
      'full_access',
    );
    sessions.startNewDraft(workspaceId: 'ws-1');
    await tester.pumpAndSettle();
    expect(find.byTooltip('选择工具权限'), findsOneWidget);
    expect(find.text('每次询问'), findsOneWidget);
  });

  testWidgets('发射台快捷提示点击后填入草稿并同步输入框', (tester) async {
    final container = await pumpWorkbench(tester, FakeRuntimeState());

    expect(find.text('选择工作区或直接开始自由对话'), findsOneWidget);
    expect(find.text('分析这段报错日志，定位可能原因'), findsOneWidget);
    expect(find.text('校对一段界面文案，去掉翻译腔'), findsOneWidget);
    expect(find.text('梳理当前工作区的项目结构与改动'), findsOneWidget);

    await tester.tap(find.text('分析这段报错日志，定位可能原因'));
    await tester.pumpAndSettle();
    expect(container.read(sessionsProvider).draft.text, '分析这段报错日志，定位可能原因');
    expect(find.text('分析这段报错日志，定位可能原因'), findsWidgets);
  });
}
