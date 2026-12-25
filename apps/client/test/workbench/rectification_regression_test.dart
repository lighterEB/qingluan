import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/chat/approval_request_card.dart';
import 'package:qingluan/features/chat/chat_detail_merge.dart';
import 'package:qingluan/features/chat/chat_event_reducer.dart';
import 'package:qingluan/features/chat/chat_models.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/inspector/changes_tab.dart';
import 'package:qingluan/features/session/session_provider.dart';

import 'workbench_test_support.dart';

class _GitFakeRuntime extends FakeRuntimeState {
  int gitStatusCalls = 0;
  final List<(String path, bool staged)> diffCalls = [];
  Map<String, dynamic> gitStatusPayload = {
    'isGitRepo': true,
    'branch': 'feat/rectify',
    'turnChanges': [
      {
        'path': 'lib/both.dart',
        'indexStatus': 'M',
        'workTreeStatus': 'M',
        'staged': true,
        'untracked': false,
      },
    ],
    'workspaceChanges': [
      {
        'path': 'README.md',
        'indexStatus': ' ',
        'workTreeStatus': 'M',
        'staged': false,
        'untracked': false,
      },
    ],
  };
  Map<String, String> diffsByKey = {
    'lib/both.dart|true': '@@ -1 +1 @@\n-old staged\n+new staged\n',
    'lib/both.dart|false': '@@ -1 +1 @@\n-old worktree\n+new worktree\n',
    'README.md|false': '@@ -1 +1 @@\n-old readme\n+new readme\n',
  };
  String? lastApprovalReason;

