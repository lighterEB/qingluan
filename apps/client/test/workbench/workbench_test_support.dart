import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/app.dart';
import 'package:qingluan/core/runtime/runtime_api_client.dart';
import 'package:qingluan/core/runtime/runtime_models.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';

import 'fake_runtime_state.dart';

export 'fake_runtime_state.dart';

const testEndpoint = RuntimeEndpoint(
  host: '127.0.0.1',
  port: 4545,
  token: 'test-token',
  version: '1.0.0-dev',
  piVersion: '1.6.1',
  pid: 999,
);

Future<ProviderContainer> pumpWorkbench(
  WidgetTester tester,
  FakeRuntimeState fake, {
  Size size = const Size(1280, 800),
  List<Override> overrides = const [],
  Key? captureBoundaryKey,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final container = ProviderContainer(
    overrides: [
      runtimeAutoStartProvider.overrideWithValue(false),
      appearanceStorageProvider.overrideWithValue(MemoryAppearanceStorage()),
      runtimeApiProvider.overrideWith((ref) {
        final state = ref.watch(runtimeControllerProvider);
        if (!state.isConnected) return null;
        return RuntimeApiClient(testEndpoint, client: fake.buildClient());
      }),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);

  final app = UncontrolledProviderScope(
    container: container,
    child: const QingluanApp(),
  );
  await tester.pumpWidget(
    captureBoundaryKey == null
        ? app
        : RepaintBoundary(key: captureBoundaryKey, child: app),
  );
  container
      .read(runtimeControllerProvider.notifier)
      .setExternalEndpointForTest(testEndpoint);
  await tester.pumpAndSettle();
  return container;
}

Future<void> selectComposerPolicy(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('选择工具权限'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}
