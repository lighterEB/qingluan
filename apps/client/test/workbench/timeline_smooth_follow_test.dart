import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/features/chat/timeline_smooth_scroll.dart';

void main() {
  testWidgets('自动跟随连续趋近底部，流式增长期间保持同一活动', (tester) async {
    final scroll = LinearWheelScrollController();
    addTearDown(scroll.dispose);
    final count = ValueNotifier<int>(30);
    addTearDown(count.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(),
          child: Scaffold(
            body: ValueListenableBuilder<int>(
              valueListenable: count,
              builder: (context, value, _) => ListView.builder(
                controller: scroll,
                itemExtent: 80,
                itemCount: value,
                itemBuilder: (_, index) => Text('row-$index'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    final before = scroll.offset;
    final targetBefore = scroll.position.maxScrollExtent;
    expect(before, closeTo(targetBefore, 0.1));

    count.value = 80;
    await tester.pump();
    final grownTarget = scroll.position.maxScrollExtent;
    expect(grownTarget, greaterThan(targetBefore));
    scroll.followToEnd();
    expect(scroll.isFollowingEnd, isTrue);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(scroll.offset, greaterThan(before));
    expect(scroll.offset, lessThan(grownTarget - 1));
    expect(scroll.isFollowingEnd, isTrue);

    count.value = 100;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(scroll.isFollowingEnd, isTrue);
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(scroll.offset, closeTo(scroll.position.maxScrollExtent, 1));
  });

  testWidgets('减少动效时自动跟随直接定位底部', (tester) async {
    final scroll = LinearWheelScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: ListView.builder(
              controller: scroll,
              itemExtent: 80,
              itemCount: 40,
              itemBuilder: (_, index) => Text('row-$index'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    scroll.jumpTo(0);
    await tester.pump();
    scroll.followToEnd();
    expect(scroll.isFollowingEnd, isFalse);
    expect(scroll.offset, closeTo(scroll.position.maxScrollExtent, 0.1));
  });
}
