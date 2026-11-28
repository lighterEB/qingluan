import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/inspector/inspector_models.dart';
import 'package:qingluan/features/inspector/inspector_panel.dart';
import 'package:qingluan/features/inspector/inspector_provider.dart';
import 'package:qingluan/features/session/session_provider.dart';
import 'package:qingluan/features/settings/appearance_pane.dart';
import 'package:qingluan/features/settings/permissions_pane.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

class _FakeInspectorNotifier extends InspectorNotifier {
  @override
  InspectorState build() => const InspectorState(
    gitStatus: GitStatusData(
      isGitRepo: true,
      branch: 'main',
      turnChanges: [
        GitChangedFileItem(
          path: 'lib/app/app.dart',
          indexStatus: 'M',
          workTreeStatus: ' ',
          untracked: false,
          staged: true,
        ),
      ],
      workspaceChanges: [
        GitChangedFileItem(
          path: 'README.md',
          indexStatus: ' ',
          workTreeStatus: 'M',
          untracked: false,
          staged: false,
        ),
      ],
    ),
    files: [
      WorkspaceFileItem(
        path: 'README.md',
        name: 'README.md',
        isDirectory: false,
      ),
    ],
  );

  @override
  Future<void> refreshActiveTab() async {}
}

Widget _buildDarkTestApp(ProviderContainer container, Widget body) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      locale: const Locale('zh', 'CN'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: buildQingluanTheme(Brightness.dark),
      home: Scaffold(body: body),
    ),
  );
}

void main() {
  testWidgets('AppearancePane 与 PermissionsPane 在深色主题下渲染并交互不触发 ListTile 表面断言', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        appearanceStorageProvider.overrideWithValue(MemoryAppearanceStorage()),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      _buildDarkTestApp(container, const AppearancePane()),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.widgetWithText(SwitchListTile, '紧凑模式'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(container.read(appearanceProvider).compactMode, isTrue);

    await tester.pumpWidget(
      _buildDarkTestApp(container, const PermissionsPane()),
    );
    await tester.pumpAndSettle();
    expect(find.byType(RadioListTile<String>), findsNWidgets(5));
    expect(find.widgetWithText(RadioListTile<String>, '禁用工具'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('InspectorPanel 在变更与文件列表非空时渲染 ListTile 不触发表面断言', (tester) async {
    final container = ProviderContainer(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        inspectorProvider.overrideWith(_FakeInspectorNotifier.new),
      ],
    );
    addTearDown(container.dispose);
    container
        .read(sessionsProvider.notifier)
        .startNewDraft(workspaceId: 'ws-1');

    await tester.pumpWidget(
      _buildDarkTestApp(container, const InspectorPanel()),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('文件'));
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
