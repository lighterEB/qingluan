import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/inspector/files_tab.dart';
import 'package:qingluan/features/inspector/inspector_models.dart';
import 'package:qingluan/features/inspector/inspector_provider.dart';
import 'package:qingluan/features/session/session_provider.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

class _FilesInspectorNotifier extends InspectorNotifier {
  @override
  InspectorState build() => const InspectorState(
    files: [
      WorkspaceFileItem(
        path: 'lib/deep/nested.dart',
        name: 'nested.dart',
        isDirectory: false,
      ),
    ],
  );

  String? previewPath;

  @override
  Future<void> loadFiles(String? workspaceId) async {}

  @override
  Future<void> loadFilePreview(String workspaceId, String path) async {
    previewPath = path;
    state = state.copyWith(
      selectedPreview: FilePreviewData(
        path: path,
        size: 0,
        isBinary: false,
        truncated: false,
        content: 'preview',
      ),
    );
  }
}

Widget _buildTestApp(ProviderContainer container) {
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
      home: const Scaffold(body: FilesTab()),
    ),
  );
}

void main() {
  testWidgets('筛选后的嵌套路径补出父目录并可折叠、预览和复制相对路径', (tester) async {
    final container = ProviderContainer(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        inspectorProvider.overrideWith(_FilesInspectorNotifier.new),
      ],
    );
    addTearDown(container.dispose);
    container
        .read(sessionsProvider.notifier)
        .startNewDraft(workspaceId: 'ws-1');

    Object? clipboardPayload;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboardPayload = call.arguments;
          }
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await tester.pumpWidget(_buildTestApp(container));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'nested.dart');
    await tester.pumpAndSettle();
    expect(find.text('lib'), findsOneWidget);
    expect(find.text('deep'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'nested.dart'), findsOneWidget);

    await tester.tap(find.widgetWithText(ListTile, 'deep'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'nested.dart'), findsNothing);
    await tester.tap(find.widgetWithText(ListTile, 'deep'));
    await tester.pumpAndSettle();

    final fileTile = find.widgetWithText(ListTile, 'nested.dart');
    await tester.tap(fileTile);
    await tester.pumpAndSettle();
    expect(
      container.read(inspectorProvider).selectedPreview?.path,
      'lib/deep/nested.dart',
    );
    expect(find.text('preview'), findsOneWidget);

    await tester.tap(
      find.descendant(of: fileTile, matching: find.byTooltip('复制相对路径')),
    );
    await tester.pump();
    expect(clipboardPayload, {'text': 'lib/deep/nested.dart'});
    expect(
      find.descendant(of: fileTile, matching: find.byTooltip('已复制')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: fileTile, matching: find.byIcon(LucideIcons.check)),
      findsOneWidget,
    );
    expect(find.byType(SnackBar), findsNothing);
    await tester.pump(const Duration(milliseconds: 1600));
    expect(
      find.descendant(of: fileTile, matching: find.byTooltip('复制相对路径')),
      findsOneWidget,
    );
  });
}
