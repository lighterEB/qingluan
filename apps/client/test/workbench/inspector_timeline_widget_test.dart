import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/chat/composer_surface.dart';
import 'package:qingluan/features/chat/message_bubble.dart';
import 'package:qingluan/features/chat/timeline_scroll_state.dart';
import 'package:qingluan/features/session/session_provider.dart';

import 'workbench_test_support.dart';

class _SpyTimelineScrollNotifier extends TimelineScrollCommandNotifier {
  final sessions = <String>[];

  @override
  void trigger(String sessionId) => sessions.add(sessionId);
}

ScrollController _timelineScrollController(WidgetTester tester) => tester
    .widget<CustomScrollView>(find.byKey(const Key('message_timeline_scroll')))
    .controller!;

void main() {
  _registerMessageLayoutTests();
  _registerConversationActionTests();
  _registerScrollControlsTest();
  _registerSubmitWhileReadingTest();
  _registerContinueAndFollowTest();
}

void _registerMessageLayoutTests() {
  testWidgets('对话时间线和输入框在四种桌面尺寸使用同一阅读列', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({'id': 'aligned', 'title': '阅读列'})
      ..messagesBySession['aligned'] = [
        {'id': 'user', 'role': 'user', 'text': '检查阅读列'},
      ];
    final container = await pumpWorkbench(tester, fake);
    container.read(sessionsProvider.notifier).selectSession('aligned');
    await container.read(chatProvider.notifier).loadSession('aligned');
    for (final size in const [
      Size(900, 600),
      Size(1024, 768),
      Size(1280, 800),
      Size(1440, 900),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      final composer = tester.getRect(find.byType(ComposerSurface));
      final timeline = tester.getRect(find.byType(MessageBubble));
      expect(composer.left, closeTo(timeline.left, 0.01), reason: '$size');
      expect(composer.right, closeTo(timeline.right, 0.01), reason: '$size');
      if (size.width >= 1280) expect(composer.width, 760);
    }
  });

  testWidgets('短用户消息收缩，长消息在宽窄窗口内保持右对齐', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({
        'id': 'sess-bubble',
        'title': '消息气泡测试',
        'status': 'completed',
      })
      ..messagesBySession['sess-bubble'] = [
        {
          'id': 'short',
          'role': 'user',
          'text': '你好',
          'createdAt': '2026-01-01T00:00:00Z',
        },
        {
          'id': 'long',
          'role': 'user',
          'text': List.filled(40, '较长消息').join(' '),
          'createdAt': '2026-01-01T00:00:01Z',
        },
      ];
    final container = await pumpWorkbench(tester, fake);
    container.read(sessionsProvider.notifier).selectSession('sess-bubble');
    await container.read(chatProvider.notifier).loadSession('sess-bubble');
    for (final size in const [Size(1440, 900), Size(900, 600)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      final bubbles = find.byKey(const Key('user_message_bubble'));
      expect(bubbles, findsNWidgets(2));
      final short = tester.getRect(bubbles.first);
      final long = tester.getRect(bubbles.last);
      final available = tester.getSize(find.byType(MessageBubble).last).width;
      final ratio = available < 680 ? 0.86 : 0.78;
      expect(short.width, lessThan(long.width));
      expect(long.width, lessThanOrEqualTo(available * ratio + 0.01));
      expect(short.right, closeTo(long.right, 0.01));
      expect(tester.takeException(), isNull);
    }
  });
}

void _registerConversationActionTests() {
  testWidgets('引用回复追加到现有草稿且不发送', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({
        'id': 'sess-quote',
        'title': '引用测试',
        'status': 'completed',
        'modelProvider': 'openai',
        'modelId': 'gpt-4o-mini',
      })
      ..messagesBySession['sess-quote'] = [
        {
          'id': 'reply',
          'role': 'assistant',
          'text': '第一行\n第二行',
          'createdAt': '2026-01-01T00:00:00Z',
          'stopReason': 'stop',
        },
      ];
    final container = await pumpWorkbench(tester, fake);
    container.read(sessionsProvider.notifier).selectSession('sess-quote');
    await container.read(chatProvider.notifier).loadSession('sess-quote');
    await tester.pumpAndSettle();
    final composer = find.byType(TextField).last;
    await tester.enterText(composer, '我的补充');
    await tester.tap(find.byTooltip('引用到草稿'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(composer).controller?.text,
      '我的补充\n\n> 第一行\n> 第二行',
    );
    expect(fake.messageCount, 0);
  });

  testWidgets('检视器默认收起并可展开切换，审批卡片支持允许决策', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({
        'id': 'sess-ws',
        'title': '工作区任务',
        'workspaceId': 'ws-1',
        'status': 'waiting_approval',
        'archived': false,
        'modelProvider': 'openai',
        'modelId': 'gpt-4o-mini',
        'thinkingLevel': 'medium',
        'workspaceMissing': false,
        'createdAt': '2026-01-01T00:00:00Z',
        'updatedAt': '2026-01-01T00:00:00Z',
      });
    final container = await pumpWorkbench(
      tester,
      fake,
      overrides: [
        timelineScrollCommandProvider.overrideWith(
          _SpyTimelineScrollNotifier.new,
        ),
      ],
    );
    container.read(sessionsProvider.notifier).selectSession('sess-ws');
    await tester.pumpAndSettle();

    expect(find.text('变更'), findsNothing);
    await tester.tap(find.byTooltip('切换检视器'));
    await tester.pumpAndSettle();
    expect(find.text('变更'), findsOneWidget);
    expect(find.text('文件'), findsOneWidget);
    expect(find.text('上下文'), findsOneWidget);

    container.read(runtimeControllerProvider.notifier).emitEventForTest({
      'type': 'approval.requested',
      'sessionId': 'sess-ws',
      'approval': {
        'approvalId': 'appr-1',
        'sessionId': 'sess-ws',
        'toolCallId': 'call-1',
        'toolName': 'write',
        'input': {'path': 'a.txt', 'content': 'hi'},
        'summary': '写入文件 a.txt',
      },
    });
    await tester.pumpAndSettle();

    expect(find.text('工具审批 · write'), findsOneWidget);
    await tester.tap(find.text('允许'));
    await tester.pumpAndSettle();
    expect(fake.approvalCount, 1);
    expect(fake.lastApprovalDecision, 'allow');
    final scroll = container.read(timelineScrollCommandProvider.notifier);
    expect((scroll as _SpyTimelineScrollNotifier).sessions, ['sess-ws']);
  });
}

