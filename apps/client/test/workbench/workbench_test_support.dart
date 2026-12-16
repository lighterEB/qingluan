import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/app.dart';
import 'package:qingluan/core/runtime/runtime_api_client.dart';
import 'package:qingluan/core/runtime/runtime_models.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';

class FakeRuntimeState {
  int submitCount = 0;
  int messageCount = 0;
  int stopCount = 0;
  int approvalCount = 0;
  String? lastApprovalDecision;
  bool lastApprovalAddToWhitelist = false;
  String approvalPolicy = 'always';
  final List<Map<String, dynamic>> autoApprovalRules = [
    {
      'id': 'builtin-git-status',
      'pattern': 'git status',
      'kind': 'command_prefix',
      'enabled': true,
      'builtin': true,
    },
    {
      'id': 'builtin-npm-test',
      'pattern': 'npm test',
      'kind': 'command_prefix',
      'enabled': true,
      'builtin': true,
    },
  ];
  final List<Map<String, dynamic>> autoApprovalRedlines = [
    {'id': 'git_force_push', 'label': '强制推送 Git 分支'},
  ];
  int sessionPolicyPatchCount = 0;
  String? lastSessionPolicy;
  Map<String, dynamic>? lastSubmitBody;
  Map<String, dynamic>? lastMessageBody;
  bool hasModels = true;
  int? activeTasks = 0;
  int diagnosticsRequests = 0;
  final deletedSessionIds = <String>[];
  final restoredBeforeDelete = <String>{};
  final archiveOnlyDeleteRequests = <String>[];
  final List<Map<String, dynamic>> sessions = [];
  final List<Map<String, dynamic>> assistants = [
    {'id': 'builtin-default', 'name': '默认助手', 'isBuiltin': true},
  ];
  final List<Map<String, dynamic>> extraModels = [];
  final List<Map<String, dynamic>> commands = [];
  int sessionAssistantPatchCount = 0;
  bool rejectAssistantPatch = false;
  final Map<String, List<Map<String, dynamic>>> messagesBySession = {};
  final Map<String, Map<String, dynamic>> filePreviews = {};
  final queuesBySession = <String, Map<String, List<String>>>{};
  final queueRequests = <Map<String, dynamic>>[];
  bool rejectQueue = false;

