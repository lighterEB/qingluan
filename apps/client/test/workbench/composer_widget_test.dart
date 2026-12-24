import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:qingluan/features/chat/composer_triggers.dart';
import 'package:qingluan/features/session/session_models.dart';
import 'package:qingluan/features/session/session_provider.dart';

import 'workbench_test_support.dart';

class _WorkspaceDirectorySelector extends FileSelectorPlatform {
  String? path;
  bool fail = false;
  int calls = 0;

  @override
  Future<String?> getDirectoryPath({
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    calls++;
    if (fail) throw PlatformException(code: 'picker_failed');
    return path;
  }
}

void main() {
  _registerLaunchControlTests();
  _registerDraftInputTests();
  _registerPermissionPolicyTest();
  _registerPromptSuggestionTest();
}

void _registerLaunchControlTests() {
  testWidgets('900×600 发射台的模型在输入框内，权限在下方并可打开模型菜单', (tester) async {
    await pumpWorkbench(tester, FakeRuntimeState(), size: const Size(900, 600));
    final permission = find.byTooltip('选择工具权限');
    final thinking = find.byType(ComposerThinkingTrigger);
    final model = find.byType(ComposerModelTrigger);
    for (final control in [model, thinking]) {
      expect(
        tester.getCenter(control).dy,
        lessThan(tester.getCenter(permission).dy),
      );
    }
    await tester.tap(model);
    await tester.pumpAndSettle();
    expect(find.text('GPT-4o mini (openai)').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('滑块只选择当前模型的档位，管理模型往返不清空草稿', (tester) async {
    final container = await pumpWorkbench(
      tester,
      FakeRuntimeState(),
      size: const Size(900, 600),
    );
    await tester.enterText(find.byType(TextField).last, '草稿');
    await tester.tap(find.byType(ComposerThinkingTrigger));
    await tester.pumpAndSettle();
    final slider = find.byType(Slider);
    expect(tester.widget<Slider>(slider).divisions, 3);
    await tester.tapAt(
      tester.getCenter(slider) +
          Offset(tester.getSize(slider).width / 2 - 10, 0),
    );
    await tester.pumpAndSettle();
    expect(container.read(sessionsProvider).draft.thinkingLevel, 'high');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ComposerModelTrigger));
    await tester.pumpAndSettle();
    await tester.tap(find.text('管理模型'));
    await tester.pumpAndSettle();
    expect(find.text('模型规格'), findsOneWidget);
    await tester.tap(find.text('返回应用'));
    await tester.pumpAndSettle();
    expect(find.text('草稿'), findsOneWidget);
  });

  testWidgets('可从新建对话添加首个工作区并选中它，保留输入草稿', (tester) async {
    final fake = FakeRuntimeState()..workspaces.clear();
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(900, 600),
    );
    await tester.enterText(find.byType(TextField).last, '检查项目结构');
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ComposerWorkspaceTrigger));
    await tester.pumpAndSettle();
    final addWorkspace = find.widgetWithText(MenuItemButton, '添加工作区');
    expect(addWorkspace.hitTestable(), findsOneWidget);
    await tester.tap(addWorkspace);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('add_workspace_path')),
      '/tmp/qa-project',
    );
    await tester.enterText(
      find.byKey(const Key('add_workspace_name')),
      'QA 工程',
    );
    await tester.tap(find.widgetWithText(FilledButton, '添加'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    final selected = find.descendant(
      of: find.byType(ComposerWorkspaceTrigger),
      matching: find.text('QA 工程'),
    );
    expect(selected.hitTestable(), findsOneWidget);
    expect(
      container.read(sessionsProvider).draft.workspaceId,
      fake.workspaces.single['id'],
    );
    expect(container.read(sessionsProvider).draft.text, '检查项目结构');
    expect(fake.workspaces.single['path'], '/tmp/qa-project');
    expect(fake.submitCount, 0);
  });

  testWidgets('目录选择取消与失败保留输入，选中目录后添加并保留草稿', (tester) async {
    final originalSelector = FileSelectorPlatform.instance;
    final selector = _WorkspaceDirectorySelector();
    FileSelectorPlatform.instance = selector;
    addTearDown(() => FileSelectorPlatform.instance = originalSelector);
    final fake = FakeRuntimeState()..workspaces.clear();
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(900, 600),
    );
    await tester.enterText(find.byType(TextField).last, '保留草稿');
    await tester.tap(find.byType(ComposerWorkspaceTrigger));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, '添加工作区'));
    await tester.pumpAndSettle();

    final pathField = find.byKey(const Key('add_workspace_path'));
    final nameField = find.byKey(const Key('add_workspace_name'));
    final choose = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('选择目录'),
    );
    await tester.enterText(nameField, '测试工程');
    await tester.enterText(pathField, '/tmp/manual');
    await tester.tap(choose);
    await tester.pumpAndSettle();
    expect(selector.calls, 1);
    expect(tester.widget<TextField>(pathField).controller!.text, '/tmp/manual');
    expect(fake.workspaces, isEmpty);

    selector.fail = true;
    await tester.tap(choose);
    await tester.pumpAndSettle();
    expect(find.text('无法打开目录选择器，请手动输入目录路径。'), findsOneWidget);
    expect(tester.widget<TextField>(pathField).controller!.text, '/tmp/manual');
    expect(tester.widget<TextField>(nameField).controller!.text, '测试工程');

    selector.fail = false;
    selector.path = r'C:\Projects\QA Workspace';
    await tester.tap(choose);
    await tester.pumpAndSettle();
    expect(selector.calls, 3);
    expect(tester.widget<TextField>(pathField).controller!.text, selector.path);
    expect(tester.widget<TextField>(nameField).controller!.text, '测试工程');
    expect(find.text('无法打开目录选择器，请手动输入目录路径。'), findsNothing);
    expect(fake.workspaces, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, '添加'));
    await tester.pumpAndSettle();
    expect(fake.workspaces.single['path'], selector.path);
    expect(fake.workspaces.single['name'], '测试工程');
    expect(
      container.read(sessionsProvider).draft.workspaceId,
      fake.workspaces.single['id'],
    );
    expect(container.read(sessionsProvider).draft.text, '保留草稿');
    expect(fake.submitCount, 0);
    expect(tester.takeException(), isNull);
  });
}

