import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/inspector/inspector_panel.dart';
import 'package:qingluan/features/inspector/inspector_provider.dart';
import 'package:qingluan/features/session/session_provider.dart';
import 'package:qingluan/features/session/sidebar_session_tile.dart';

import 'workbench/workbench_test_support.dart';

void main() {
  testWidgets('1280x800 / 1024x768 / 900x600 浅色与深色主题渲染无溢出异常', (tester) async {
    final container = await pumpWorkbench(
      tester,
      FakeRuntimeState(),
      size: const Size(1440, 900),
    );
    expect(find.text('选择工作区或直接开始自由对话'), findsOneWidget);
    // 侧栏入口和发射台标题各有一次；顶栏不再重复。
    expect(find.text('新建对话'), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    await container
        .read(appearanceProvider.notifier)
        .update(const AppearanceSettings(themeMode: ThemeMode.dark));
    for (final size in const [
      Size(1280, 800),
      Size(1024, 768),
      Size(900, 600),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('侧栏在未选中会话时区分执行中与已完成，并随事件更新', (tester) async {
    final fake = FakeRuntimeState();
    final active = {
      'id': 'work-session',
      'title': '项目任务',
      'workspaceId': 'ws-1',
      'status': 'running',
    };
    fake.sessions.addAll([
      active,
      {'id': 'free-session', 'title': '你好', 'status': 'completed'},
    ]);
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(900, 600),
    );
    final sidebar = find.byType(SidebarSessionTile);
    Finder indicator(String text, IconData icon) => find.descendant(
      of: find.descendant(of: sidebar, matching: find.byTooltip(text)),
      matching: find.byIcon(icon),
    );
    expect(indicator('执行中', LucideIcons.play), findsOneWidget);
    expect(indicator('已完成', LucideIcons.circleCheck), findsOneWidget);

    active['status'] = 'completed';
    container.read(runtimeControllerProvider.notifier).emitEventForTest({
      'type': 'session.status',
      'sessionId': 'work-session',
      'status': 'completed',
    });
    await tester.pumpAndSettle();
    expect(indicator('执行中', LucideIcons.play), findsNothing);
    expect(indicator('已完成', LucideIcons.circleCheck), findsNWidgets(2));
  });

  testWidgets('窄窗浮窗不遮挡停止按钮，Esc 关闭并把焦点还给打开按钮', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({'id': 'running', 'title': '进行中的任务', 'status': 'running'});
    await pumpWorkbench(tester, fake, size: const Size(900, 600));
    await tester.tap(find.text('进行中的任务'));
    await tester.pumpAndSettle();

    final toggle = find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == '切换检视器',
    );
    final toggleFocus = tester.widget<IconButton>(toggle).focusNode!;
    toggleFocus.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    final action = find.byKey(const Key('composer_primary_action'));
    expect(tester.widget<IconButton>(action).onPressed, isNotNull);
    expect(action.hitTestable(), findsOneWidget);
    expect(find.byKey(const Key('inspector_overlay')), findsOneWidget);
    expect(
      tester.getRect(find.byKey(const Key('inspector_overlay'))).bottom,
      lessThanOrEqualTo(
        tester.getRect(find.byKey(const Key('conversation_composer_dock'))).top,
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspector_overlay')), findsNothing);
    expect(toggleFocus.hasPrimaryFocus, isTrue);
  });

  testWidgets('折叠侧栏和设置往返保留可见搜索条件，并可清空无结果筛选', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.addAll([
        {'id': 'keep', 'title': '保留对话'},
        {'id': 'hide', 'title': '被隐藏对话'},
      ]);
    await pumpWorkbench(tester, fake, size: const Size(900, 600));
    final search = find.widgetWithText(TextField, '搜索对话');
    await tester.enterText(search, '保留');
    await tester.pumpAndSettle();
    expect(find.text('被隐藏对话'), findsNothing);

    await tester.tap(find.byTooltip('收起侧栏'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('展开侧栏'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(search).controller!.text, '保留');

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('返回对话'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(search).controller!.text, '保留');
    expect(find.text('被隐藏对话'), findsNothing);

    await tester.enterText(search, '不存在的对话');
    await tester.pumpAndSettle();
    expect(find.text('没有匹配的会话'), findsOneWidget);
    await tester.tap(find.byTooltip('清除对话搜索'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(search).controller!.text, isEmpty);
    expect(find.text('被隐藏对话'), findsOneWidget);
  });

  testWidgets('检视器窄窗以浮窗保留，宽窗恢复停靠并保留宽度', (tester) async {
    final container = await pumpWorkbench(
      tester,
      FakeRuntimeState(),
      size: const Size(1440, 900),
    );
    final sessions = container.read(sessionsProvider.notifier);
    final inspector = container.read(inspectorProvider.notifier);
    sessions.setInspectorOpen(true);
    inspector.setWidth(620);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('inspector_docked')), findsOneWidget);
    expect(find.byKey(const Key('inspector_overlay')), findsNothing);
    expect(tester.getSize(find.byType(InspectorPanel)).width, 620);

    tester.view.physicalSize = const Size(1024, 768);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspector_overlay')), findsOneWidget);
    expect(find.byKey(const Key('inspector_docked')), findsNothing);
    expect(container.read(sessionsProvider).inspectorOpen, isTrue);
    expect(container.read(sessionsProvider).sidebarCollapsed, isFalse);
    expect(container.read(inspectorProvider).width, 620);
    expect(tester.getSize(find.byType(InspectorPanel)).width, 420);
    expect(find.byTooltip('选择工具权限'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('关闭'));
    await tester.pumpAndSettle();
    expect(container.read(sessionsProvider).inspectorOpen, isFalse);
    expect(find.byType(InspectorPanel), findsNothing);

    final toggle = find.byTooltip('切换检视器');
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspector_overlay')), findsOneWidget);

    await tester.tap(find.byTooltip('收起侧栏'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspector_docked')), findsOneWidget);
    expect(find.byKey(const Key('inspector_overlay')), findsNothing);
    expect(tester.getSize(find.byType(InspectorPanel)).width, 520);
    expect(container.read(inspectorProvider).width, 620);

    await tester.tap(find.byTooltip('展开侧栏'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspector_overlay')), findsOneWidget);

    tester.view.physicalSize = const Size(900, 600);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspector_overlay')), findsOneWidget);
    expect(tester.getSize(find.byType(InspectorPanel)).width, 420);
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(1440, 900);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspector_docked')), findsOneWidget);
    expect(tester.getSize(find.byType(InspectorPanel)).width, 620);
    expect(tester.takeException(), isNull);
  });
}
