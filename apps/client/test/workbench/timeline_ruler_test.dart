import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/chat/chat_models.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/chat/timeline_ruler.dart';
import 'package:qingluan/features/chat/timeline_scroll_state.dart';
import 'package:qingluan/features/session/session_provider.dart';

import 'workbench_test_support.dart';

Map<String, dynamic> _message(String id, String text, String role) => {
  'id': id,
  'role': role,
  'text': text,
  'timestamp': '2026-12-09T00:00:00Z',
};

List<Map<String, dynamic>> _history(int turns) => [
  for (var i = 0; i < turns; i++) ...[
    _message('u$i', '提问 $i', 'user'),
    _message(
      'a$i',
      List.generate(8 + i % 4, (j) => '轮次 $i 正文 $j').join('\n\n'),
      'assistant',
    ),
  ],
];

Finder _item(String id) => find.byKey(ValueKey('timeline-message-$id'));
Finder _mark(String id) => find.byKey(ValueKey('timeline_anchor-$id'));
Finder get _scroll => find.byKey(const Key('message_timeline_scroll'));
ScrollController _controller(WidgetTester tester) =>
    tester.widget<CustomScrollView>(_scroll).controller!;

void _visible(WidgetTester tester, String id) {
  expect(_item(id), findsOneWidget);
  final rect = tester.getRect(_item(id));
  final view = tester.getRect(_scroll);
  expect(rect.top, lessThan(view.bottom));
  expect(rect.bottom, greaterThan(view.top));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await _settle(tester);
}