void _registerDraftInputTests() {
  testWidgets('单一未发送草稿跨自由对话与工作区保留，无模型提示并支持设置往返保留状态', (tester) async {
    final fake = FakeRuntimeState()..hasModels = false;
    final container = await pumpWorkbench(tester, fake);

    final field = find.byType(TextField).last;
    await tester.enterText(field, '保留中的草稿任务');
    await tester.pump();

    await tester.tap(find.byTooltip('新建对话').first);
    await tester.pump();
    expect(container.read(sessionsProvider).draft.text, '保留中的草稿任务');
    expect(find.text('暂无可用模型，草稿已保留，配置模型服务商后可发送。'), findsOneWidget);

    await tester.tap(find.byTooltip('收起侧栏'));
    await tester.pumpAndSettle();
    expect(container.read(sessionsProvider).sidebarCollapsed, isTrue);

    await tester.tap(find.text('配置模型服务商'));
    await tester.pumpAndSettle();
    expect(find.text('返回应用'), findsOneWidget);
    expect(find.text('外观'), findsOneWidget);
    expect(find.text('模型服务商'), findsAtLeastNWidgets(1));
    expect(find.text('连接配置'), findsOneWidget);
    expect(find.text('权限与安全'), findsOneWidget);
    expect(find.text('关于青鸾'), findsOneWidget);

    await tester.tap(find.text('返回应用'));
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
}

void _registerPermissionPolicyTest() {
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
    expect(
      button.style?.foregroundColor?.resolve({}),
      scheme.onTertiaryContainer,
    );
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
}

void _registerPromptSuggestionTest() {
  testWidgets('发射台快捷提示点击后填入草稿并同步输入框', (tester) async {
    final container = await pumpWorkbench(tester, FakeRuntimeState());

    expect(find.text('今天想做什么？'), findsOneWidget);
    expect(find.text('审查变更'), findsOneWidget);
    expect(find.text('整理文档'), findsOneWidget);
    expect(find.text('梳理项目'), findsOneWidget);

    await tester.tap(find.text('梳理项目'));
    await tester.pumpAndSettle();
    expect(container.read(sessionsProvider).draft.text, '梳理当前工作区的项目结构与改动');
    await tester.enterText(find.byType(TextField).last, '原有草稿');
    await tester.pump();
    await tester.tap(find.text('梳理项目'));
    await tester.pump();
    expect(
      container.read(sessionsProvider).draft.text,
      '原有草稿\n\n梳理当前工作区的项目结构与改动',
    );
  });
}
