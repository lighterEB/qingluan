import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/session/session_provider.dart';

import 'workbench_test_support.dart';

void main() {
  testWidgets('默认工作区和助手作用于空对话，修改默认值不改变已有草稿归属', (tester) async {
    final fake = FakeRuntimeState()
      ..assistants.add({
        'id': 'role-review',
        'name': '代码评审',
        'canBePrimary': true,
      });
    final container = await pumpWorkbench(tester, fake);
    final sessions = container.read(sessionsProvider.notifier);
    Future<void> tap(Finder target) async {
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap(find.text('设置'));
    await tap(find.byKey(const Key('default_workspace')));
    await tap(find.widgetWithText(MenuItemButton, 'demo-repo'));
    await tap(find.byKey(const Key('default_assistant')));
    await tap(find.widgetWithText(MenuItemButton, '代码评审'));
    expect(container.read(sessionsProvider).draft.workspaceId, 'ws-1');
    expect(container.read(sessionsProvider).draft.assistantId, 'role-review');
    await tap(find.text('返回应用'));
    await tester.enterText(find.byType(TextField).last, '正在编辑的需求');
    await tap(find.text('设置'));
    await tap(find.byKey(const Key('default_workspace')));
    await tap(find.widgetWithText(MenuItemButton, '自由对话'));
    await tap(find.text('默认折叠工具调用'));
    await tap(find.text('自动跟随最新消息'));
    final saved = await container.read(appearanceStorageProvider).load();
    expect(saved.defaultWorkspaceId, isEmpty);
    expect(saved.defaultAssistantId, 'role-review');
    expect(saved.foldTools, isFalse);
    expect(saved.followLatest, isFalse);
    expect(container.read(sessionsProvider).draft.workspaceId, 'ws-1');
    expect(container.read(sessionsProvider).draft.text, '正在编辑的需求');
    sessions.setEmptyDraftDefaults(assistantId: '');
    expect(container.read(sessionsProvider).draft.assistantId, 'role-review');
  });
  test('外观偏好兼容旧数据并保留显示选项', () {
    final original = AppearanceSettings.fromJson({'showThinking': false});
    expect(original.showRuler, isTrue);
    expect(original.wrapCode, isFalse);
    final saved = AppearanceSettings.fromJson(
      original
          .copyWith(
            showRuler: false,
            wrapCode: true,
            showTime: false,
            codeFontSize: 14,
            showUsage: false,
          )
          .toJson(),
    );
    expect(saved.showRuler, isFalse);
    expect(saved.showTime, isFalse);
    expect(saved.showUsage, isFalse);
    expect(saved.wrapCode, isTrue);
    expect(saved.codeFontSize, 14);
    expect(saved.showThinking, isFalse);
  });
}
