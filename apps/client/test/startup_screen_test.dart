import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/app.dart';
import 'package:qingluan/app/startup_screen.dart';
import 'package:qingluan/core/runtime/runtime_api_client.dart';
import 'package:qingluan/core/runtime/runtime_models.dart';
import 'package:qingluan/core/runtime/runtime_process.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/chat/workbench_screen.dart';

import 'workbench/workbench_test_support.dart';

class _StartupRuntime extends RuntimeProcessManager {
  int starts = 0;
  int shutdowns = 0;
  final retry = Completer<RuntimeEndpoint>();

  @override
  Future<RuntimeEndpoint> start() async {
    if (++starts == 1) throw StateError('test startup failure');
    return retry.future;
  }

  @override
  Future<void> shutdown() async {
    shutdowns++;
    if (starts > 1 && !retry.isCompleted) {
      retry.completeError(StateError('test startup canceled'));
    }
  }
}

Future<ProviderContainer> _showApp(
  WidgetTester tester,
  _StartupRuntime runtime, {
  bool autoStart = false,
  http.Client? client,
}) async {
  final mockClient = client ?? FakeRuntimeState().buildClient();
  final container = ProviderContainer(
    overrides: [
      runtimeAutoStartProvider.overrideWithValue(autoStart),
      runtimeProcessManagerProvider.overrideWithValue(runtime),
      runtimeApiProvider.overrideWith((ref) {
        final state = ref.watch(runtimeControllerProvider);
        return state.isConnected
            ? RuntimeApiClient(testEndpoint, client: mockClient)
            : null;
      }),
      appearanceStorageProvider.overrideWithValue(MemoryAppearanceStorage()),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const QingluanApp()),
  );
  return container;
}

void main() {
  testWidgets('连接前只显示启动页，就绪后展开工作台，断连不退回启动页', (tester) async {
    final container = await _showApp(tester, _StartupRuntime());
    expect(find.byType(StartupScreen), findsOneWidget);
    expect(find.byType(WorkbenchScreen), findsNothing);
    expect(find.text('正在启动本地运行环境…'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    final runtime = container.read(runtimeControllerProvider.notifier);
    runtime.setExternalEndpointForTest(testEndpoint);
    final workbench = find.byType(WorkbenchScreen);
    for (var frame = 0; frame < 8 && workbench.evaluate().isEmpty; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(workbench, findsOneWidget);
    expect(
      ModalRoute.of(tester.element(workbench))?.transitionDuration,
      Duration.zero,
    );
    expect(
      find.ancestor(
        of: workbench,
        matching: find.byWidgetPredicate(
          (widget) => widget is ScaleTransition || widget is FadeTransition,
        ),
      ),
      findsNothing,
    );
    await tester.pumpAndSettle();
    expect(find.byType(StartupScreen), findsNothing);

    await runtime.startAndConnect();
    await tester.pumpAndSettle();
    expect(find.byType(WorkbenchScreen), findsOneWidget);
    expect(find.byType(StartupScreen), findsNothing);
  });

  testWidgets('工作区与会话列表都就绪后才显示工作台，不预读正文', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({
        'id': 'existing',
        'title': '启动前已有的会话',
        'workspaceId': 'ws-1',
      });
    final workspacesLoaded = Completer<void>();
    final sessionsLoaded = Completer<void>();
    final requests = <String>[];
    final delegate = fake.buildClient();
    final client = MockClient((request) async {
      final path = request.url.path;
      requests.add(path);
      if (path == '/api/workspaces') await workspacesLoaded.future;
      if (path == '/api/sessions') await sessionsLoaded.future;
      return delegate.get(request.url, headers: request.headers);
    });
    final container = await _showApp(tester, _StartupRuntime(), client: client);
    container
        .read(runtimeControllerProvider.notifier)
        .setExternalEndpointForTest(testEndpoint);
    await tester.pump();
    await tester.pump();
    expect(find.text('正在加载会话…'), findsOneWidget);
    expect(find.byType(WorkbenchScreen), findsNothing);
    expect(requests, unorderedEquals(['/api/sessions', '/api/workspaces']));

    sessionsLoaded.complete();
    await tester.pump();
    expect(find.byType(WorkbenchScreen), findsNothing);
    workspacesLoaded.complete();
    await tester.pumpAndSettle();
    expect(find.byType(WorkbenchScreen), findsOneWidget);
    expect(find.text('demo-repo'), findsOneWidget);
    expect(find.text('启动前已有的会话'), findsOneWidget);
    expect(requests.where((path) => path == '/api/sessions'), hasLength(1));
    expect(requests.where((path) => path == '/api/workspaces'), hasLength(1));
    expect(
      requests.where((path) => path.startsWith('/api/sessions/')),
      isEmpty,
    );
  });

  testWidgets('会话列表加载失败留在启动页，重试不重启已连接的进程', (tester) async {
    final runtime = _StartupRuntime();
    final delegate = FakeRuntimeState().buildClient();
    var sessionRequests = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/api/sessions' && ++sessionRequests == 1) {
        return http.Response(
          '{"error":"test","message":"test list load failure"}',
          500,
        );
      }
      return delegate.get(request.url, headers: request.headers);
    });
    final container = await _showApp(tester, runtime, client: client);
    container
        .read(runtimeControllerProvider.notifier)
        .setExternalEndpointForTest(testEndpoint);
    await tester.pumpAndSettle();
    expect(find.text('会话列表加载失败'), findsOneWidget);
    expect(find.byType(WorkbenchScreen), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, '重试'));
    await tester.pumpAndSettle();
    expect(sessionRequests, 2);
    expect(runtime.starts, 0);
    expect(find.byType(WorkbenchScreen), findsOneWidget);
  });

  testWidgets('启动失败停止等待动画，可重试和查看错误详情', (tester) async {
    final runtime = _StartupRuntime();
    await _showApp(tester, runtime, autoStart: true);
    await tester.pumpAndSettle();
    expect(runtime.starts, 1);
    expect(find.text('未能连接本地运行环境'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.textContaining('test startup failure'), findsNothing);
    await tester.tap(find.text('错误详情'));
    await tester.pumpAndSettle();
    expect(find.textContaining('test startup failure'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '重试'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(runtime.starts, 2);
    expect(find.text('正在启动本地运行环境…'), findsOneWidget);
    expect(find.byType(WorkbenchScreen), findsNothing);

    final exit = tester.binding.handleRequestAppExit();
    await tester.pump();
    expect(await exit, AppExitResponse.exit);
    expect(runtime.shutdowns, 1);
  });

  testWidgets('减少动效时显示静态品牌和启动文字', (tester) async {
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
    await _showApp(tester, _StartupRuntime());
    expect(find.text('青鸾'), findsOneWidget);
    expect(find.text('正在启动本地运行环境…'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });
}
