import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:super_sliver_list_fork/super_sliver_list_fork.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/chat/timeline_ruler.dart';
import 'package:qingluan/features/chat/timeline_scroll_state.dart';
import 'package:qingluan/features/session/session_provider.dart';

import '../test/workbench/workbench_test_support.dart';
import 'qa_frames.dart';

const _turns = 1000;
const _session = 'long-history';

Map<String, dynamic> _message(String id, String role, String text) => {
  'id': id,
  'role': role,
  'text': text,
  'timestamp': '2026-12-09T00:00:00Z',
};

Finder _messageWidget(String id) =>
    find.byKey(ValueKey('timeline-message-$id'));

int _mountedMessages() => find
    .byWidgetPredicate((widget) {
      final key = widget.key;
      return key is ValueKey<String> &&
          key.value.startsWith('timeline-message-');
    })
    .evaluate()
    .length;

// A small mounted count alone does not prove lazy layout: the old SliverList
// built and discarded thousands of intermediate rows. Verify they remain unmeasured.
void _expectLazyHistory(WidgetTester tester) {
  expect(_mountedMessages(), lessThan(80));
  final controller = tester
      .widget<SuperSliverList>(find.byType(SuperSliverList))
      .listController!;
  expect(
    controller.numberOfItemsWithEstimatedExtent,
    greaterThan(controller.numberOfItems * .9),
  );
}

Future<void> _measure(
  WidgetTester tester,
  String label,
  Future<void> Function() action, {
  bool Function()? until,
}) async {
  final watch = Stopwatch()..start();
  await action();
  var frames = 0;
  for (; frames < 24; frames++) {
    await tester.pump(const Duration(milliseconds: 16));
    if (frames >= 6 && (until == null || until())) break;
  }
  watch.stop();
  // Real test-process elapsed time, not physical display frame timings.
  stdout.writeln(
    'LONG_HISTORY $label: ${watch.elapsedMilliseconds} ms, ${frames + 1} pumps, ${_mountedMessages()} mounted messages, RSS ${ProcessInfo.currentRss ~/ (1024 * 1024)} MiB',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadQaFonts);
  testWidgets(
    '1000 actual turns: lazy rows, distant navigation and streaming reading anchor',
    (tester) async {
      final messages = [
        for (var i = 0; i < _turns; i++) ...[
          _message('u$i', 'user', '第 $i 轮提问'),
          _message(
            'a$i',
            'assistant',
            List.generate(
                  2 + i % 6,
                  (j) => '第 $i 轮说明 $j：检查实际配置和结果。',
                ).join('\n\n') +
                (i % 11 == 0
                    ? '\n\n```java\n${List.generate(32, (j) => 'int value$j = $j;').join('\n')}\n```'
                    : ''),
          ),
        ],
      ];
      final fake = FakeRuntimeState()
        ..sessions.addAll([
          {'id': _session, 'title': '千轮实际历史', 'status': 'running'},
          {'id': 'short', 'title': '另一会话', 'status': 'completed'},
        ])
        ..messagesBySession[_session] = messages
        ..messagesBySession['short'] = [_message('other', 'user', '短会话')];
      final container = await pumpWorkbench(
        tester,
        fake,
        size: const Size(1280, 800),
      );
      final sessions = container.read(sessionsProvider.notifier);
      final chat = container.read(chatProvider.notifier);
      await _measure(
        tester,
        'open',
        () async {
          sessions.selectSession(_session);
          await chat.loadSession(_session);
        },
        until: () => _messageWidget('a999').hitTestable().evaluate().isNotEmpty,
      );
      expect(find.byType(TimelineRuler), findsOneWidget);
      expect(
        tester.widget<TimelineRuler>(find.byType(TimelineRuler)).anchors.length,
        _turns,
      );
      expect(_messageWidget('a999').hitTestable(), findsOneWidget);
      expect(_messageWidget('u0'), findsNothing);
      _expectLazyHistory(tester);
      // The row center can be empty; verify the actual user bubble and its reading anchor.
      final firstBubble = find.descendant(
        of: _messageWidget('u0'),
        matching: find.byKey(const Key('user_message_bubble')),
      );
      final track = tester.getRect(
        find.byKey(const Key('timeline_ruler_track')),
      );
      final start = Offset(track.center.dx, track.bottom - 1);
      // The top edge maps to index zero; one pixel inside a compressed
      // thousand-turn track can map to a later turn.
      final end = Offset(track.center.dx, track.top - 1);
      await _measure(
        tester,
        'last-to-first',
        () => tester.dragFrom(start, end - start),
        until: () => firstBubble.hitTestable().evaluate().isNotEmpty,
      );
      expect(firstBubble.hitTestable(), findsOneWidget);
      expect(
        container
            .read(sessionScrollStoreProvider)
            .anchorFor(_session)
            ?.messageId,
        'u0',
      );
      expect(_messageWidget('a999'), findsNothing);
      _expectLazyHistory(tester);
      final scroll = tester
          .widget<CustomScrollView>(
            find.byKey(const Key('message_timeline_scroll')),
          )
          .controller!;
      final before = scroll.offset;
      await _measure(tester, 'streaming', () async {
        final runtime = container.read(runtimeControllerProvider.notifier);
        for (var i = 0; i < 20; i++) {
          runtime.emitEventForTest({
            'type': 'message.delta',
            'sessionId': _session,
            'messageId': 'a999',
            'kind': 'text',
            'delta': ' 更新$i',
          });
          await tester.pump(const Duration(milliseconds: 16));
        }
      });
      expect(scroll.offset, closeTo(before, 1));
      expect(container.read(timelineNewContentProvider), isTrue);
      await _measure(tester, 'switch-away-and-back', () async {
        sessions.selectSession('short');
        await chat.loadSession('short');
        await tester.pumpAndSettle();
        sessions.selectSession(_session);
      }, until: () => firstBubble.hitTestable().evaluate().isNotEmpty);
      expect(firstBubble.hitTestable(), findsOneWidget);
      expect(
        container
            .read(sessionScrollStoreProvider)
            .anchorFor(_session)
            ?.messageId,
        'u0',
      );
      await _measure(
        tester,
        'return-latest',
        () => tester.tap(find.byKey(const Key('timeline_back_to_bottom'))),
        until: () => _messageWidget('a999').hitTestable().evaluate().isNotEmpty,
      );
      expect(_messageWidget('a999').hitTestable(), findsOneWidget);
      expect(container.read(timelineNewContentProvider), isFalse);
      _expectLazyHistory(tester);
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
