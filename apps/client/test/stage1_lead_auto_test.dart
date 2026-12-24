import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/session/session_provider.dart';

import 'workbench/workbench_test_support.dart';

void main() {
  testWidgets('输入区权限菜单支持主代理自动审批，设置页展示白名单与红线', (tester) async {
    final fake = FakeRuntimeState();
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(1280, 800),
    );

    await tester.tap(find.byKey(const Key('composer_permission_menu')));
    await tester.pumpAndSettle();
    expect(find.text('主代理自动审批'), findsOneWidget);

    await tester.tap(find.text('主代理自动审批'));
    await tester.pumpAndSettle();
    expect(container.read(sessionsProvider).draft.approvalPolicy, 'lead_auto');

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('权限与安全'));
    await tester.pumpAndSettle();

    expect(find.text('主代理自动审批'), findsOneWidget);
    await tester.tap(find.text('主代理自动审批'));
    await tester.pumpAndSettle();

    expect(find.text('自动审批白名单'), findsOneWidget);
    expect(find.text('git status'), findsOneWidget);
    expect(find.text('强制推送 Git 分支'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tool.auto_approved 显示自动放行标记，审批卡片按红线控制白名单按钮', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({
        'id': 's-auto',
        'title': '自动审批会话',
        'workspaceId': 'ws-1',
        'status': 'running',
        'approvalPolicy': 'lead_auto',
      })
      ..messagesBySession['s-auto'] = [
        {
          'id': 'u1',
          'role': 'user',
          'text': '检查仓库',
          'timestamp': '2026-12-16T00:00:00Z',
        },
        {
          'id': 'a1',
          'role': 'assistant',
          'text': '',
          'timestamp': '2026-12-16T00:00:01Z',
          'toolCalls': [
            {
              'id': 'tc-auto',
              'name': 'bash',
              'input': {'command': 'git status'},
              'status': 'running',
            },
          ],
        },
      ];
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(1280, 800),
    );
    container.read(sessionsProvider.notifier).selectSession('s-auto');
    await container.read(chatProvider.notifier).loadSession('s-auto');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final runtime = container.read(runtimeControllerProvider.notifier);
    runtime.emitEventForTest({
      'type': 'tool.auto_approved',
      'sessionId': 's-auto',
      'toolCallId': 'tc-auto',
      'toolName': 'bash',
      'reason': '命中命令白名单：git status',
      'rulePattern': 'git status',
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('git status'), findsNothing);
    expect(find.text('自动放行'), findsNothing);
    final toggle = find.byKey(const Key('assistant_turn_toggle'));
    await tester.tap(toggle);
    await tester.pump();
    expect(find.text('自动放行'), findsOneWidget);
    expect(find.text('git status'), findsOneWidget);
    await tester.tap(toggle);
    await tester.pump();
    expect(find.text('git status'), findsNothing);

    runtime.emitEventForTest({
      'type': 'approval.requested',
      'approval': {
        'approvalId': 'ap-normal',
        'sessionId': 's-auto',
        'toolCallId': 'tc-2',
        'toolName': 'bash',
        'input': {'command': 'uname -a'},
        'summary': '执行命令：uname -a',
        'isHighRisk': true,
        'isRedline': false,
        'suggestedWhitelistPattern': 'uname',
        'suggestedWhitelistKind': 'command_prefix',
        'approvalPolicy': 'lead_auto',
        'createdAt': '2026-12-16T00:00:02Z',
      },
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('允许并加入白名单'), findsOneWidget);
    await tester.tap(find.text('允许并加入白名单'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(fake.lastApprovalDecision, 'allow');
    expect(fake.lastApprovalAddToWhitelist, isTrue);

    runtime.emitEventForTest({
      'type': 'approval.resolved',
      'sessionId': 's-auto',
      'approvalId': 'ap-normal',
      'toolCallId': 'tc-2',
      'decision': 'allow',
    });
    runtime.emitEventForTest({
      'type': 'approval.requested',
      'approval': {
        'approvalId': 'ap-redline',
        'sessionId': 's-auto',
        'toolCallId': 'tc-3',
        'toolName': 'bash',
        'input': {'command': 'git push --force origin main'},
        'summary': '执行命令：git push --force origin main',
        'isHighRisk': true,
        'isRedline': true,
        'approvalPolicy': 'lead_auto',
        'createdAt': '2026-12-16T00:00:03Z',
      },
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('高危红线'), findsOneWidget);
    expect(find.text('允许并加入白名单'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
