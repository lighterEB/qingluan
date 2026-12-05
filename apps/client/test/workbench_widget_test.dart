import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/inspector/inspector_panel.dart';
import 'package:qingluan/features/inspector/inspector_provider.dart';
import 'package:qingluan/features/session/session_provider.dart';

import 'workbench/workbench_test_support.dart';

void main() {
  testWidgets('1280x800 / 1024x768 / 900x600 浅色与深色主题渲染无溢出异常', (tester) async {
    final container = await pumpWorkbench(
      tester,
      FakeRuntimeState(),
      size: const Size(1440, 900),
    );
    expect(find.text('选择工作区或直接开始自由对话'), findsOneWidget);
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
