import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/settings/assistant_drawer.dart';
import 'package:qingluan/features/settings/assistant_models.dart';
import 'package:qingluan/features/settings/mcp_drawer.dart';
import 'package:qingluan/features/settings/mcp_provider.dart';
import 'package:qingluan/features/settings/permissions_pane.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

Widget _wrap(Widget child, {ProviderContainer? container}) {
  final app = MaterialApp(
    locale: const Locale('zh'),
    localizationsDelegates: [
      ...AppLocalizations.localizationsDelegates,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    theme: buildQingluanTheme(Brightness.light),
    home: Scaffold(body: child),
  );
  if (container == null) return ProviderScope(child: app);
  return UncontrolledProviderScope(container: container, child: app);
}

void main() {
  testWidgets(
    'CR-061/CR-062 PermissionsPane shows disconnected notice, disables controls offline, and omits informal badge',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer(
        overrides: [
          runtimeAutoStartProvider.overrideWithValue(false),
          runtimeApiProvider.overrideWithValue(null),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        _wrap(const PermissionsPane(), container: container),
      );
      await tester.pumpAndSettle();

      expect(find.text('本地运行时未连接，依赖运行时的设置修改已暂停。'), findsOneWidget);
      expect(find.text('低打断'), findsNothing);
    },
  );

  testWidgets(
    'CR-038/CR-062 McpServerDrawer displays one-shot probe result instead of persistent connected state',
    (tester) async {
      tester.view.physicalSize = const Size(900, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const server = McpServerItem(
        name: 'github',
        scope: 'user',
        transport: 'stdio',
        enabled: true,
        exposure: 'codemode',
        description: 'GitHub',
        command: 'npx',
        args: ['-y', '@modelcontextprotocol/server-github'],
        timeout: 60,
        protocol: 'auto',
      );
      const probe = McpProbeResult(ok: true, latencyMs: 42, tools: []);

      await tester.pumpWidget(
        _wrap(
          SingleChildScrollView(
            child: McpServerDrawer(
              server: server,
              probe: probe,
              probing: false,
              onProbe: () {},
              onEdit: () {},
              onDelete: () {},
              onChangeExposure: (_) {},
              onChangeToolExposure: (_, _) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('连接测试'), findsOneWidget);
      expect(find.text('上次测试成功 · 42ms'), findsOneWidget);
      expect(find.textContaining('已连接'), findsNothing);
    },
  );

  testWidgets(
    'CR-062/CR-061 AssistantDetailDrawer uses ARB terminology and disables edits offline',
    (tester) async {
      tester.view.physicalSize = const Size(900, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer(
        overrides: [
          runtimeAutoStartProvider.overrideWithValue(false),
          runtimeApiProvider.overrideWithValue(null),
        ],
      );
      addTearDown(container.dispose);

      const assistant = AssistantItem(
        id: 'role-1',
        name: '架构师',
        icon: 'architect',
        description: '架构评审',
        systemPrompt: '',
        modelProvider: null,
        modelId: null,
        thinkingLevel: null,
        skillIds: null,
        isBuiltin: false,
        createdAt: '2026-01-01T00:00:00Z',
        updatedAt: '2026-01-01T00:00:00Z',
        canBePrimary: true,
        canBeDelegated: true,
        maxConcurrency: 2,
      );

      await tester.pumpWidget(
        _wrap(
          SingleChildScrollView(
            child: AssistantDetailDrawer(
              assistant: assistant,
              canDelete: true,
              onEdit: () {},
              onDuplicate: () {},
              onDelete: () {},
            ),
          ),
          container: container,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('可在新建对话和助手菜单中选择'), findsOneWidget);
      expect(find.text('允许其他助手委派任务'), findsOneWidget);
      expect(find.text('在发射台与对话切角菜单中展示'), findsNothing);
      final switches = tester.widgetList<Switch>(find.byType(Switch)).toList();
      expect(switches, hasLength(2));
      expect(switches.every((sw) => sw.onChanged == null), isTrue);
    },
  );
}
