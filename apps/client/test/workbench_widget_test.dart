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
  _registerWorkbenchLayoutTests();
  _registerSessionStatusTest();
  _registerInspectorFocusTest();
  _registerSessionSearchTest();
  _registerInspectorDockingTest();
}

void _registerWorkbenchLayoutTests() {
  testWidgets('设置外观宽窗居中展开，窄窗可搜索并切换主题', (tester) async {
    await pumpWorkbench(tester, FakeRuntimeState());
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    final title = find.text('外观').last;
    final theme = find.byType(SegmentedButton<ThemeMode>);
    final left = tester.getTopLeft(title).dx;
    final right = tester.getTopRight(theme).dx;
    // The 224px settings rail splits content from navigation. The 860px
    // appearance column is centred in the remaining framed surface.
    expect(right - left, closeTo(860, 1));
    expect((left + right) / 2, closeTo((8 + 224 + 1280 - 8) / 2, 1));

    tester.view.physicalSize = const Size(900, 600);
    await tester.pumpAndSettle();
    final diagnostics = find.widgetWithText(ListTile, '状态与诊断');
    final navigation = find.ancestor(
      of: diagnostics,
      matching: find.byType(ListView),
    );
    expect(
      tester.getRect(diagnostics).bottom,
      lessThanOrEqualTo(tester.getRect(navigation).bottom),
    );
    await tester.tap(diagnostics);
    await tester.pumpAndSettle();
    expect(find.text('设置 / 状态与诊断'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, '外观'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: theme, matching: find.text('深色')));
    await tester.pumpAndSettle();
    expect(tester.widget<SegmentedButton<ThemeMode>>(theme).selected, {
      ThemeMode.dark,
    });
    final search = find.widgetWithText(TextField, '搜索设置');
    await tester.enterText(search, '模型服务商');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, '模型').hitTestable(), findsNothing);
    await tester.tap(find.widgetWithText(ListTile, '模型服务'));
    await tester.pumpAndSettle();
    expect(find.text('设置 / 模型服务'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('四种桌面尺寸下深浅主题均无布局溢出', (tester) async {
    final container = await pumpWorkbench(
      tester,
      FakeRuntimeState(),
      size: const Size(1440, 900),
    );
    expect(find.text('选择工作区或直接开始自由对话'), findsOneWidget);
    // 侧栏顶部不再重复大号“新建对话”按钮，由分组右侧 + 就地新建；发射台标题出现一次。
    expect(find.text('新建对话'), findsOneWidget);
    expect(find.byTooltip('新建对话'), findsAtLeastNWidgets(2));
    expect(tester.takeException(), isNull);

    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      await container
          .read(appearanceProvider.notifier)
          .update(AppearanceSettings(themeMode: theme));
      for (final size in const [
        Size(1440, 900),
        Size(1280, 800),
        Size(1024, 768),
        Size(900, 600),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }
  });
}

void _registerSessionStatusTest() {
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
}

void _registerInspectorFocusTest() {
  testWidgets('窄窗浮窗不遮挡停止按钮，Esc 关闭并把焦点还给打开按钮', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({'id': 'running', 'title': '进行中的任务', 'status': 'running'});
    await pumpWorkbench(tester, fake, size: const Size(900, 600));
    await tester.tap(find.text('进行中的任务'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final toggle = find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == '切换检视器',
    );
    final toggleFocus = tester.widget<IconButton>(toggle).focusNode!;
    toggleFocus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('inspector_overlay')), findsNothing);
    expect(toggleFocus.hasPrimaryFocus, isTrue);
  });
}

void _registerSessionSearchTest() {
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
}

void _registerInspectorDockingTest() {
  testWidgets('检视器窄窗以浮窗保留，宽窗恢复停靠并保留宽度', (tester) async {
    final container = await pumpWorkbench(
      tester,
      FakeRuntimeState(),
      size: const Size(1440, 900),
    );
    final sessions = container.read(sessionsProvider.notifier);
    final inspector = container.read(inspectorProvider.notifier);
    sessions.setInspectorOpen(true);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(InspectorPanel)).width, 400);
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
    // 1024 - 两侧留白 16 - 分隔拖拽区 4 - 主面板最小宽度 500。
    expect(tester.getSize(find.byType(InspectorPanel)).width, 504);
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
