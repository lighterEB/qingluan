import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/core/runtime/runtime_models.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/inspector/inspector_models.dart';
import 'package:qingluan/features/inspector/inspector_panel.dart';
import 'package:qingluan/features/inspector/inspector_provider.dart';
import 'package:qingluan/features/session/session_models.dart';
import 'package:qingluan/features/session/session_provider.dart';
import 'package:qingluan/features/settings/appearance_pane.dart';
import 'package:qingluan/features/settings/permissions_pane.dart';
import 'package:qingluan/features/settings/providers_pane.dart';
import 'package:qingluan/features/settings/settings_models.dart';
import 'package:qingluan/features/settings/settings_provider.dart';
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

  @override
  Future<void> loadDiff(
    String workspaceId,
    String path, {
    bool staged = false,
  }) async {
    state = state.copyWith(
      selectedDiff: GitDiffData(
        path: path,
        diff:
            '--- a/$path\n+++ b/$path\n@@ -1 +1 @@\n'
            '--- old content\n+++ new content\n',
        additions: 1,
        deletions: 1,
        truncated: false,
        staged: staged,
      ),
    );
  }
}

class _ProviderSettings extends SettingsBundleNotifier {
  @override
  SettingsBundle build() => const SettingsBundle(
    providers: [
      ProviderItem(
        id: 'provider-in-use',
        name: '测试服务商',
        isCustom: true,
        enabled: true,
        configured: true,
        authSource: 'api_key',
        modelCount: 1,
      ),
    ],
  );
}

class _ProviderSessions extends SessionsNotifier {
  @override
  SessionsState build() => SessionsState(
    sessions: [
      SessionSummary.fromJson({
        'id': 'session-in-use',
        'modelProvider': 'provider-in-use',
        'status': 'waiting_approval',
      }),
    ],
  );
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
  _registerProviderLockTest();
  _registerSettingsSurfaceTest();
  _registerInspectorTests();
}

void _registerProviderLockTest() {
  testWidgets('服务商使用中锁定配置，任务结束后恢复修改', (tester) async {
    final container = ProviderContainer(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        runtimeApiProvider.overrideWithValue(null),
        settingsBundleProvider.overrideWith(_ProviderSettings.new),
        sessionsProvider.overrideWith(_ProviderSessions.new),
      ],
    );
    addTearDown(container.dispose);
    container
        .read(runtimeControllerProvider.notifier)
        .setExternalEndpointForTest(
          const RuntimeEndpoint(
            host: '127.0.0.1',
            port: 4545,
            token: 'test-token',
            version: '1.0.0',
            piVersion: '1.6.1',
            pid: 100,
          ),
        );

    await tester.pumpWidget(
      _buildDarkTestApp(container, const ProvidersPane()),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
    await tester.tap(find.text('测试服务商'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('连接配置'));
    await tester.pumpAndSettle();
    final keyField = find.widgetWithText(TextField, 'API Key');
    expect(tester.widget<TextField>(keyField).readOnly, isTrue);
    final saveKey = find.widgetWithText(FilledButton, '保存密钥');
    expect(tester.widget<FilledButton>(saveKey).onPressed, isNull);
    expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
    expect(find.text('此服务商有任务正在执行，任务结束后可修改配置。'), findsOneWidget);

    container
        .read(sessionsProvider.notifier)
        .applyStatusEvent(
          sessionId: 'session-in-use',
          status: SessionRunStatus.completed,
        );
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(keyField).readOnly, isFalse);
    expect(tester.widget<FilledButton>(saveKey).onPressed, isNull);
    await tester.enterText(keyField, 'synthetic-key');
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(saveKey).onPressed, isNotNull);
    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await tester.pumpAndSettle();
    final check = find.ancestor(
      of: find.text('检查连接'),
      matching: find.bySubtype<OutlinedButton>(),
    );
    expect(tester.widget<OutlinedButton>(check).onPressed, isNull);
    expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNotNull);
  });
}

void _registerSettingsSurfaceTest() {
  testWidgets('AppearancePane 与 PermissionsPane 在深色主题下渲染并交互不触发 ListTile 表面断言', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 600);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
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

    // v5.9 uses equal 30px side insets below the 860px column cap.
    final content = tester.getRect(find.byType(ListView));
    expect(content.left, 30);
    expect(content.right, 770);
    final compact = find.widgetWithText(SwitchListTile, '紧凑模式');
    final rowInk = find
        .descendant(of: compact, matching: find.byType(InkWell))
        .first;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(compact));
    await tester.pumpAndSettle();
    expect(
      tester.widget<InkWell>(rowInk).customBorder,
      isA<RoundedRectangleBorder>(),
    );
    await tester.tap(compact);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(container.read(appearanceProvider).compactMode, isTrue);

    tester.view.physicalSize = const Size(410, 640);
    await tester.pumpAndSettle();
    expect(find.byType(SegmentedButton<double>), findsOneWidget);
    expect(tester.takeException(), isNull);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();

    await tester.pumpWidget(
      _buildDarkTestApp(container, const PermissionsPane()),
    );
    await tester.pumpAndSettle();
    expect(find.text('每次询问'), findsOneWidget);
    expect(find.text('自动审批'), findsOneWidget);
    expect(find.text('主代理自动审批'), findsOneWidget);
    expect(find.text('完全访问'), findsNothing);
    expect(find.byType(RadioListTile<String>), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}

void _registerInspectorTests() {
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

  testWidgets('Git Diff 按变更区块区分加减行和文件头', (tester) async {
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
    await tester.tap(find.byKey(const ValueKey(('lib/app/app.dart', true))));
    await tester.pumpAndSettle();

    final tile = tester.widget<ListTile>(
      find.byKey(const ValueKey(('lib/app/app.dart', true))),
    );
    expect(tile.selected, isTrue);
    final colors = tester.element(find.byType(InspectorPanel)).surfaces;
    final expected = {
      '--- a/lib/app/app.dart': colors.inkSecondary,
      '+++ b/lib/app/app.dart': colors.inkSecondary,
      '--- old content': colors.diffDelInk,
      '+++ new content': colors.diffAddInk,
    };
    for (final entry in expected.entries) {
      final line = find.byWidgetPredicate(
        (widget) => widget is SelectableText && widget.data == entry.key,
      );
      expect(tester.widget<SelectableText>(line).style!.color, entry.value);
    }
    expect(
      tester
          .widgetList<SelectableText>(find.byType(SelectableText))
          .map((line) => line.data),
      isNot(contains('')),
    );
  });
}
