import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/app.dart';
import 'package:qingluan/core/runtime/runtime_api_client.dart';
import 'package:qingluan/core/runtime/runtime_models.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/session/session_models.dart';
import 'package:qingluan/features/session/session_provider.dart';

class _FakeRuntimeState {
  int submitCount = 0;
  int messageCount = 0;
  int stopCount = 0;
  int approvalCount = 0;
  String? lastApprovalDecision;
  String approvalPolicy = 'always';
  int sessionPolicyPatchCount = 0;
  String? lastSessionPolicy;
  Map<String, dynamic>? lastSubmitBody;
  Map<String, dynamic>? lastMessageBody;
  bool hasModels = true;
  final List<Map<String, dynamic>> sessions = [];
  final Map<String, List<Map<String, dynamic>>> messagesBySession = {};
  final List<Map<String, dynamic>> workspaces = [
    {
      'id': 'ws-1',
      'name': 'demo-repo',
      'path': '/tmp/demo-repo',
      'exists': true,
      'createdAt': '2026-01-01T00:00:00Z',
    },
  ];

  MockClient buildClient() {
    return MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'PATCH') {
        return _handlePatch(path, request.body);
      }
      if (request.method == 'POST') return _handlePost(path, request.body);
      return _handleGet(path);
    });
  }

  http.Response _handleGet(String path) {
    if (path == '/api/health') return _jsonResponse({'ok': true});
    if (path == '/api/workspaces') {
      return _jsonResponse({'workspaces': workspaces});
    }
    if (path == '/api/sessions') return _jsonResponse({'sessions': sessions});
    if (path == '/api/providers') return _providersResponse();
    if (path == '/api/models') return _modelsResponse();
    if (path == '/api/settings') {
      return _jsonResponse({
        'settings': {
          'defaultModel': {'mode': 'auto'},
          'defaultThinkingLevel': 'medium',
          'approvalPolicy': approvalPolicy,
        },
      });
    }
    if (path == '/api/diagnostics') {
      return _jsonResponse({
        'diagnostics': {
          'connected': true,
          'runMode': 'local',
          'activeTasks': 0,
          'availableModels': hasModels ? 1 : 0,
          'appVersion': '1.0.0-dev',
          'piVersion': '1.6.1',
          'pid': 100,
        },
      });
    }
    return _handleInspectorOrSessionGet(path);
  }

  http.Response _handleInspectorOrSessionGet(String path) {
    final detailMatch = RegExp(r'^/api/sessions/([^/]+)$').firstMatch(path);
    if (detailMatch != null) {
      final id = detailMatch.group(1)!;
      final session = sessions.firstWhere((s) => s['id'] == id);
      return _jsonResponse({
        'session': session,
        'messages': messagesBySession[id] ?? const [],
        'pendingApprovals': const [],
      });
    }
    if (path.endsWith('/git/status')) {
      return _jsonResponse({
        'status': {'isRepo': true, 'turnChanges': [], 'workspaceChanges': []},
      });
    }
    if (path.endsWith('/files')) {
      return _jsonResponse({'entries': [], 'truncated': false});
    }
    if (path.endsWith('/context')) {
      return _jsonResponse({
        'context': {
          'sessionId': 'sess-ws',
          'contextUsage': null,
          'stats': {
            'userMessages': 0,
            'assistantMessages': 0,
            'totalTokens': 0,
            'inputTokens': 0,
            'outputTokens': 0,
            'cost': 0,
          },
          'availableTools': [
            {'name': 'write', 'description': '写入文件'},
          ],
          'contextFiles': [],
        },
      });
    }
    return _jsonResponse({});
  }

  http.Response _handlePost(String path, String rawBody) {
    if (path == '/api/sessions/submit') {
      submitCount += 1;
      final body = jsonDecode(rawBody) as Map<String, dynamic>;
      lastSubmitBody = body;
      final session = {
        'id': 'sess-$submitCount',
        'title': (body['text'] as String).trim(),
        'workspaceId': body['workspaceId'],
        'status': 'idle',
        'archived': false,
        'modelProvider': 'openai',
        'modelId': 'gpt-4o-mini',
        'thinkingLevel': 'medium',
        'approvalPolicy': body['approvalPolicy'] ?? approvalPolicy,
        'workspaceMissing': false,
        'createdAt': '2026-01-01T00:00:00Z',
        'updatedAt': '2026-01-01T00:00:00Z',
      };
      sessions.add(session);
      messagesBySession[session['id'] as String] = [
        {
          'id': 'm-1',
          'role': 'user',
          'text': body['text'],
          'createdAt': '2026-01-01T00:00:00Z',
        },
      ];
      return _jsonResponse({
        'session': session,
        'messages': messagesBySession[session['id']],
        'pendingApprovals': [],
      });
    }
    final msgMatch = RegExp(r'^/api/sessions/([^/]+)/messages$')
        .firstMatch(path);
    if (msgMatch != null) {
      messageCount += 1;
      lastMessageBody = jsonDecode(rawBody) as Map<String, dynamic>;
      return _jsonResponse({'accepted': true, 'sessionId': msgMatch.group(1)});
    }
    if (RegExp(r'^/api/sessions/([^/]+)/stop$').hasMatch(path)) {
      stopCount += 1;
      return _jsonResponse({'stopped': true});
    }
    if (RegExp(r'^/api/sessions/([^/]+)/approvals/([^/]+)$').hasMatch(path)) {
      approvalCount += 1;
      final body = jsonDecode(rawBody) as Map<String, dynamic>;
      lastApprovalDecision = body['decision'] as String?;
      return _jsonResponse({'resolved': true});
    }
    return _jsonResponse({});
  }

  http.Response _handlePatch(String path, String rawBody) {
    final body = jsonDecode(rawBody) as Map<String, dynamic>;
    final match = RegExp(r'^/api/sessions/([^/]+)$').firstMatch(path);
    if (match != null && body['approvalPolicy'] is String) {
      sessionPolicyPatchCount += 1;
      lastSessionPolicy = body['approvalPolicy'] as String;
      final session = sessions.firstWhere(
        (item) => item['id'] == match.group(1),
      );
      session['approvalPolicy'] = lastSessionPolicy;
      return _jsonResponse({'session': session});
    }
    if (path == '/api/settings') {
      approvalPolicy = body['approvalPolicy'] as String? ?? approvalPolicy;
      return _jsonResponse({
        'settings': {
          'defaultModel': {'mode': 'auto'},
          'defaultThinkingLevel': 'medium',
          'approvalPolicy': approvalPolicy,
        },
      });
    }
    return _jsonResponse({});
  }

  http.Response _providersResponse() {
    return _jsonResponse({
      'providers': [
        {
          'id': 'openai',
          'name': 'OpenAI',
          'isCustom': false,
          'enabled': true,
          'api': 'openai-responses',
          'configured': hasModels,
          'authSource': hasModels ? 'api_key' : null,
          'modelCount': hasModels ? 1 : 0,
        },
      ],
    });
  }

  http.Response _modelsResponse() {
    return _jsonResponse({
      'models': hasModels
          ? [
              {
                'providerId': 'openai',
                'modelId': 'gpt-4o-mini',
                'name': 'GPT-4o mini',
                'api': 'openai-responses',
                'isCustom': false,
                'enabled': true,
                'available': true,
                'reasoning': true,
                'thinkingLevels': ['off', 'low', 'medium', 'high'],
                'contextWindow': 128000,
                'maxTokens': 16384,
              },
            ]
          : [],
    });
  }

  http.Response _jsonResponse(Map<String, dynamic> data) {
    return http.Response(
      jsonEncode(data),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}

const _endpoint = RuntimeEndpoint(
  host: '127.0.0.1',
  port: 4545,
  token: 'test-token',
  version: '1.0.0-dev',
  piVersion: '1.6.1',
  pid: 999,
);

Future<ProviderContainer> _pumpWorkbench(
  WidgetTester tester,
  _FakeRuntimeState fake, {
  Size size = const Size(1280, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final container = ProviderContainer(
    overrides: [
      runtimeAutoStartProvider.overrideWithValue(false),
      appearanceStorageProvider.overrideWithValue(MemoryAppearanceStorage()),
      runtimeApiProvider.overrideWith((ref) {
        final state = ref.watch(runtimeControllerProvider);
        if (!state.isConnected) return null;
        return RuntimeApiClient(_endpoint, client: fake.buildClient());
      }),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const QingluanApp()),
  );
  container
      .read(runtimeControllerProvider.notifier)
      .setExternalEndpointForTest(_endpoint);
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets(
    '1280x800 / 1440x900 / 1024x768 浅色与深色主题渲染无溢出异常',
    _testViewportMatrix,
  );
  testWidgets(
    '单一未发送草稿跨自由对话与工作区保留，无模型提示并支持设置往返保留状态',
    _testDraftAndSettingsRoundTrip,
  );
  testWidgets(
    'Enter 发送、Shift+Enter 换行、IME composing 不发送、运行中 Enter 不触发停止',
    _testKeyboardAndComposing,
  );
  testWidgets('检视器默认收起并可展开切换，审批卡片支持允许决策', _testInspectorAndApproval);
  testWidgets('权限菜单在自由对话与工作区草稿同步策略', _testComposerPermissions);
}

Future<void> _testComposerPermissions(WidgetTester tester) async {
  final fake = _FakeRuntimeState();
  final container = await _pumpWorkbench(tester, fake);

  expect(find.byTooltip('选择工具权限'), findsOneWidget);
  expect(find.text('每次询问'), findsOneWidget);
  await _selectComposerPolicy(tester, '仅高风险询问');
  expect(find.text('仅高风险询问'), findsOneWidget);

  await tester.enterText(find.byType(TextField).last, '需要读取文件');
  await tester.pump();
  await tester.tap(find.byTooltip('发送'));
  await tester.pumpAndSettle();
  expect(fake.lastSubmitBody?['approvalPolicy'], 'high_risk');
  expect(fake.sessions.single['approvalPolicy'], 'high_risk');

  await _selectComposerPolicy(tester, '禁用工具');
  expect(fake.sessionPolicyPatchCount, 1);
  expect(fake.lastSessionPolicy, 'disabled');
  expect(
    container.read(sessionsProvider).selectedSession?.approvalPolicy,
    'disabled',
  );
  await _selectComposerPolicy(tester, '每次询问');
  expect(fake.sessionPolicyPatchCount, 2);
  expect(fake.lastSessionPolicy, 'always');

  final sessions = container.read(sessionsProvider.notifier);
  sessions.updateDraftApprovalPolicy(null);
  sessions.startNewDraft(workspaceId: 'ws-1');
  await tester.pumpAndSettle();
  expect(find.byTooltip('选择工具权限'), findsOneWidget);
  expect(find.text('每次询问'), findsOneWidget);
}

Future<void> _selectComposerPolicy(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('选择工具权限'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

Future<void> _testViewportMatrix(WidgetTester tester) async {
  final fake = _FakeRuntimeState();
  final container = await _pumpWorkbench(
    tester,
    fake,
    size: const Size(1440, 900),
  );
  expect(find.text('选择工作区或直接开始自由对话'), findsOneWidget);
  expect(tester.takeException(), isNull);

  await container
      .read(appearanceProvider.notifier)
      .update(const AppearanceSettings(themeMode: ThemeMode.dark));
  for (final size in const [Size(1280, 800), Size(1024, 768)]) {
    tester.view.physicalSize = size;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }
}

Future<void> _testDraftAndSettingsRoundTrip(WidgetTester tester) async {
  final fake = _FakeRuntimeState()..hasModels = false;
  final container = await _pumpWorkbench(tester, fake);

  final field = find.byType(TextField).last;
  await tester.enterText(field, '保留中的草稿任务');
  await tester.pump();

  await tester.tap(find.widgetWithText(OutlinedButton, '新建对话'));
  await tester.pump();
  expect(container.read(sessionsProvider).draft.text, '保留中的草稿任务');
  expect(find.text('暂无可用模型，草稿已保留，配置模型服务商后可发送。'), findsOneWidget);

  await tester.tap(find.byTooltip('收起侧栏'));
  await tester.pumpAndSettle();
  expect(container.read(sessionsProvider).sidebarCollapsed, isTrue);

  await tester.tap(find.text('配置模型服务商'));
  await tester.pumpAndSettle();
  expect(find.text('返回对话'), findsOneWidget);
  expect(find.text('外观'), findsOneWidget);
  expect(find.text('模型服务商'), findsOneWidget);
  expect(find.text('模型'), findsOneWidget);
  expect(find.text('权限与安全'), findsOneWidget);
  expect(find.text('状态与诊断'), findsOneWidget);

  await tester.tap(find.text('返回对话'));
  await tester.pumpAndSettle();
  expect(container.read(sessionsProvider).sidebarCollapsed, isTrue);
  expect(container.read(sessionsProvider).draft.text, '保留中的草稿任务');
}

Future<void> _testKeyboardAndComposing(WidgetTester tester) async {
  final fake = _FakeRuntimeState();
  final container = await _pumpWorkbench(tester, fake);

  final composerField = find.byType(TextField).last;
  await tester.tap(composerField);
  await tester.enterText(composerField, '第一句草稿');
  await tester.pump();

  final editable = tester.widget<TextField>(composerField).controller!;
  editable.value = editable.value.copyWith(
    composing: const TextRange(start: 0, end: 2),
  );
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pumpAndSettle();
  expect(fake.submitCount, 0);

  editable.value = editable.value.copyWith(composing: TextRange.empty);
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pumpAndSettle();
  expect(fake.submitCount, 0);

  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pumpAndSettle();
  expect(fake.submitCount, 1);

  container
      .read(sessionsProvider.notifier)
      .applyStatusEvent(sessionId: 'sess-1', status: SessionRunStatus.running);
  await tester.pump();
  await tester.tap(find.byType(TextField).last);
  await tester.pump();
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pump();
  expect(fake.stopCount, 0);
}

Future<void> _testInspectorAndApproval(WidgetTester tester) async {
  final fake = _FakeRuntimeState()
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
  final container = await _pumpWorkbench(tester, fake);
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
}
