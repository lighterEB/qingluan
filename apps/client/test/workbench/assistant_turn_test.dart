import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/chat/assistant_turn.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/session/session_provider.dart';

import 'workbench_test_support.dart';

Map<String, dynamic> _message(
  String id,
  String role,
  String text, {
  String? thinking,
  String? stopReason,
  List<Map<String, dynamic>> calls = const [],
}) => {
  'id': id,
  'role': role,
  'text': text,
  'timestamp': '2026-12-08T00:00:00Z',
  'thinking': thinking,
  'stopReason': stopReason,
  'toolCalls': calls,
};

Map<String, dynamic> _call(String name, String status) => {
  'id': name,
  'name': name,
  'status': status,
  'isError': status == 'failed',
};

void main() {
  testWidgets('同一轮跨助手消息聚合，保留中间正文、失败与原始顺序', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({'id': 'turn', 'title': '聚合验收', 'status': 'completed'})
      ..messagesBySession['turn'] = [
        _message('u', 'user', '检查项目'),
        _message(
          'a1',
          'assistant',
          '先读取配置',
          thinking: '检查配置步骤',
          stopReason: 'toolUse',
          calls: [_call('read_config', 'completed')],
        ),
        _message(
          'a2',
          'assistant',
          '',
          stopReason: 'toolUse',
          calls: [
            _call('find_files', 'completed'),
            _call('write_file', 'failed'),
          ],
        ),
        _message('a3', 'assistant', '最后回答', stopReason: 'stop'),
      ];
    final container = await pumpWorkbench(tester, fake);
    container.read(sessionsProvider.notifier).selectSession('turn');
    await container.read(chatProvider.notifier).loadSession('turn');
    await tester.pumpAndSettle();

    expect(find.byType(AssistantTurn), findsOneWidget);
    final toggle = find.byKey(const Key('assistant_turn_toggle'));
    expect(toggle, findsOneWidget);
    expect(find.text('已调用工具 3 次'), findsOneWidget);
    expect(find.textContaining('失败 1 次'), findsNothing);
    expect(find.text('read_config'), findsNothing);
    expect(find.text('find_files'), findsNothing);
    expect(find.text('write_file'), findsNothing);
    expect(find.text('检查配置步骤'), findsNothing);
    expect(find.text('先读取配置', findRichText: true), findsOneWidget);
    expect(find.text('最后回答', findRichText: true), findsOneWidget);

    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('检查配置步骤'), findsOneWidget);
    expect(find.text('read_config'), findsOneWidget);
    expect(find.text('find_files'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('read_config')).dy,
      lessThan(tester.getTopLeft(find.text('find_files')).dy),
    );
    expect(
      tester.getTopLeft(find.text('find_files')).dy,
      lessThan(tester.getTopLeft(find.text('write_file')).dy),
    );
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('read_config'), findsNothing);
    expect(find.text('write_file'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('运行阶段复用轮次折叠入口，压缩与审批不重复显示阶段', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({'id': 'live', 'title': '当前任务', 'status': 'running'})
      ..messagesBySession['live'] = [
        _message('u', 'user', '检查项目'),
        _message(
          'a',
          'assistant',
          '',
          thinking: '检查配置',
          stopReason: 'toolUse',
          calls: [_call('read_config', 'running')],
        ),
        _message('c', 'compaction', ''),
      ];
    final container = await pumpWorkbench(tester, fake);
    container.read(sessionsProvider.notifier).selectSession('live');
    await container.read(chatProvider.notifier).loadSession('live');
    await tester.pumpAndSettle();
    final toggle = find.byKey(const Key('assistant_turn_toggle'));
    final bar = find.byKey(const Key('turn_activity_bar'));
    expect(bar, findsOneWidget);
    expect(find.descendant(of: toggle, matching: bar), findsOneWidget);
    expect(find.text('检查配置'), findsNothing);
    expect(find.text('已调用工具 1 次'), findsNothing);

    container.read(runtimeControllerProvider.notifier).emitEventForTest({
      'type': 'approval.requested',
      'sessionId': 'live',
      'approval': {
        'approvalId': 'approval',
        'sessionId': 'live',
        'toolCallId': 'read_config',
        'toolName': 'read_config',
        'input': {'path': 'a.txt'},
        'summary': '读取 a.txt',
      },
    });
    await tester.pumpAndSettle();
    expect(bar, findsNothing);
    expect(toggle, findsOneWidget);
    expect(find.text('工具审批 · read_config'), findsOneWidget);
    expect(find.text('允许'), findsOneWidget);
  });

  testWidgets('查找可定位同一执行轮次中的不同正文', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({'id': 'turn', 'title': '查找验收', 'status': 'completed'})
      ..messagesBySession['turn'] = [
        _message('u', 'user', '检查项目'),
        _message(
          'a1',
          'assistant',
          'MATCH 第一条',
          stopReason: 'toolUse',
          calls: [_call('read_config', 'completed')],
        ),
        _message(
          'a2',
          'assistant',
          List.filled(40, '较长的中间说明').join('\n\n'),
          stopReason: 'toolUse',
        ),
        _message('a3', 'assistant', 'MATCH 最后一条', stopReason: 'stop'),
      ];
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(900, 600),
    );
    container.read(sessionsProvider.notifier).selectSession('turn');
    await container.read(chatProvider.notifier).loadSession('turn');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('在对话中查找'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('conversation_find_input')),
      'MATCH',
    );
    await tester.pumpAndSettle();
    final scroll = find.byKey(const Key('message_timeline_scroll'));
    void expectVisible(String id) {
      final rect = tester.getRect(find.byKey(ValueKey('timeline-message-$id')));
      final view = tester.getRect(scroll);
      expect(rect.bottom, greaterThan(view.top));
      expect(rect.top, lessThan(view.bottom));
    }

    expectVisible('a1');
    await tester.tap(find.byTooltip('下一条匹配消息'));
    await tester.pumpAndSettle();
    expectVisible('a3');
    expect(tester.takeException(), isNull);
  });
}
