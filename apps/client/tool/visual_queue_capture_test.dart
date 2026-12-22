import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/session/session_provider.dart';

import '../test/workbench/workbench_test_support.dart';
import 'qa_frames.dart';

const _boundary = Key('queue-qa-boundary');

// 执行中的阶段指示器会持续播放，不等待动画永久停止。
Future<void> _renderFrame(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _capture(WidgetTester tester, String name) async {
  await _renderFrame(tester);
  await saveQaFrame(
    tester,
    find.byKey(_boundary),
    Directory(
      Platform.environment['QINGLUAN_QA_OUTPUT_DIR'] ?? 'build/visual-qa',
    ),
    name,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadQaFonts);
  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('capture ${theme.name} native queue and recovery', (
      tester,
    ) async {
      final fake = FakeRuntimeState()
        ..workspaces.single['name'] = '桌面工作台交互与对话内容渲染验收工程'
        ..sessions.add({
          'id': 'queue',
          'title': '执行中引导与排队',
          'workspaceId': 'ws-1',
          'status': 'running',
        })
        ..messagesBySession['queue'] = [
          {
            'id': 'u',
            'role': 'user',
            'text': '检查项目中的构建配置并运行测试',
            'timestamp': '2026-12-09T00:00:00Z',
          },
          {
            'id': 'a',
            'role': 'assistant',
            'text': '正在检查构建配置，随后验证测试结果。',
            'timestamp': '2026-12-09T00:00:01Z',
          },
        ];
      fake.queueFor('queue')['steering']!.add('先检查构建日志');
      fake.queueFor('queue')['followUp']!.add('完成后总结测试结果');
      final container = await pumpWorkbench(
        tester,
        fake,
        size: const Size(1280, 800),
        captureBoundaryKey: _boundary,
      );
      await container
          .read(appearanceProvider.notifier)
          .update(AppearanceSettings(themeMode: theme));
      container.read(sessionsProvider.notifier).selectSession('queue');
      await container.read(chatProvider.notifier).loadSession('queue');
      await _renderFrame(tester);
      await tester.enterText(find.byType(TextField).last, '同时核对依赖版本');
      await _renderFrame(tester);
      await tester.tap(find.byKey(const Key('composer_queue_expand')));
      await _renderFrame(tester);
      expect(find.text('引导 · 先检查构建日志'), findsOneWidget);
      expect(find.byKey(const Key('composer_stop_with_draft')), findsOneWidget);
      await _capture(tester, 'queue-writing-1280x800-${theme.name}');
      await tester.tap(find.byKey(const Key('composer_primary_action')));
      await _renderFrame(tester);
      expect(find.text('待选择'), findsOneWidget);
      expect(find.byTooltip('停止执行'), findsOneWidget);
      await _capture(tester, 'queue-1280x800-${theme.name}');
      tester.view.physicalSize = const Size(1080, 768);
      final sessions = container.read(sessionsProvider.notifier);
      sessions.setInspectorOpen(true);
      await _capture(tester, 'queue-docked-1080x768-${theme.name}');
      expect(find.byKey(const Key('inspector_docked')), findsOneWidget);
      sessions.setInspectorOpen(false);
      tester.view.physicalSize = const Size(900, 600);
      await _capture(tester, 'queue-900x600-${theme.name}');

      fake.sessions.first['status'] = 'stopped';
      final queue = fake.queueFor('queue');
      queue['returned']!.addAll([...queue['steering']!, ...queue['followUp']!]);
      queue['steering']!.clear();
      queue['followUp']!.clear();
      final runtime = container.read(runtimeControllerProvider.notifier);
      runtime.emitEventForTest({
        'type': 'session.queue',
        'sessionId': 'queue',
        'queue': queue,
      });
      runtime.emitEventForTest({
        'type': 'session.status',
        'sessionId': 'queue',
        'status': 'stopped',
      });
      await tester.pumpAndSettle();
      expect(find.text('待取回 2 条'), findsOneWidget);
      await _capture(tester, 'queue-recovery-900x600-${theme.name}');
      expect(tester.takeException(), isNull);
    });
  }
}