void _registerScrollControlsTest() {
  testWidgets('向上滚动离开底部时渐变层出现，回到底部后消失', (tester) async {
    final longText = List.generate(
      40,
      (i) => '第 $i 行测试内容，用于制造足够长的滚动区域。',
    ).join('\n');
    final fake = FakeRuntimeState()
      ..sessions.add({
        'id': 'sess-long',
        'title': '长会话',
        'workspaceId': 'ws-1',
        'status': 'completed',
        'archived': false,
        'modelProvider': 'openai',
        'modelId': 'gpt-4o-mini',
        'thinkingLevel': 'medium',
        'workspaceMissing': false,
        'createdAt': '2026-01-01T00:00:00Z',
        'updatedAt': '2026-01-01T00:00:00Z',
      })
      ..messagesBySession['sess-long'] = [
        {
          'id': 'm1',
          'role': 'user',
          'text': longText,
          'createdAt': '2026-01-01T00:00:00Z',
        },
        {
          'id': 'm2',
          'role': 'assistant',
          'text': longText,
          'createdAt': '2026-01-01T00:00:00Z',
        },
      ];
    final container = await pumpWorkbench(tester, fake);
    container.read(sessionsProvider.notifier).selectSession('sess-long');
    await container.read(chatProvider.notifier).loadSession('sess-long');
    await tester.pumpAndSettle();

    final composer = find.byType(ComposerSurface);
    final dock = find.byKey(const Key('conversation_composer_dock'));
    expect(tester.getCenter(composer).dx, tester.getCenter(dock).dx);

    final fade = find.byKey(const Key('timeline_fade_gradient'));
    expect(fade, findsOneWidget);
    expect(tester.widget<AnimatedOpacity>(fade).opacity, 0.0);
    expect(container.read(timelineAwayFromBottomProvider), false);

    final scrollController = _timelineScrollController(tester);
    expect(scrollController.position.maxScrollExtent, greaterThan(120));

    scrollController.jumpTo(0);
    await tester.pumpAndSettle();
    expect(container.read(timelineAwayFromBottomProvider), true);
    expect(tester.widget<AnimatedOpacity>(fade).opacity, 1.0);

    final scroll = container.read(timelineScrollCommandProvider.notifier);
    scroll.trigger('another-session');
    await tester.pumpAndSettle();
    expect(container.read(timelineAwayFromBottomProvider), true);

    final button = find.byKey(const Key('timeline_back_to_bottom'));
    expect(tester.getSize(button), const Size.square(34));
    expect(
      tester
              .getTopLeft(find.byKey(const Key('conversation_composer_dock')))
              .dy -
          tester.getBottomLeft(button).dy,
      inInclusiveRange(0, 12),
    );
    final send = find.byKey(const Key('composer_primary_action'));
    expect(tester.getSize(send), const Size.square(32));
    final sendBefore = tester.getBottomRight(send);
    await tester.enterText(find.byType(TextField).last, '第一行\n第二行\n第三行\n第四行');
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(send), sendBefore);
    expect(scrollController.offset, 0);
    expect(
      tester
              .getTopLeft(find.byKey(const Key('conversation_composer_dock')))
              .dy -
          tester.getBottomLeft(button).dy,
      inInclusiveRange(0, 12),
    );
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(container.read(timelineAwayFromBottomProvider), false);
    expect(tester.widget<AnimatedOpacity>(fade).opacity, 0.0);
    expect(button, findsNothing);

    tester.view.physicalSize = const Size(850, 800);
    await tester.pumpAndSettle();
    expect(tester.getSize(composer).width, lessThan(680));
    expect(tester.getCenter(composer).dx, tester.getCenter(dock).dx);
    expect(send.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

void _registerContinueAndFollowTest() {
  testWidgets('恢复短会话后续聊，正文增长超出视口时仍跟随最新回复', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.addAll([
        {'id': 'resume', 'title': '继续会话', 'status': 'completed'},
        {'id': 'other', 'title': '另一会话', 'status': 'completed'},
      ])
      ..messagesBySession['resume'] = [
        {'id': 'u1', 'role': 'user', 'text': '检查工作区'},
        {'id': 'a1', 'role': 'assistant', 'text': '已完成检查。'},
      ]
      ..messagesBySession['other'] = [
        {'id': 'other-u1', 'role': 'user', 'text': '其他任务'},
      ];
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(900, 600),
    );
    final sessions = container.read(sessionsProvider.notifier);
    final chat = container.read(chatProvider.notifier);
    sessions.selectSession('resume');
    await chat.loadSession('resume');
    await tester.pumpAndSettle();
    sessions.selectSession('other');
    await chat.loadSession('other');
    await tester.pumpAndSettle();
    sessions.selectSession('resume');
    await tester.pumpAndSettle();
    expect(_timelineScrollController(tester).position.maxScrollExtent, 0);
    await tester.enterText(find.byType(TextField).last, '后续问题');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(fake.messageCount, 1);

    final runtime = container.read(runtimeControllerProvider.notifier);
    for (final message in [
      {'id': 'u2', 'role': 'user', 'text': '后续问题'},
      {'id': 'a2', 'role': 'assistant', 'text': ''},
    ]) {
      runtime.emitEventForTest({
        'type': 'message.start',
        'sessionId': 'resume',
        'message': message,
      });
      await tester.pump();
    }
    for (var i = 0; i < 8; i++) {
      runtime.emitEventForTest({
        'type': 'message.delta',
        'sessionId': 'resume',
        'messageId': 'a2',
        'kind': 'text',
        'delta': '第 $i 段续聊结果。\n\n',
      });
      await tester.pump(const Duration(milliseconds: 16));
    }
    final position = _timelineScrollController(tester).position;
    final intermediate = <double>{};
    for (var frame = 0; frame < 24; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (position.pixels > 0 && position.extentAfter > 1) {
        intermediate.add(position.pixels);
      }
    }
    expect(intermediate.length, greaterThanOrEqualTo(3));
    await tester.pumpAndSettle();
    expect(position.maxScrollExtent, greaterThan(36));
    expect(position.pixels, closeTo(position.maxScrollExtent, 2));
    expect(container.read(timelineAwayFromBottomProvider), isFalse);
    expect(container.read(timelineNewContentProvider), isFalse);
    expect(
      container.read(chatProvider).forSession('resume').messages.last.text,
      contains('第 7 段续聊结果。'),
    );
    expect(tester.takeException(), isNull);
  });
}

void _registerSubmitWhileReadingTest() {
  testWidgets('向上阅读时主动提交回到最新位置', (tester) async {
    final longText = List.generate(
      40,
      (i) => '第 $i 行测试内容，用于制造足够长的滚动区域。',
    ).join('\n');
    final fake = FakeRuntimeState()
      ..sessions.add({
        'id': 'sess-latest',
        'title': '回到最新',
        'workspaceId': 'ws-1',
        'status': 'completed',
        'archived': false,
        'modelProvider': 'openai',
        'modelId': 'gpt-4o-mini',
        'thinkingLevel': 'medium',
        'workspaceMissing': false,
        'createdAt': '2026-01-01T00:00:00Z',
        'updatedAt': '2026-01-01T00:00:00Z',
      })
      ..messagesBySession['sess-latest'] = [
        {
          'id': 'm1',
          'role': 'user',
          'text': longText,
          'createdAt': '2026-01-01T00:00:00Z',
        },
        {
          'id': 'm2',
          'role': 'assistant',
          'text': longText,
          'createdAt': '2026-01-01T00:00:00Z',
        },
      ];
    final container = await pumpWorkbench(tester, fake);
    container.read(sessionsProvider.notifier).selectSession('sess-latest');
    await container.read(chatProvider.notifier).loadSession('sess-latest');
    await tester.pumpAndSettle();
    final scrollController = _timelineScrollController(tester);

    scrollController.jumpTo(0);
    await tester.pumpAndSettle();
    expect(container.read(timelineAwayFromBottomProvider), true);

    final composerField = find.byType(TextField).last;
    await tester.enterText(composerField, '继续执行');
    expect(container.read(sessionsProvider).searchQuery, isEmpty);
    expect(container.read(sessionsProvider).selectedSessionId, 'sess-latest');
    expect(tester.widget<TextField>(composerField).controller?.text, '继续执行');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(fake.messageCount, 1);
    expect(container.read(timelineAwayFromBottomProvider), false);
    expect(
      scrollController.offset,
      greaterThan(scrollController.position.maxScrollExtent - 2),
    );
  });
}
