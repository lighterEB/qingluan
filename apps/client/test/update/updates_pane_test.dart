import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/app.dart';
import 'package:qingluan/app/startup_screen.dart';
import 'package:qingluan/core/runtime/runtime_api_client.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/chat/composer.dart';
import 'package:qingluan/features/chat/workbench_screen.dart';
import 'package:qingluan/features/settings/update_provider.dart';
import 'package:qingluan/features/settings/updates_pane.dart';

import '../workbench/workbench_test_support.dart';
import 'update_ui_fixture.dart';

void main() {
  testWidgets('启动更新提示不越过就绪流程，工作台内可查看更新并保留草稿', (tester) async {
    tester.view.physicalSize = const Size(900, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = UiUpdateService();
    addTearDown(service.close);
    final fake = FakeRuntimeState();
    final container = ProviderContainer(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        appearanceStorageProvider.overrideWithValue(MemoryAppearanceStorage()),
        runtimeApiProvider.overrideWith((ref) {
          final state = ref.watch(runtimeControllerProvider);
          return state.isConnected
              ? RuntimeApiClient(testEndpoint, client: fake.buildClient())
              : null;
        }),
        updateServiceProvider.overrideWithValue(service),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const QingluanApp(),
      ),
    );

    final controller = container.read(updateControllerProvider.notifier);
    final update = controller.checkForUpdates(notifyOnAvailable: true);
    await tester.pump();
    expect(
      container.read(updateControllerProvider).phase,
      UpdatePhase.downloading,
    );
    expect(find.byType(StartupScreen), findsOneWidget);
    expect(find.text('查看更新'), findsNothing);
    expect(find.byType(WorkbenchScreen), findsNothing);

    container
        .read(runtimeControllerProvider.notifier)
        .setExternalEndpointForTest(testEndpoint);
    await tester.pumpAndSettle();
    expect(find.byType(WorkbenchScreen), findsOneWidget);
    expect(find.text('查看更新'), findsOneWidget);
    final composer = find.byType(ChatComposer);
    final before = tester.element(composer);
    await tester.enterText(find.byType(TextField).last, '保留中的更新测试草稿');
    await tester.pumpAndSettle();

    service.completeDownload();
    await update;
    await tester.pumpAndSettle();
    expect(tester.element(composer), same(before));
    expect(find.text('保留中的更新测试草稿'), findsOneWidget);
    expect(find.text('发现青鸾新版本 0.2.0-alpha.2。'), findsOneWidget);

    await tester.tap(find.text('查看更新'));
    await tester.pumpAndSettle();
    expect(find.byType(UpdatesPane), findsOneWidget);
    expect(find.text('设置 / 版本与更新'), findsOneWidget);
    expect(find.text('下载完成，SHA-256 校验通过'), findsWidgets);
    expect(container.read(updateControllerProvider).noticeVisible, isFalse);
    expect(service.checks, 1);
    expect(service.downloads, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('手动检查在设置页显示下载进度和校验结果，不重复显示提示', (tester) async {
    final service = UiUpdateService();
    addTearDown(service.close);
    final container = await pumpWorkbench(
      tester,
      FakeRuntimeState(),
      overrides: [updateServiceProvider.overrideWithValue(service)],
    );
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    final entry = find.widgetWithText(ListTile, '版本与更新');
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.text('当前版本'), findsOneWidget);
    expect(find.text('检查更新'), findsOneWidget);

    await tester.tap(find.text('检查更新'));
    await tester.pumpAndSettle();
    expect(find.text('正在下载更新… 50%'), findsOneWidget);
    expect(container.read(updateControllerProvider).noticeVisible, isFalse);
    service.completeDownload();
    await tester.pumpAndSettle();
    expect(find.text('下载完成，SHA-256 校验通过'), findsWidgets);
    expect(find.text(UiUpdateService.release.notes), findsOneWidget);
    expect(find.text('查看更新'), findsNothing);
    expect(service.checks, 1);
    expect(service.downloads, 1);
    expect(tester.takeException(), isNull);
  });
}
