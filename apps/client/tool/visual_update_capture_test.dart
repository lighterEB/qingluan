import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/settings/update_provider.dart';

import '../test/update/update_ui_fixture.dart';
import '../test/workbench/workbench_test_support.dart';
import 'qa_frames.dart';

const _boundary = Key('updates-qa');

Future<void> _capture(WidgetTester tester, String name) => saveQaFrame(
  tester,
  find.byKey(_boundary),
  Directory(
    Platform.environment['QINGLUAN_QA_OUTPUT_DIR'] ?? 'build/visual-qa/updates',
  ),
  name,
);

void main() {
  QaScreenshotBinding();
  setUpAll(loadQaFonts);
  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('更新页面及提示：${theme.name}', (tester) async {
      final service = UiUpdateService();
      addTearDown(service.close);
      final container = await pumpWorkbench(
        tester,
        FakeRuntimeState(),
        overrides: [updateServiceProvider.overrideWithValue(service)],
        captureBoundaryKey: _boundary,
      );
      await container
          .read(appearanceProvider.notifier)
          .update(AppearanceSettings(themeMode: theme));
      final check = container
          .read(updateControllerProvider.notifier)
          .checkForUpdates(notifyOnAvailable: true);
      await tester.pumpAndSettle();
      expect(find.text('查看更新'), findsOneWidget);
      await _capture(tester, 'notice-1280x800-${theme.name}');
      await tester.tap(find.text('查看更新'));
      await tester.pumpAndSettle();
      expect(find.text('正在下载更新… 50%'), findsOneWidget);
      await _capture(tester, 'downloading-1280x800-${theme.name}');
      service.completeDownload();
      await check;
      await tester.pumpAndSettle();
      expect(find.text('下载完成，SHA-256 校验通过'), findsWidgets);
      await _capture(tester, 'verified-1280x800-${theme.name}');
      tester.view.physicalSize = const Size(900, 600);
      await tester.pumpAndSettle();
      await _capture(tester, 'verified-900x600-${theme.name}');
      await tester.ensureVisible(find.text('打开下载目录'));
      await tester.pumpAndSettle();
      expect(find.text('打开下载目录').hitTestable(), findsOneWidget);
    });
  }
}
