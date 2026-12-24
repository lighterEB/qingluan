import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/session/session_provider.dart';

import '../test/workbench/workbench_test_support.dart';

void main() {
  testWidgets('长回复滚动和设置往返的工作量', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({'id': 'perf', 'title': '长回复', 'status': 'running'})
      ..messagesBySession['perf'] = [
        for (var i = 0; i < 1000; i++) ...[
          {'id': 'u$i', 'role': 'user', 'text': '问题 $i'},
          {
            'id': 'a$i',
            'role': 'assistant',
            'text': i == 999
                ? List.generate(
                    80,
                    (j) => '第 $j 段：**检查配置** 和 `settings`。',
                  ).join('\n\n')
                : '回答 $i',
          },
        ],
      ];
    final container = await pumpWorkbench(tester, fake);
    container.read(sessionsProvider.notifier).selectSession('perf');
    await container.read(chatProvider.notifier).loadSession('perf');
    await tester.pumpAndSettle();
    final scroll = find.byKey(const Key('message_timeline_scroll'));
    final original = tester.element(scroll);
    final center = tester.getCenter(scroll);
    String visible() =>
        tester.widget<MarkdownBody>(find.bySubtype<MarkdownBody>().last).data;
    var previous = visible();
    var changes = 0;
    final watch = Stopwatch()..start();
    for (var i = 0; i < 30; i++) {
      await tester.sendEventToBinding(
        PointerScrollEvent(
          kind: PointerDeviceKind.mouse,
          position: center,
          scrollDelta: Offset(0, i < 18 ? -32 : 32),
        ),
      );
      container.read(runtimeControllerProvider.notifier).emitEventForTest({
        'type': 'message.delta',
        'sessionId': 'perf',
        'messageId': 'a999',
        'kind': 'text',
        'delta': '新增$i。',
      });
      await tester.pump(const Duration(milliseconds: 16));
      final text = visible();
      if (previous != text) changes++;
      previous = text;
    }
    stdout.writeln(
      'SCROLL ${watch.elapsedMilliseconds}ms, Markdown updates: $changes',
    );
    expect(changes, inInclusiveRange(1, 3));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(visible(), endsWith('新增29。'));
    final position = tester
        .widget<CustomScrollView>(scroll)
        .controller!
        .position;
    final offset = position.pixels;
    expect(offset, lessThan(position.maxScrollExtent));
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    watch.reset();
    await tester.tap(find.text('返回应用'));
    await tester.pumpAndSettle(const Duration(milliseconds: 16));
    expect(tester.element(scroll), same(original));
    expect(position.pixels, closeTo(offset, 1));
    stdout.writeln(
      'RETURN ${watch.elapsedMilliseconds}ms, retained: ${identical(original, tester.element(scroll))}',
    );
  });
}