void main() {
  test('轮次标记以真实用户消息为锚点，汇总错误、审批和查找命中', () {
    const rows = [
      [
        TimelineMessageItem(
          id: 'u1',
          role: 'user',
          text: 'internal',
          displayText: '可见提问',
          timestamp: '',
        ),
      ],
      [
        TimelineMessageItem(
          id: 'a1',
          role: 'assistant',
          text: '命中',
          timestamp: '',
          toolCalls: [
            ToolCallItem(id: 't1', name: 'read', input: {}, status: 'failed'),
          ],
        ),
      ],
      [TimelineMessageItem(id: 'u2', role: 'user', text: '下一问', timestamp: '')],
      [
        TimelineMessageItem(
          id: 'a2',
          role: 'assistant',
          text: '',
          timestamp: '',
          toolCalls: [
            ToolCallItem(
              id: 't2',
              name: 'write',
              input: {},
              status: 'pending_approval',
            ),
          ],
        ),
      ],
    ];
    final anchors = timelineTurnAnchors(rows, {'a1'}, {'t2'});
    expect(anchors.map((a) => a.id), ['u1', 'u2']);
    expect(anchors.first.preview, '可见提问');
    expect(anchors.first.failed, isTrue);
    expect(anchors.first.matched, isTrue);
    expect(anchors.last.pending, isTrue);
    expect(activeTimelineTurn(anchors, 1), 0);
    expect(activeTimelineTurn(anchors, 3), 1);
  });

  testWidgets('长会话标尺跨未构建行跳转、上一下一轮、拖动与查找联动', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({'id': 'long', 'title': '导航尺', 'status': 'completed'})
      ..messagesBySession['long'] = _history(14);
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(900, 600),
    );
    container.read(sessionsProvider.notifier).selectSession('long');
    await container.read(chatProvider.notifier).loadSession('long');
    await tester.pumpAndSettle();
    expect(find.byType(TimelineRuler), findsOneWidget);
    expect(
      tester.getCenter(_mark('u1')).dy - tester.getCenter(_mark('u0')).dy,
      lessThan(16),
    );
    expect(_item('u0'), findsNothing);
    await _tap(tester, _mark('u0'));
    _visible(tester, 'u0');
    expect(tester.widget<TimelineRuler>(find.byType(TimelineRuler)).active, 0);
    await _tap(tester, find.byTooltip('下一轮提问'));
    _visible(tester, 'u1');
    await _tap(tester, find.byTooltip('上一轮提问'));
    _visible(tester, 'u0');
    final track = tester.getRect(find.byKey(const Key('timeline_ruler_track')));
    final start = Offset(track.center.dx, track.top + 2);
    final end = Offset(track.center.dx, track.bottom - 2);
    await tester.dragFrom(start, end - start);
    await tester.pumpAndSettle();
    _visible(tester, 'u13');
    await _tap(tester, find.byTooltip('在对话中查找'));
    await tester.enterText(
      find.byKey(const Key('conversation_find_input')),
      '提问 5',
    );
    await tester.pumpAndSettle();
    _visible(tester, 'u5');
    final ruler = tester.widget<TimelineRuler>(find.byType(TimelineRuler));
    expect(ruler.active, 5);
    expect(ruler.anchors[5].matched, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('流式输出时连续滚轮逐帧前进，停滚后保留阅读位置', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({'id': 'long', 'title': '正在回复', 'status': 'running'})
      ..messagesBySession['long'] = [
        _message('u2', List.filled(48, '历史正文').join('\n'), 'user'),
        _message('a2', '开始回复', 'assistant'),
      ];
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(900, 600),
    );
    container.read(sessionsProvider.notifier).selectSession('long');
    await container.read(chatProvider.notifier).loadSession('long');
    await _settle(tester);
    final position = _controller(tester).position;
    final start = position.pixels;
    final samples = <double>[];
    void appendReply() {
      container.read(runtimeControllerProvider.notifier).emitEventForTest({
        'type': 'message.delta',
        'sessionId': 'long',
        'messageId': 'a2',
        'kind': 'text',
        'delta': '\n\n继续输出。',
      });
    }

    for (var i = 0; i < 8; i++) {
      await tester.sendEventToBinding(
        PointerScrollEvent(
          kind: PointerDeviceKind.mouse,
          position: tester.getCenter(_scroll),
          scrollDelta: const Offset(0, -40),
        ),
      );
      if (i.isEven) appendReply();
      await tester.pump(const Duration(milliseconds: 16));
      samples.add(start - position.pixels);
    }
    await _settle(tester);
    // 首帧建立动画时钟，后续帧必须在连续输入期间就有位移。
    expect(samples.last, lessThan(320));
    for (var i = 1; i < samples.length; i++) {
      expect(samples[i], greaterThan(samples[i - 1]), reason: '$samples');
    }
    expect(position.pixels, closeTo(start - 320, 1));
    expect(position.maxScrollExtent, greaterThan(start));
    appendReply();
    await _settle(tester);
    expect(position.pixels, closeTo(start - 320, 1));
    expect(container.read(timelineNewContentProvider), isTrue);
  });

  testWidgets('底部轻滚立即暂停跟随，手动滚回底部后恢复跟随', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({'id': 'long', 'title': '正在回复', 'status': 'running'})
      ..messagesBySession['long'] = _history(14);
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(900, 600),
    );
    container.read(sessionsProvider.notifier).selectSession('long');
    await container.read(chatProvider.notifier).loadSession('long');
    await _settle(tester);
    final position = _controller(tester).position;
    final bottom = position.maxScrollExtent;
    expect(position.pixels, closeTo(bottom, 1));

    Future<void> wheel(double dy) => tester.sendEventToBinding(
      PointerScrollEvent(
        kind: PointerDeviceKind.mouse,
        position: tester.getCenter(_scroll),
        scrollDelta: Offset(0, dy),
      ),
    );

    void appendReply() {
      container.read(runtimeControllerProvider.notifier).emitEventForTest({
        'type': 'message.delta',
        'sessionId': 'long',
        'messageId': 'a13',
        'kind': 'text',
        'delta': '\n\n新增段落，继续输出。',
      });
    }

    await wheel(-8);
    await _settle(tester);
    expect(position.pixels, closeTo(bottom - 8, 1));
    expect(find.byKey(const Key('timeline_back_to_bottom')), findsOneWidget);
    appendReply();
    await _settle(tester);
    expect(position.pixels, closeTo(bottom - 8, 1));
    expect(container.read(timelineNewContentProvider), isTrue);

    await wheel(120);
    await _settle(tester);
    final resumedBottom = position.maxScrollExtent;
    expect(position.pixels, closeTo(resumedBottom, 1));
    expect(container.read(timelineNewContentProvider), isFalse);
    appendReply();
    await _settle(tester);
    expect(position.maxScrollExtent, greaterThan(resumedBottom));
    expect(position.pixels, closeTo(position.maxScrollExtent, 1));

    final beforePan = position.pixels;
    await tester.drag(
      _scroll,
      const Offset(0, 26),
      kind: PointerDeviceKind.trackpad,
    );
    appendReply();
    await _settle(tester);
    expect(beforePan - position.pixels, inInclusiveRange(1, 26));
    expect(container.read(timelineNewContentProvider), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('切换会话恢复行内阅读锚点，新增内容不拉回底部', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.addAll([
        {'id': 'long', 'title': '历史会话', 'status': 'running'},
        {'id': 'short', 'title': '短会话', 'status': 'completed'},
      ])
      ..messagesBySession['long'] = _history(10)
      ..messagesBySession['short'] = [_message('other', '短消息', 'user')];
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(900, 600),
    );
    final sessions = container.read(sessionsProvider.notifier);
    final chat = container.read(chatProvider.notifier);
    sessions.selectSession('long');
    await chat.loadSession('long');
    await _settle(tester);
    await _tap(tester, _mark('u3'));
    final scroll = _controller(tester);
    scroll.jumpTo(scroll.offset + 75);
    await _settle(tester);
    final anchor = container
        .read(sessionScrollStoreProvider)
        .anchorFor('long')!;
    final relativeY =
        tester.getTopLeft(_item(anchor.messageId)).dy -
        tester.getTopLeft(_scroll).dy;
    final before = scroll.offset;
    container.read(runtimeControllerProvider.notifier).emitEventForTest({
      'type': 'message.delta',
      'sessionId': 'long',
      'messageId': 'a9',
      'kind': 'text',
      'delta': '\n\n新内容',
    });
    await _settle(tester);
    expect(scroll.offset, closeTo(before, 1));
    expect(container.read(timelineNewContentProvider), isTrue);
    expect(find.byKey(const Key('timeline_new_content')), findsOneWidget);
    sessions.selectSession('short');
    await chat.loadSession('short');
    await _settle(tester);
    expect(find.byType(TimelineRuler), findsNothing);
    sessions.selectSession('long');
    await _settle(tester);
    _visible(tester, anchor.messageId);
    expect(
      tester.getTopLeft(_item(anchor.messageId)).dy -
          tester.getTopLeft(_scroll).dy,
      closeTo(relativeY, 2),
    );
    expect(
      container.read(sessionScrollStoreProvider).anchorFor('long')!.messageId,
      anchor.messageId,
    );
    await _tap(tester, find.byKey(const Key('timeline_back_to_bottom')));
    expect(container.read(timelineNewContentProvider), isFalse);
    expect(
      container.read(sessionScrollStoreProvider).anchorFor('long'),
      isNull,
    );
    expect(tester.takeException(), isNull);
  });
}
