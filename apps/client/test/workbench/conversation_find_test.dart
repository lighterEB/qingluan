import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/chat/chat_models.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/chat/conversation_find.dart';
import 'package:qingluan/features/chat/message_timeline.dart';
import 'package:qingluan/features/session/session_provider.dart';

import 'workbench_test_support.dart';

final _findInput = find.byKey(const Key('conversation_find_input'));
final _timeline = find.byKey(const Key('message_timeline_scroll'));

Map<String, dynamic> _message(String id, String text, {String role = 'user'}) =>
    {'id': id, 'role': role, 'text': text, 'timestamp': '2026-12-08T00:00:00Z'};

Finder _item(String id) => find.byKey(ValueKey('timeline-message-$id'));

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _chord(WidgetTester tester, {bool mac = false}) async {
  final modifier = mac
      ? LogicalKeyboardKey.metaLeft
      : LogicalKeyboardKey.controlLeft;
  await tester.sendKeyDownEvent(modifier);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
  await tester.sendKeyUpEvent(modifier);
  await _settle(tester);
}

Future<void> _search(WidgetTester tester, String query) async {
  await tester.enterText(_findInput, query);
  await _settle(tester);
}

void _expectVisible(WidgetTester tester, String id) {
  expect(_item(id), findsOneWidget);
  final view = tester.getRect(_timeline);
  final rect = tester.getRect(_item(id));
  expect(rect.bottom, greaterThan(view.top));
  expect(rect.top, lessThan(view.bottom));
  final itemWidget = tester.widget(_item(id));
  if (itemWidget is DecoratedBox) {
    final decoration = itemWidget.decoration as BoxDecoration;
    expect((decoration.border! as Border).left.width, 3);
  } else {
    final bubble = find.descendant(
      of: _item(id),
      matching: find.byKey(const Key('user_message_bubble')),
    );
    final decoration =
        tester.widget<Container>(bubble).decoration! as BoxDecoration;
    expect((decoration.border! as Border).top.width, greaterThan(1));
  }
}

void main() {
  test('按消息匹配字面关键词，使用用户展示正文并排除非正文内容', () {
    const messages = [
      TimelineMessageItem(
        id: 'u',
        role: 'user',
        text: 'internal suffix',
        displayText: 'C++ [x] C++',
        timestamp: '',
      ),
      TimelineMessageItem(
        id: 'a',
        role: 'assistant',
        text: '说明\n\n- **c++**\n后续',
        thinking: 'secret',
        timestamp: '',
      ),
      TimelineMessageItem(
        id: 'c',
        role: 'compaction',
        text: 'C++',
        timestamp: '',
      ),
      TimelineMessageItem(
        id: 'h',
        role: 'assistant',
        text: 'nothing',
        thinking: 'C++',
        timestamp: '',
      ),
    ];
    final result = findConversationMessages(messages, ' C++ ');
    expect(result.map((item) => item.messageId), ['u', 'a']);
    expect(result.map((item) => item.keyword), ['C++', 'c++']);
    expect(result.last.before, '说明 - **');
    expect(result.last.after, '** 后续');
    expect(findConversationMessages(messages, '[x]').single.messageId, 'u');
    expect(findConversationMessages(messages, 'internal'), isEmpty);
    expect(findConversationMessages(messages, 'secret'), isEmpty);
    expect(findConversationMessages(messages, '  '), isEmpty);
  });

  testWidgets('长会话查找跨未渲染消息前后定位，保留草稿与正常时间线', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final fake = FakeRuntimeState()
      ..sessions.add({'id': 'long', 'title': '长会话', 'status': 'completed'})
      ..messagesBySession['long'] = [
        for (var i = 0; i < 84; i++)
          _message(
            'm$i',
            '${i == 2 || i == 43 || i == 81 ? 'MATCH' : '正文'} $i\n${List.filled((i % 5) + 1, '可变高度消息内容').join('\n')}',
            role: i.isEven ? 'user' : 'assistant',
          ),
      ];
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(900, 600),
    );
    container.read(sessionsProvider.notifier).selectSession('long');
    await container.read(chatProvider.notifier).loadSession('long');
    await tester.pumpAndSettle();
    final composer = find.byType(TextField).last;
    await tester.enterText(composer, '保留中的草稿');
    await tester.pumpAndSettle();
    final focus = FocusManager.instance.primaryFocus;
    final scroll = tester.widget<CustomScrollView>(_timeline).controller!;
    expect(find.byKey(const ValueKey('timeline-message-m2')), findsNothing);
    await _chord(tester);
    expect(_findInput, findsOneWidget);
    await _search(tester, 'match');
    expect(find.text('1/3 条'), findsOneWidget);
    _expectVisible(tester, 'm2');
    final first = scroll.offset;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('2/3 条'), findsOneWidget);
    _expectVisible(tester, 'm43');
    expect(scroll.offset, greaterThan(first));
    await tester.tap(find.byTooltip('下一条匹配消息'));
    await tester.pumpAndSettle();
    expect(find.text('3/3 条'), findsOneWidget);
    _expectVisible(tester, 'm81');
    await tester.tap(find.byTooltip('上一条匹配消息'));
    await tester.pumpAndSettle();
    _expectVisible(tester, 'm43');
    await _chord(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_findInput, findsNothing);
    expect(FocusManager.instance.primaryFocus, focus);
    expect(tester.widget<TextField>(composer).controller!.text, '保留中的草稿');
    expect(fake.messageCount, 0);
    expect(find.byType(MessageTimeline), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('流式新增命中不丢失当前选择，切换会话清理查找', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final fake = FakeRuntimeState()
      ..sessions.addAll([
        {'id': 'a', 'title': '会话甲', 'status': 'running'},
        {'id': 'b', 'title': '会话乙', 'status': 'completed'},
      ])
      ..messagesBySession['a'] = [
        _message('initial', '查找关键字'),
        _message('stream', '等待', role: 'assistant'),
      ]
      ..messagesBySession['b'] = [_message('other', '另一条消息')];
    final container = await pumpWorkbench(tester, fake);
    container.read(sessionsProvider.notifier).selectSession('a');
    await container.read(chatProvider.notifier).loadSession('a');
    await _settle(tester);
    await _chord(tester, mac: true);
    await _search(tester, '关键字');
    expect(find.text('1/1 条'), findsOneWidget);
    final runtime = container.read(runtimeControllerProvider.notifier);
    runtime.emitEventForTest({
      'type': 'message.delta',
      'sessionId': 'a',
      'messageId': 'stream',
      'kind': 'text',
      'delta': '关键字',
    });
    await _settle(tester);
    expect(find.text('1/2 条'), findsOneWidget);
    _expectVisible(tester, 'initial');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await _settle(tester);
    expect(find.text('2/2 条'), findsOneWidget);
    _expectVisible(tester, 'stream');
    await _search(tester, '没有命中');
    expect(find.text('无匹配结果'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (widget) => widget is IconButton && widget.tooltip == '下一条匹配消息',
            ),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('会话乙'));
    await tester.pumpAndSettle();
    expect(_findInput, findsNothing);
    expect(container.read(sessionsProvider).selectedSessionId, 'b');
    await tester.tap(find.byTooltip('在对话中查找'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(_findInput).controller!.text, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
