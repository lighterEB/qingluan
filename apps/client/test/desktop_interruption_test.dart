import 'dart:ui' show AppExitResponse;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_models.dart';
import 'package:qingluan/core/runtime/runtime_process.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';

import 'workbench/workbench_test_support.dart';

class _RecordingRuntime extends RuntimeProcessManager {
  int starts = 0;
  int shutdowns = 0;

  @override
  Future<RuntimeEndpoint> start() async {
    starts++;
    throw StateError('test Runtime is not running');
  }

  @override
  Future<void> shutdown() async => shutdowns++;
}

void main() {
  testWidgets('退出重新核对任务，返回应用不停止任务，确认后才退出', (tester) async {
    final fake = FakeRuntimeState();
    final runtime = _RecordingRuntime();
    await pumpWorkbench(
      tester,
      fake,
      overrides: [runtimeProcessManagerProvider.overrideWithValue(runtime)],
    );
    final previousRequests = fake.diagnosticsRequests;
    fake.activeTasks = 2;
    final exit = tester.binding.handleRequestAppExit();
    await tester.pumpAndSettle();
    expect(fake.diagnosticsRequests, previousRequests + 1);
    expect(find.text('停止任务并退出？'), findsOneWidget);
    expect(runtime.shutdowns, 0);
    await tester.tap(find.text('返回应用'));
    await tester.pumpAndSettle();
    expect(await exit, AppExitResponse.cancel);
    expect(runtime.shutdowns, 0);

    final confirmedExit = tester.binding.handleRequestAppExit();
    await tester.pumpAndSettle();
    await tester.tap(find.text('停止任务并退出'));
    await tester.pumpAndSettle();
    expect(await confirmedExit, AppExitResponse.exit);
    expect(runtime.shutdowns, 1);
  });

  testWidgets('空闲时直接退出，不弹出中断确认', (tester) async {
    final runtime = _RecordingRuntime();
    await pumpWorkbench(
      tester,
      FakeRuntimeState(),
      overrides: [runtimeProcessManagerProvider.overrideWithValue(runtime)],
    );
    final exit = tester.binding.handleRequestAppExit();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(await exit, AppExitResponse.exit);
    expect(runtime.shutdowns, 1);
  });

  testWidgets('任务状态未知时重启也要确认，不沿用诊断页的旧计数', (tester) async {
    final fake = FakeRuntimeState();
    final runtime = _RecordingRuntime();
    await pumpWorkbench(
      tester,
      fake,
      overrides: [runtimeProcessManagerProvider.overrideWithValue(runtime)],
    );
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('关于青鸾'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('重启运行环境'));
    await tester.pumpAndSettle();
    fake.activeTasks = null;
    await tester.tap(find.text('重启运行环境'));
    await tester.pumpAndSettle();
    expect(find.text('无法确认任务状态。继续可能会停止正在执行的任务。'), findsOneWidget);
    expect(runtime.shutdowns, 0);
    await tester.tap(find.text('停止任务并重启'));
    await tester.pumpAndSettle();
    expect(runtime.shutdowns, 1);
    expect(runtime.starts, 1);
  });
}