  @override
  MockClient buildClient() {
    final fallback = super.buildClient();
    return MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'POST' &&
          RegExp(r'^/api/sessions/[^/]+/approvals/[^/]+$').hasMatch(path)) {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        approvalCount += 1;
        lastApprovalDecision = body['decision'] as String?;
        lastApprovalReason = body['reason'] as String?;
        return http.Response(
          jsonEncode({'ok': true}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (path == '/api/workspaces/ws-1/git/status') {
        gitStatusCalls += 1;
        return http.Response(
          jsonEncode({'status': gitStatusPayload}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (path == '/api/workspaces/ws-1/git/diff') {
        final file = request.url.queryParameters['path'] ?? '';
        final staged = request.url.queryParameters['staged'] == 'true';
        diffCalls.add((file, staged));
        final body = diffsByKey['$file|$staged'] ?? '';
        return http.Response(
          jsonEncode({
            'diff': {
              'path': file,
              'diff': body,
              'additions': body.isEmpty ? 0 : 1,
              'deletions': body.isEmpty ? 0 : 1,
              'truncated': false,
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      final forwarded = http.Request(request.method, request.url)
        ..headers.addAll(request.headers)
        ..bodyBytes = request.bodyBytes;
      return http.Response.fromStream(await fallback.send(forwarded));
    });
  }
}

Map<String, dynamic> _session({
  required String id,
  String title = '整改会话',
  String? workspaceId = 'ws-1',
  String cwd = '/tmp/demo-repo',
  String status = 'stopped',
  String? approvalPolicy = 'always',
}) => {
  'id': id,
  'title': title,
  'workspaceId': workspaceId,
  'cwd': cwd,
  'status': status,
  'archived': false,
  'modelProvider': 'openai',
  'modelId': 'gpt-4o-mini',
  'thinkingLevel': 'medium',
  'workspaceMissing': false,
  'approvalPolicy': approvalPolicy,
  'createdAt': '2026-01-01T00:00:00Z',
  'updatedAt': '2026-01-01T00:00:00Z',
};

void main() {
  testWidgets('主动停止按 stopReason 显示中性提示并可展开诊断，不把停止显示为错误', (tester) async {
    final fake = _GitFakeRuntime()
      ..sessions.add(_session(id: 's-stop', status: 'stopped'))
      ..messagesBySession['s-stop'] = [
        {
          'id': 'u1',
          'role': 'user',
          'text': '执行耗时任务',
          'timestamp': '2026-01-01T00:00:01Z',
        },
        {
          'id': 'a1',
          'role': 'assistant',
          'text': '已生成的半截正文',
          'stopReason': 'aborted',
          'errorMessage': 'upstream transport closed with code 499',
          'toolCalls': [
            {
              'id': 'tc-1',
              'name': 'bash',
              'input': {'command': 'sleep 30'},
              'status': 'cancelled',
              'output': '',
              'isError': false,
            },
          ],
          'timestamp': '2026-01-01T00:00:02Z',
        },
      ];

    final container = await pumpWorkbench(tester, fake);
    container.read(sessionsProvider.notifier).selectSession('s-stop');
    await container.read(chatProvider.notifier).loadSession('s-stop');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('message_stopped_banner')), findsOneWidget);
    expect(find.byKey(const Key('message_error_banner')), findsNothing);
    expect(find.text('已停止生成'), findsOneWidget);
    expect(find.textContaining('已生成的半截正文', findRichText: true), findsOneWidget);
    expect(find.text('已取消'), findsNothing);
    await tester.tap(find.byKey(const Key('assistant_turn_toggle')));
    await tester.pumpAndSettle();
    expect(find.text('已取消'), findsOneWidget);
    expect(find.text('upstream transport closed with code 499'), findsNothing);

    await tester.tap(find.text('诊断信息'));
    await tester.pumpAndSettle();
    expect(
      find.text('upstream transport closed with code 499'),
      findsOneWidget,
    );

    await tester.tap(find.text('收起诊断信息'));
    await tester.pumpAndSettle();
    expect(find.text('upstream transport closed with code 499'), findsNothing);
  });

  testWidgets('真实执行失败仍显示错误横幅', (tester) async {
    final fake = _GitFakeRuntime()
      ..sessions.add(_session(id: 's-err', status: 'failed'))
      ..messagesBySession['s-err'] = [
        {
          'id': 'a1',
          'role': 'assistant',
          'text': '',
          'stopReason': 'error',
          'errorMessage': 'API 鉴权失败（401）',
          'timestamp': '2026-01-01T00:00:02Z',
        },
      ];

    final container = await pumpWorkbench(tester, fake);
    container.read(sessionsProvider.notifier).selectSession('s-err');
    await container.read(chatProvider.notifier).loadSession('s-err');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('message_error_banner')), findsOneWidget);
    expect(find.byKey(const Key('message_stopped_banner')), findsNothing);
    expect(find.text('API 鉴权失败（401）'), findsOneWidget);
  });

  test('事件归约与详情合并保留工具拒绝与取消终态，并支持审批等待态', () {
    var state = const SessionChatState(
      messages: [
        TimelineMessageItem(
          id: 'a1',
          role: 'assistant',
          text: '',
          timestamp: '2026-01-01T00:00:00Z',
          toolCalls: [
            ToolCallItem(
              id: 'c1',
              name: 'bash',
              input: {'command': 'rm -rf /tmp/x'},
              status: 'running',
            ),
          ],
        ),
      ],
    );

    state = reduceChatSessionEvent(state, {
      'type': 'approval.requested',
      'sessionId': 's1',
      'approval': {
        'approvalId': 'ap-1',
        'sessionId': 's1',
        'toolCallId': 'c1',
        'toolName': 'bash',
        'input': {'command': 'rm -rf /tmp/x'},
        'summary': '删除临时目录',
        'cwd': '/tmp/demo-repo',
        'approvalPolicy': 'always',
      },
    });
    expect(state.messages.single.toolCalls.single.status, 'pending_approval');

    state = reduceChatSessionEvent(state, {
      'type': 'approval.resolved',
      'sessionId': 's1',
      'approvalId': 'ap-1',
      'toolCallId': 'c1',
      'decision': 'deny',
    });
    expect(state.messages.single.toolCalls.single.status, 'denied');

    state = reduceChatSessionEvent(state, {
      'type': 'tool.end',
      'sessionId': 's1',
      'toolCallId': 'c1',
      'toolName': 'bash',
      'output': '用户拒绝执行该工具',
      'isError': true,
    });
    final tc = state.messages.single.toolCalls.single;
    expect(tc.status, 'denied');
    expect(tc.output, '用户拒绝执行该工具');

    final merged = mergeBusyTimelineMessages(const [
      TimelineMessageItem(
        id: 'a1',
        role: 'assistant',
        text: '',
        timestamp: '2026-01-01T00:00:00Z',
        toolCalls: [
          ToolCallItem(
            id: 'c1',
            name: 'bash',
            input: {'command': 'rm -rf /tmp/x'},
            status: 'failed',
            output: '用户拒绝执行该工具',
            isError: true,
          ),
        ],
      ),
    ], state.messages);
    expect(merged.single.toolCalls.single.status, 'denied');
  });

  testWidgets('审批卡片展示真实目录、权限边界、可复制 Shell 命令、完整参数并支持拒绝原因与停止', (tester) async {
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    final fake = _GitFakeRuntime()
      ..sessions.add(_session(id: 's-ap', status: 'waiting_approval'))
      ..messagesBySession['s-ap'] = [
        {
          'id': 'a1',
          'role': 'assistant',
          'text': '准备运行测试',
          'timestamp': '2026-01-01T00:00:01Z',
        },
      ];

    final container = await pumpWorkbench(tester, fake);
    container.read(sessionsProvider.notifier).selectSession('s-ap');
    await tester.pumpAndSettle();

    container.read(runtimeControllerProvider.notifier).emitEventForTest({
      'type': 'approval.requested',
      'sessionId': 's-ap',
      'approval': {
        'approvalId': 'ap-bash',
        'sessionId': 's-ap',
        'toolCallId': 'tc-bash',
        'toolName': 'bash',
        'input': {'command': 'npm test -- --grep=git', 'timeout': 30},
        'summary': '执行 Git 测试',
        'isHighRisk': true,
        'cwd': '/tmp/real-workspace',
        'approvalPolicy': 'high_risk',
      },
    });
    await tester.pumpAndSettle();

    final card = find.byType(ApprovalRequestCard);
    expect(card, findsOneWidget);
    expect(find.text('工具审批 · bash'), findsOneWidget);
    expect(find.textContaining('/tmp/real-workspace'), findsOneWidget);
    expect(find.textContaining('工具以当前应用进程权限运行，审批不等同于操作系统沙箱。'), findsOneWidget);
    expect(find.textContaining('当前策略：自动审批（该操作触发确认）。'), findsOneWidget);

    await tester.tap(find.byTooltip('复制命令'));
    await tester.pump();
    expect(clipboard, 'npm test -- --grep=git');

    await tester.tap(find.byKey(const Key('approval_toggle_full_params')));
    await tester.pumpAndSettle();
    expect(find.textContaining('"timeout": 30'), findsOneWidget);

    final reasonField = find.descendant(
      of: card,
      matching: find.byType(TextField),
    );
    await tester.enterText(reasonField, '先只检查 status');
    await tester.tap(
      find.descendant(
        of: card,
        matching: find.widgetWithText(OutlinedButton, '拒绝'),
      ),
    );
    await tester.pumpAndSettle();
    expect(fake.approvalCount, 1);
    expect(fake.lastApprovalDecision, 'deny');
    expect(fake.lastApprovalReason, '先只检查 status');

    await tester.tap(find.descendant(of: card, matching: find.text('停止任务')));
    await tester.pumpAndSettle();
    expect(fake.stopCount, 1);
  });

  testWidgets('顶栏展示真实工作区/Git 分支/变更入口，非 Git 隐藏，窄窗收缩且不溢出', (tester) async {
    final fake = _GitFakeRuntime()
      ..sessions.addAll([
        _session(id: 's-git', title: '仓库会话', status: 'completed'),
        _session(
          id: 's-free',
          title: '自由会话',
          workspaceId: null,
          cwd: '/tmp',
          status: 'completed',
        ),
      ]);

    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(1280, 800),
    );
    container.read(sessionsProvider.notifier).selectSession('s-git');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('topbar_workspace_meta')), findsOneWidget);
    expect(find.byKey(const Key('topbar_git_branch')), findsOneWidget);
    expect(find.text('feat/rectify'), findsOneWidget);
    expect(find.byKey(const Key('topbar_changes_button')), findsOneWidget);
    expect(find.text('变更 2'), findsOneWidget);
    final initialGitCalls = fake.gitStatusCalls;
    expect(initialGitCalls, 1);

    // context.updated 在变更页签/关闭状态下不触发多余 git/status 请求
    container.read(runtimeControllerProvider.notifier).emitEventForTest({
      'type': 'context.updated',
      'sessionId': 's-git',
    });
    await tester.pumpAndSettle();
    expect(fake.gitStatusCalls, initialGitCalls);

    // 最小桌面窗 900×600：顶栏隐藏分支，保留工作区与变更按钮，无布局溢出
    tester.view.physicalSize = const Size(900, 600);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('topbar_git_branch')), findsNothing);
    expect(find.byKey(const Key('topbar_workspace_meta')), findsOneWidget);
    expect(find.byKey(const Key('topbar_changes_button')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 更窄窗口 760×680：继续按重要性收缩且无溢出
    tester.view.physicalSize = const Size(760, 680);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('topbar_git_branch')), findsNothing);
    expect(tester.takeException(), isNull);

    // 恢复宽窗并切换为非 Git 仓库
    tester.view.physicalSize = const Size(1280, 800);
    fake.gitStatusPayload = {
      'isGitRepo': false,
      'turnChanges': [],
      'workspaceChanges': [],
    };
    container.read(sessionsProvider.notifier).selectSession('s-free');
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('topbar_workspace_meta'))).data,
      '自由对话',
    );
    expect(find.byKey(const Key('topbar_git_branch')), findsNothing);
    expect(find.byKey(const Key('topbar_changes_button')), findsNothing);

    container.read(sessionsProvider.notifier).selectSession('s-git');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('topbar_git_branch')), findsNothing);
    expect(find.byKey(const Key('topbar_changes_button')), findsNothing);
  });

  testWidgets('Git 检视器区分暂存区/工作区变更、高亮选中态，并在刷新后清除失效 Diff', (tester) async {
    final fake = _GitFakeRuntime()
      ..sessions.add(_session(id: 's-diff', status: 'completed'));

    final container = await pumpWorkbench(tester, fake);
    container.read(sessionsProvider.notifier).selectSession('s-diff');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('topbar_changes_button')));
    await tester.pumpAndSettle();
    expect(find.byType(ChangesTab), findsOneWidget);

    final stagedTile = find.byKey(const ValueKey(('lib/both.dart', true)));
    final worktreeTile = find.byKey(const ValueKey(('lib/both.dart', false)));
    expect(stagedTile, findsOneWidget);
    expect(worktreeTile, findsOneWidget);

    await tester.tap(stagedTile);
    await tester.pumpAndSettle();
    expect(tester.widget<ListTile>(stagedTile).selected, isTrue);
    expect(tester.widget<ListTile>(worktreeTile).selected, isFalse);
    expect(find.text('+new staged'), findsOneWidget);

    await tester.tap(worktreeTile);
    await tester.pumpAndSettle();
    expect(tester.widget<ListTile>(worktreeTile).selected, isTrue);
    expect(tester.widget<ListTile>(stagedTile).selected, isFalse);
    expect(find.text('+new worktree'), findsOneWidget);
    expect(fake.diffCalls, [('lib/both.dart', true), ('lib/both.dart', false)]);

    // 刷新后该工作区变更已还原 -> 失效 Diff 必须被清除
    fake.gitStatusPayload = {
      'isGitRepo': true,
      'branch': 'feat/rectify',
      'turnChanges': [
        {
          'path': 'lib/both.dart',
          'indexStatus': 'M',
          'workTreeStatus': ' ',
          'staged': true,
          'untracked': false,
        },
      ],
      'workspaceChanges': [],
    };
    await tester.tap(find.byTooltip('刷新 Git 状态'));
    await tester.pumpAndSettle();
    expect(worktreeTile, findsNothing);
    expect(find.byKey(const Key('git_diff_viewer')), findsNothing);
    expect(find.text('+new worktree'), findsNothing);
  });
}