  Map<String, List<String>> queueFor(String id) => queuesBySession.putIfAbsent(
    id,
    () => {'steering': [], 'followUp': [], 'returned': []},
  );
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
      if (request.method == 'DELETE' && path.startsWith('/api/sessions/')) {
        final id = path.split('/').last;
        final archivedOnly =
            request.url.queryParameters['archivedOnly'] == 'true';
        if (archivedOnly) archiveOnlyDeleteRequests.add(id);
        final session = sessions.where((item) => item['id'] == id).firstOrNull;
        if (session == null) return http.Response('{}', 404);
        if (restoredBeforeDelete.contains(id)) session['archived'] = false;
        if (archivedOnly && session['archived'] != true) {
          return http.Response(
            jsonEncode({
              'error': 'session_not_archived',
              'message': '会话已恢复，不能清理',
            }),
            409,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        deletedSessionIds.add(id);
        sessions.remove(session);
        messagesBySession.remove(id);
        return http.Response('', 204);
      }
      if (request.method == 'PATCH') {
        return _handlePatch(path, request.body);
      }
      if (request.method == 'POST') return _handlePost(path, request.body);
      if (path.endsWith('/file-content')) {
        final file = filePreviews[request.url.queryParameters['path']];
        return file == null
            ? http.Response('{}', 404)
            : _jsonResponse({'preview': file});
      }
      return _handleGet(path);
    });
  }

  http.Response _handleGet(String path) {
    if (path == '/api/health') return _jsonResponse({'ok': true});
    if (path == '/api/workspaces') {
      return _jsonResponse({'workspaces': workspaces});
    }
    if (path == '/api/sessions') return _jsonResponse({'sessions': sessions});
    if (path == '/api/assistants') {
      return _jsonResponse({'assistants': assistants});
    }
    if (path == '/api/assistants/resources') {
      return _jsonResponse({'resources': []});
    }
    if (path == '/api/providers') return _providersResponse();
    if (path == '/api/models') return _modelsResponse();
    if (path == '/api/commands') return _jsonResponse({'commands': commands});
    if (path == '/api/settings') {
      return _jsonResponse({
        'settings': {
          'defaultModel': {'mode': 'auto'},
          'defaultThinkingLevel': 'medium',
          'approvalPolicy': approvalPolicy,
        },
      });
    }
    if (path == '/api/auto-approval/rules') {
      return _jsonResponse({
        'rules': autoApprovalRules,
        'redlines': autoApprovalRedlines,
      });
    }
    if (path == '/api/prompts/global') {
      return _jsonResponse({
        'global': {
          'appendSystem': '始终使用简体中文回答。',
          'appendSystemPath': '/tmp/agent/APPEND_SYSTEM.md',
          'systemOverride': '',
          'systemOverridePath': '/tmp/agent/SYSTEM.md',
          'personalRules': '先给结论再展开细节。',
          'personalRulesPath': '/tmp/agent/AGENTS.md',
        },
      });
    }
    if (path.startsWith('/api/prompts/templates')) {
      return _jsonResponse({
        'templates': [
          {
            'name': 'review',
            'command': '/review',
            'description': '代码变更审查',
            'argumentHint': '[重点]',
            'content': '请审查当前变更，关注：\$1',
            'scope': 'user',
            'filePath': '/tmp/agent/prompts/review.md',
            'editable': true,
          },
        ],
      });
    }
    if (path.startsWith('/api/prompts/preview')) {
      return _jsonResponse({
        'preview': {
          'layers': [
            {
              'kind': 'append_system',
              'label': '全局附加提示词（APPEND_SYSTEM.md）',
              'sourcePath': '/tmp/agent/APPEND_SYSTEM.md',
              'content': '始终使用简体中文回答。',
              'charCount': 11,
            },
          ],
          'composedPreview': '### 全局附加提示词\n始终使用简体中文回答。',
          'totalChars': 11,
        },
      });
    }
    if (path.startsWith('/api/mcp/servers')) {
      return _jsonResponse({
        'servers': [
          {
            'name': 'github',
            'scope': 'user',
            'transport': 'stdio',
            'enabled': true,
            'exposure': 'codemode',
            'description': 'GitHub 工具服务',
            'command': 'npx',
            'args': ['-y', '@modelcontextprotocol/server-github'],
            'timeout': 60,
            'protocol': 'auto',
            'configPath': '/tmp/agent/mcp.json',
          },
        ],
        'settings': {
          'autoEnableCodemode': true,
          'codemodeMode': 'on',
          'codemodeInlineBudget': 0,
        },
      });
    }
    if (path.startsWith('/api/skills/content')) {
      return _jsonResponse({
        'skill': {
          'name': 'release-check',
          'description': '发布检查清单',
          'path': '/tmp/agent/skills/release-check/SKILL.md',
          'scope': 'user',
          'editable': true,
          'raw': '---\nname: release-check\n---\n# Check',
          'body': '# Check',
        },
      });
    }
    if (path == '/api/pipelines') {
      return _jsonResponse({
        'pipelines': [
          {
            'id': 'builtin-plan-implement-review',
            'name': '规划 → 实现 → 评审',
            'description': '架构师梳理方案，主助手落地修改，代码评审把关风险',
            'steps': [
              {
                'roleId': 'builtin-architect',
                'label': '方案规划',
                'promptTemplate': '{{input}}',
              },
              {
                'roleId': 'builtin-default',
                'label': '落地实现',
                'promptTemplate': '{{previous}}',
              },
              {
                'roleId': 'builtin-reviewer',
                'label': '代码评审',
                'promptTemplate': '{{previous}}',
              },
            ],
            'isBuiltin': true,
          },
        ],
      });
    }
    if (path.endsWith('/subagents')) {
      return _jsonResponse({
        'runs': [
          {
            'id': 'run-1',
            'parentSessionId': 'sess-ws',
            'roleId': 'builtin-reviewer',
            'roleName': '代码评审',
            'roleIcon': 'reviewer',
            'task': '审查本次改动边界',
            'status': 'completed',
            'depth': 1,
            'output': '未发现高危风险。',
            'startedAt': '2026-12-16T08:00:00.000Z',
          },
        ],
      });
    }
    if (path == '/api/settings/advanced') {
      return _jsonResponse({
        'advanced': {
          'compactionEnabled': true,
          'compactionReserveTokens': 16384,
          'compactionKeepRecentTokens': 20000,
          'cacheWarming': 'off',
          'transport': 'auto',
          'retryEnabled': true,
          'retryMaxRetries': 3,
          'httpProxy': '',
        },
      });
    }
    if (path == '/api/diagnostics') {
      diagnosticsRequests += 1;
      return _jsonResponse({
        'diagnostics': {
          'connected': true,
          'runMode': 'local',
          'activeTasks': activeTasks,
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
        'queue': queueFor(id),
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
    if (path == '/api/workspaces') {
      final body = jsonDecode(rawBody) as Map<String, dynamic>;
      final workspace = {
        'id': 'ws-${workspaces.length + 1}',
        'name': body['name'],
        'path': body['path'],
        'exists': true,
        'createdAt': '2026-01-01T00:00:00Z',
      };
      workspaces.add(workspace);
      return _jsonResponse({'workspace': workspace});
    }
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
        'assistantId': body['assistantId'] ?? 'builtin-default',
        'modelOverrideProvider': body['modelProvider'],
        'modelOverrideId': body['modelId'],
        'thinkingOverride': body['thinkingLevel'],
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
    final queueMatch = RegExp(r'^/api/sessions/([^/]+)/queue(/retrieve)?$')
        .firstMatch(path);
    if (queueMatch != null) {
      final id = queueMatch.group(1)!;
      final queue = queueFor(id);
      if (queueMatch.group(2) != null) {
        final messages = [
          ...queue['returned']!,
          ...queue['steering']!,
          ...queue['followUp']!,
        ];
        for (final messages in queue.values) {
          messages.clear();
        }
        return _jsonResponse({'messages': messages});
      }
      final body = jsonDecode(rawBody) as Map<String, dynamic>;
      queueRequests.add({'sessionId': id, ...body});
      if (rejectQueue) {
        return http.Response(
          jsonEncode({'error': 'queue_unavailable', 'message': '当前任务已结束'}),
          409,
        );
      }
      final key = body['mode'] == 'steer' ? 'steering' : 'followUp';
      queue[key]!.add(body['text'] as String);
      return _jsonResponse({'disposition': 'queued'});
    }
    final msgMatch = RegExp(r'^/api/sessions/([^/]+)/messages$')
        .firstMatch(path);
    if (msgMatch != null) {
      messageCount += 1;
      lastMessageBody = jsonDecode(rawBody) as Map<String, dynamic>;
      return _jsonResponse({'accepted': true, 'sessionId': msgMatch.group(1)});
    }
    final stopMatch = RegExp(r'^/api/sessions/([^/]+)/stop$').firstMatch(path);
    if (stopMatch != null) {
      stopCount += 1;
      final queue = queueFor(stopMatch.group(1)!);
      queue['returned']!.addAll(queue['steering']!);
      queue['returned']!.addAll(queue['followUp']!);
      queue['steering']!.clear();
      queue['followUp']!.clear();
      return _jsonResponse({'stopped': true});
    }
    if (RegExp(r'^/api/sessions/([^/]+)/approvals/([^/]+)$').hasMatch(path)) {
      approvalCount += 1;
      final body = jsonDecode(rawBody) as Map<String, dynamic>;
      lastApprovalDecision = body['decision'] as String?;
      lastApprovalAddToWhitelist = body['addToWhitelist'] == true;
      return _jsonResponse({'resolved': true});
    }
    return _jsonResponse({});
  }

  http.Response _handlePatch(String path, String rawBody) {
    final body = jsonDecode(rawBody) as Map<String, dynamic>;
    final match = RegExp(r'^/api/sessions/([^/]+)$').firstMatch(path);
    if (match != null && body.containsKey('assistantId')) {
      sessionAssistantPatchCount += 1;
      if (rejectAssistantPatch) {
        return http.Response(
          jsonEncode({
            'error': {'code': 'session_busy', 'message': '任务执行中'},
          }),
          409,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      final session = sessions.firstWhere(
        (item) => item['id'] == match.group(1),
      );
      session['assistantId'] = body['assistantId'] ?? 'builtin-default';
      return _jsonResponse({'session': session});
    }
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
              ...extraModels,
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

const testEndpoint = RuntimeEndpoint(
  host: '127.0.0.1',
  port: 4545,
  token: 'test-token',
  version: '1.0.0-dev',
  piVersion: '1.6.1',
  pid: 999,
);

Future<ProviderContainer> pumpWorkbench(
  WidgetTester tester,
  FakeRuntimeState fake, {
  Size size = const Size(1280, 800),
  List<Override> overrides = const [],
  Key? captureBoundaryKey,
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
        return RuntimeApiClient(testEndpoint, client: fake.buildClient());
      }),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);

  final app = UncontrolledProviderScope(
    container: container,
    child: const QingluanApp(),
  );
  await tester.pumpWidget(
    captureBoundaryKey == null
        ? app
        : RepaintBoundary(key: captureBoundaryKey, child: app),
  );
  container
      .read(runtimeControllerProvider.notifier)
      .setExternalEndpointForTest(testEndpoint);
  await tester.pumpAndSettle();
  return container;
}

Future<void> selectComposerPolicy(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('选择工具权限'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}
