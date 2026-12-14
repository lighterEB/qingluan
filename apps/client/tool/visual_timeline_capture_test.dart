import 'dart:io';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/chat/timeline_ruler.dart';
import 'package:qingluan/features/session/session_provider.dart';

import '../test/workbench/workbench_test_support.dart';
import 'qa_frames.dart';

const _boundary = Key('timeline-qa-boundary');
const _questions = [
  '检查 Runtime 与 Client 的连接状态',
  '实现代码高亮与原文复制',
  '优化会话恢复与阅读定位',
  '检查工具调用的失败处理',
  '补充导航尺与轮次标记',
  '核对项目文档与设计规范',
  '验证搜索结果与滚动锚点',
  '检查界面在窄窗口下的表现',
  '优化长日志与代码折叠',
  '运行完整回归测试',
  '检查权限审批与安全边界',
  '汇总本轮执行结果',
];
final _output = Directory(
  Platform.environment['QINGLUAN_QA_OUTPUT_DIR'] ?? 'build/visual-qa',
);

List<Map<String, dynamic>> _history() => [
  for (var i = 0; i < _questions.length; i++) ...[
    {
      'id': 'u$i',
      'role': 'user',
      'text': _questions[i],
      'timestamp': '2026-12-09T00:00:00Z',
    },
    {
      'id': 'a$i',
      'role': 'assistant',
      'text':
          '### 第 ${i + 1} 轮检查结果\n\n已核对实际工程状态，并保留完整的执行记录。\n\n'
          '1. 读取相关实现与配置。\n2. 核对交互状态与历史记录。\n3. 验证异常场景及恢复行为。\n\n'
          '本轮检查将以实际运行结果为准。',
      if (i < _questions.length - 1) 'stopReason': 'stop',
      'timestamp': '2026-12-09T00:00:01Z',
      if (i == 3)
        'toolCalls': [
          {
            'id': 'failed-call',
            'name': 'bash',
            'status': 'failed',
            'isError': true,
            'input': {'command': 'npm test'},
            'output': 'A test failed.',
          },
        ],
      if (i == 10)
        'toolCalls': [
          {
            'id': 'approval-call',
            'name': 'write',
            'status': 'pending_approval',
            'input': {'path': 'src/main.ts'},
          },
        ],
    },
  ],
];

// The running turn keeps a repeating activity pulse. Advance finite UI
// transitions without waiting for that intentionally continuous animation.
Future<void> _advanceTransitions(WidgetTester tester) async {
  for (var frame = 0; frame < 20; frame++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(tester.takeException(), isNull);
}

Future<void> _capture(WidgetTester tester, String name) async {
  await _advanceTransitions(tester);
  await saveQaFrame(tester, find.byKey(_boundary), _output, name);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadQaFonts);
  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('capture ${theme.name} timeline ruler and history', (
      tester,
    ) async {
      final fake = FakeRuntimeState()
        ..sessions.add({
          'id': 'review',
          'title': '长会话导航验收',
          'status': 'running',
        })
        ..messagesBySession['review'] = _history();
      final container = await pumpWorkbench(
        tester,
        fake,
        size: const Size(1280, 800),
        captureBoundaryKey: _boundary,
      );
      await container
          .read(appearanceProvider.notifier)
          .update(AppearanceSettings(themeMode: theme));
      container.read(sessionsProvider.notifier).selectSession('review');
      await container.read(chatProvider.notifier).loadSession('review');
      await _advanceTransitions(tester);
      expect(find.byType(TimelineRuler), findsOneWidget);
      final anchor = find.byKey(const ValueKey('timeline_anchor-u4'));
      await tester.tap(anchor);
      await _advanceTransitions(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(anchor));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const Key('timeline_ruler_callout')), findsOneWidget);
      await _capture(tester, 'timeline-hover-1280x800-${theme.name}');
      await mouse.removePointer();
      await _advanceTransitions(tester);
      container.read(runtimeControllerProvider.notifier).emitEventForTest({
        'type': 'message.delta',
        'sessionId': 'review',
        'messageId': 'a11',
        'kind': 'text',
        'delta': '\n\n新增的执行结果。',
      });
      await _advanceTransitions(tester);
      expect(find.byKey(const Key('timeline_new_content')), findsOneWidget);
      await _capture(tester, 'timeline-unread-1280x800-${theme.name}');
      tester.view.physicalSize = const Size(900, 600);
      await _advanceTransitions(tester);
      await tester.tap(find.byTooltip('在对话中查找'));
      await _advanceTransitions(tester);
      await tester.enterText(
        find.byKey(const Key('conversation_find_input')),
        '失败处理',
      );
      await _advanceTransitions(tester);
      await _capture(tester, 'timeline-search-900x600-${theme.name}');
      expect(tester.takeException(), isNull);
    });
  }
}
