import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/chat/timeline_scroll_state.dart';
import 'package:qingluan/features/session/session_provider.dart';

import 'workbench_test_support.dart';

void main() {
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
    final container = await pumpWorkbench(tester, fake);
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

    expect(find.textContaining('需要工具执行审批'), findsOneWidget);
    await tester.tap(find.text('允许'));
    await tester.pumpAndSettle();
    expect(fake.approvalCount, 1);
    expect(fake.lastApprovalDecision, 'allow');
  });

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

    final fade = find.byKey(const Key('timeline_fade_gradient'));
    expect(fade, findsOneWidget);
    expect(tester.widget<AnimatedOpacity>(fade).opacity, 0.0);
    expect(container.read(timelineAwayFromBottomProvider), false);

    final listViews = find.byType(ListView);
    ScrollController? scrollController;
    for (var i = 0; i < listViews.evaluate().length; i++) {
      final controller = tester.widget<ListView>(listViews.at(i)).controller;
      if (controller != null) {
        scrollController = controller;
        break;
      }
    }
    expect(scrollController, isNotNull);
    expect(scrollController!.position.maxScrollExtent, greaterThan(120));

    scrollController.jumpTo(0);
    await tester.pumpAndSettle();
    expect(container.read(timelineAwayFromBottomProvider), true);
    expect(tester.widget<AnimatedOpacity>(fade).opacity, 1.0);

    scrollController.jumpTo(scrollController.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(container.read(timelineAwayFromBottomProvider), false);
    expect(tester.widget<AnimatedOpacity>(fade).opacity, 0.0);
  });
}
