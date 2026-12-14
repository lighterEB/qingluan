import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/chat/timeline_ruler.dart';
import 'package:qingluan/features/chat/timeline_scroll_state.dart';
import 'package:qingluan/features/session/session_provider.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

import 'workbench_test_support.dart';

Map<String, dynamic> _message(String id, String role, String text) => {
  'id': id,
  'role': role,
  'text': text,
  'timestamp': '2026-12-09T00:00:00Z',
};

List<Map<String, dynamic>> _history(int count) => [
  for (var i = 0; i < count; i++) ...[
    _message('u$i', 'user', '提问 $i'),
    _message(
      'a$i',
      'assistant',
      List.generate(3 + i % 5, (j) => '第 $i 轮正文 $j').join('\n\n'),
    ),
  ],
];

Finder get _timeline => find.byKey(const Key('message_timeline_scroll'));
Finder _item(String id) => find.byKey(ValueKey('timeline-message-$id'));
Finder _mark(String id) => find.byKey(ValueKey('timeline_anchor-$id'));

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('长代码展开及收起后保留阅读上下文，不回到最新轮次', (tester) async {
    final messages = _history(8);
    final source = List.generate(80, (i) => 'int value$i = $i;').join('\n');
    messages[5]['text'] = '实现如下：\n\n```java\n$source\n```\n\n代码说明结束';
    final fake = FakeRuntimeState()
      ..sessions.add({'id': 'fold', 'title': '长代码折叠', 'status': 'completed'})
      ..messagesBySession['fold'] = messages;
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(900, 600),
    );
    container.read(sessionsProvider.notifier).selectSession('fold');
    await container.read(chatProvider.notifier).loadSession('fold');
    await tester.pumpAndSettle();
    await _tap(tester, _mark('u2'));
    final expand = find.text('展开全部 80 行');
    await tester.ensureVisible(expand);
    await tester.pumpAndSettle();
    final controller = tester.widget<CustomScrollView>(_timeline).controller!;
    final before = controller.offset;
    await _tap(tester, expand);
    expect(controller.offset, closeTo(before, 2));
    final collapse = find.text('收起代码');
    await tester.ensureVisible(collapse);
    await tester.pumpAndSettle();
    await _tap(tester, collapse);
    expect(expand.hitTestable(), findsOneWidget);
    expect(container.read(timelineAwayFromBottomProvider), isTrue);
    expect(tester.widget<TimelineRuler>(find.byType(TimelineRuler)).active, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('千轮标尺按高度压缩标记，密集标记的拖动仍可选中真实轮次', (tester) async {
    tester.view.physicalSize = const Size(900, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final anchors = [
      for (var i = 0; i < 1000; i++)
        TimelineTurnAnchor(
          row: i * 2,
          id: 'u$i',
          preview: '提问 $i',
          failed: i == 10,
          matched: i == 500,
          pending: i == 999,
        ),
    ];
    TimelineTurnAnchor? target;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh', 'CN'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        theme: buildQingluanTheme(Brightness.light),
        home: Scaffold(
          body: Align(
            alignment: Alignment.centerRight,
            child: SizedBox(
              width: 24,
              height: 400,
              child: TimelineRuler(
                anchors: anchors,
                active: 100,
                onNavigate: (a) => target = a,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final marks = find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith(
            'timeline_anchor-',
          ),
    );
    expect(marks.evaluate().length, lessThanOrEqualTo(34));
    await _tap(tester, _mark('u10'));
    expect(target?.id, 'u10');
    await _tap(tester, _mark('u999'));
    expect(target?.id, 'u999');
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(_mark('u999')));
    await tester.pumpAndSettle();
    final callout = find.byKey(const Key('timeline_ruler_callout'));
    expect(callout, findsOneWidget);
    expect(
      find.descendant(of: callout, matching: find.textContaining('跳转第 1000 轮')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: callout, matching: find.textContaining('等待审批')),
      findsOneWidget,
    );
    await mouse.removePointer();
    await tester.pumpAndSettle();
    final track = tester.getRect(find.byKey(const Key('timeline_ruler_track')));
    final start = Offset(track.center.dx, track.bottom - 2);
    final end = Offset(track.center.dx, track.top);
    await tester.dragFrom(start, end - start);
    await tester.pumpAndSettle();
    expect(target?.id, 'u0');
    await tester.dragFrom(
      end + const Offset(0, 2),
      start + const Offset(0, 2) - (end + const Offset(0, 2)),
    );
    await tester.pumpAndSettle();
    expect(target?.id, 'u999');
    expect(tester.takeException(), isNull);
  });

  testWidgets('可变高度长会话跨屏定位后可缩放、悬停并保持消息锚点', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({'id': 'long', 'title': '密集会话', 'status': 'completed'})
      ..messagesBySession['long'] = _history(60);
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(900, 600),
    );
    container.read(sessionsProvider.notifier).selectSession('long');
    await container.read(chatProvider.notifier).loadSession('long');
    await tester.pumpAndSettle();
    expect(_item('u0'), findsNothing);
    final ruler = tester.widget<TimelineRuler>(find.byType(TimelineRuler));
    expect(ruler.anchors.length, 60);
    final track = tester.getRect(find.byKey(const Key('timeline_ruler_track')));
    final start = Offset(track.center.dx, track.bottom - 1);
    final end = Offset(track.center.dx, track.top);
    await tester.dragFrom(start, end - start);
    await tester.pumpAndSettle();
    final firstBubble = find.descendant(
      of: _item('u0'),
      matching: find.byKey(const Key('user_message_bubble')),
    );
    // 短消息右对齐，整行中心可能是空白；验证实际气泡可见且可交互。
    expect(firstBubble.hitTestable(), findsOneWidget);
    expect(_item('u59'), findsNothing);
    final anchor = container.read(sessionScrollStoreProvider).anchorFor('long');
    expect(anchor?.messageId, 'u0');
    for (final size in const [
      Size(1024, 768),
      Size(1280, 800),
      Size(1440, 900),
      Size(900, 600),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(firstBubble.hitTestable(), findsOneWidget);
      expect(
        container.read(sessionScrollStoreProvider).anchorFor('long')?.messageId,
        'u0',
      );
      expect(find.byType(TimelineRuler), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(_mark('u0')));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.textContaining('当前阅读轮次', findRichText: true), findsOneWidget);
    await mouse.removePointer();
    await tester.pumpAndSettle();
  });
}
