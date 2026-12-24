import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/core/runtime/runtime_api_client.dart';
import 'package:qingluan/core/runtime/runtime_models.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/chat/chat_models.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/chat/assistant_turn.dart';
import 'package:qingluan/features/chat/message_bubble.dart';
import 'package:qingluan/features/chat/message_timeline.dart';
import 'package:qingluan/features/chat/workbench_screen.dart';
import 'package:qingluan/features/inspector/inspector_panel.dart';
import 'package:qingluan/features/inspector/inspector_provider.dart';
import 'package:qingluan/features/session/session_provider.dart';
import 'package:qingluan/features/settings/permissions_pane.dart';
import 'package:qingluan/features/workspace/workspace_provider.dart';
import 'package:qingluan/features/workspace/workspace_trust_banner.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

const _testEndpoint = RuntimeEndpoint(
  host: '127.0.0.1',
  port: 4646,
  token: 'test-token',
  version: '1.0.0-dev',
  piVersion: '1.6.1',
  pid: 1001,
);

class _Phase4b1FakeApi {
  String resourcePolicy = 'ask';
  String trustStatus = 'undecided';
  String? lastTrustDecision;
  String? lastCompactInstructions;
  int compactCount = 0;
  bool failCompaction = false;

  MockClient buildClient() {
    return MockClient((req) async {
      final path = req.url.path;
      if (req.method == 'PUT' && path == '/api/workspaces/ws-1/trust') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        lastTrustDecision = body['decision'] as String?;
        trustStatus = lastTrustDecision == 'trust'
            ? 'trusted'
            : (lastTrustDecision == 'deny' ? 'denied' : 'undecided');
        return _json({'workspace': _workspaceJson()});
      }
      if (req.method == 'PATCH' && path == '/api/settings') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        if (body['projectResourcePolicy'] is String) {
          resourcePolicy = body['projectResourcePolicy'] as String;
        }
        return _json({'settings': _settingsJson()});
      }
      if (req.method == 'POST' && path == '/api/sessions/sess-1/compact') {
        compactCount += 1;
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        lastCompactInstructions = body['instructions'] as String?;
        if (failCompaction) {
          return http.Response(
            jsonEncode({
              'error': 'compaction_failed',
              'message': 'Nothing to compact (session too small)',
            }),
            400,
          );
        }
        return _json({
          'compaction': {
            'summary': '已压缩摘要',
            'firstKeptEntryId': 'e-2',
            'tokensBefore': 21000,
          },
        });
      }
      return _handleGet(req);
    });
  }

  http.Response _handleGet(http.Request req) {
    final path = req.url.path;
    if (path == '/api/workspaces') {
      return _json({
        'workspaces': [_workspaceJson()],
      });
    }
    if (path == '/api/sessions') {
      return _json({
        'sessions': [_sessionJson()],
      });
    }
    if (path == '/api/sessions/sess-1') {
      return _json({
        'session': _sessionJson(),
        'messages': const [],
        'pendingApprovals': const [],
      });
    }
    if (path == '/api/sessions/sess-1/context') {
      return _json({
        'context': {
          'sessionId': 'sess-1',
          'contextUsage': null,
          'stats': {
            'userMessages': 2,
            'assistantMessages': 2,
            'totalMessages': 4,
            'inputTokens': 100,
            'outputTokens': 50,
            'cacheReadTokens': 0,
            'cacheWriteTokens': 0,
            'totalTokens': 150,
            'cost': 0,
          },
          'availableTools': const [],
          'contextFiles': const [
            {
              'path': '/tmp/ws-1/AGENTS.md',
              'name': 'AGENTS.md',
              'kind': 'context',
              'scope': 'workspace',
              'size': 24,
            },
            {
              'path': '/tmp/ws-1/.pi/APPEND_SYSTEM.md',
              'name': 'APPEND_SYSTEM.md',
              'kind': 'system_append',
              'scope': 'workspace',
              'size': 32,
            },
          ],
        },
      });
    }
    if (path == '/api/sessions/sess-1/context-file') {
      return _json({
        'file': {
          'path': '/tmp/ws-1/AGENTS.md',
          'name': 'AGENTS.md',
          'kind': 'context',
          'scope': 'workspace',
          'content': 'Workspace guidance content.',
          'size': 27,
          'truncated': false,
        },
      });
    }
    if (path == '/api/providers') return _json({'providers': const []});
    if (path == '/api/models') return _json({'models': const []});
    if (path == '/api/settings') return _json({'settings': _settingsJson()});
    if (path == '/api/diagnostics') {
      return _json({
        'diagnostics': {
          'connected': true,
          'runMode': 'local',
          'activeTasks': 0,
          'availableModels': 1,
          'appVersion': '1.0.0-dev',
          'piVersion': '1.6.1',
          'pid': 1001,
        },
      });
    }
    return _json({});
  }

  Map<String, dynamic> _workspaceJson() => {
    'id': 'ws-1',
    'name': 'demo-ws',
    'path': '/tmp/ws-1',
    'exists': true,
    'createdAt': '2026-01-01T00:00:00Z',
    'updatedAt': '2026-01-01T00:00:00Z',
    'hasProtectedResources': true,
    'trustStatus': trustStatus,
    'needsTrustPrompt': trustStatus == 'undecided' && resourcePolicy == 'ask',
  };

  Map<String, dynamic> _sessionJson() => {
    'id': 'sess-1',
    'title': '工作区会话',
    'workspaceId': 'ws-1',
    'cwd': '/tmp/ws-1',
    'archived': false,
    'modelProvider': 'openai',
    'modelId': 'gpt-4o-mini',
    'thinkingLevel': 'medium',
    'workspaceMissing': false,
    'status': 'completed',
    'pendingApprovalsCount': 0,
    'createdAt': '2026-01-01T00:00:00Z',
    'updatedAt': '2026-01-01T00:00:00Z',
  };

  Map<String, dynamic> _settingsJson() => {
    'defaultModel': {'mode': 'auto'},
    'defaultThinkingLevel': 'medium',
    'approvalPolicy': 'always',
    'projectResourcePolicy': resourcePolicy,
  };

  http.Response _json(Map<String, dynamic> data) => http.Response(
    jsonEncode(data),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

ProviderContainer _createContainer(_Phase4b1FakeApi fake) {
  final container = ProviderContainer(
    overrides: [
      runtimeAutoStartProvider.overrideWithValue(false),
      appearanceStorageProvider.overrideWithValue(MemoryAppearanceStorage()),
      runtimeApiProvider.overrideWith((ref) {
        final state = ref.watch(runtimeControllerProvider);
        if (!state.isConnected) return null;
        return RuntimeApiClient(_testEndpoint, client: fake.buildClient());
      }),
    ],
  );
  container
      .read(runtimeControllerProvider.notifier)
      .setExternalEndpointForTest(_testEndpoint);
  return container;
}

Widget _wrapApp(ProviderContainer container, Widget body) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      locale: const Locale('zh', 'CN'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: buildQingluanTheme(Brightness.dark),
      home: Scaffold(body: body),
    ),
  );
}

void main() {
  testWidgets('思考显隐开关控制时间线思考内容可见性', (tester) async {
    final container = _createContainer(_Phase4b1FakeApi());
    addTearDown(container.dispose);

    const msg = TimelineMessageItem(
      id: 'm1',
      role: 'assistant',
      text: '最终回答',
      thinking: '内部推理步骤',
      timestamp: '2026-01-01T00:00:00Z',
    );
    await tester.pumpWidget(
      _wrapApp(
        container,
        AssistantTurn(
          messages: const [msg],
          buildMessage: (message, expanded, {showMeta = true}) => MessageBubble(
            message: message,
            executionExpanded: expanded,
            showMeta: showMeta,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('思考'), findsOneWidget);
    expect(find.text('内部推理步骤'), findsNothing);

    await tester.tap(find.text('思考'));
    await tester.pumpAndSettle();
    expect(find.text('内部推理步骤'), findsOneWidget);

    await container
        .read(appearanceProvider.notifier)
        .update(const AppearanceSettings(showThinking: false));
    await tester.pumpAndSettle();
    expect(find.text('思考'), findsNothing);
    expect(find.text('内部推理步骤'), findsNothing);
  });

  testWidgets('工作区可信横幅与权限页策略交互正常且无断言', (tester) async {
    final fake = _Phase4b1FakeApi();
    final container = _createContainer(fake);
    addTearDown(container.dispose);

    await container.read(workspacesProvider.notifier).refresh();
    container
        .read(sessionsProvider.notifier)
        .startNewDraft(workspaceId: 'ws-1');

    await tester.pumpWidget(
      _wrapApp(
        container,
        const Column(
          children: [
            WorkspaceTrustBanner(),
            Expanded(child: PermissionsPane()),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('信任此工作区'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.tap(find.widgetWithText(FilledButton, '信任此工作区'));
    await tester.pumpAndSettle();
    expect(fake.lastTrustDecision, 'trust');
    expect(find.text('已信任 · /tmp/ws-1'), findsOneWidget);
  });

  testWidgets('时间线压缩提示与超限恢复操作展示正常', (tester) async {
    final fake = _Phase4b1FakeApi();
    final container = _createContainer(fake);
    addTearDown(container.dispose);

    await container.read(sessionsProvider.notifier).refresh();
    container.read(sessionsProvider.notifier).selectSession('sess-1');
    container.read(chatProvider);
    container.read(runtimeControllerProvider.notifier).emitEventForTest({
      'type': 'session.compaction',
      'sessionId': 'sess-1',
      'phase': 'start',
      'reason': 'manual',
    });

    await tester.pumpWidget(
      _wrapApp(
        container,
        Consumer(
          builder: (context, ref, _) => MessageTimeline(
            sessionId: 'sess-1',
            chatState: ref.watch(chatProvider).forSession('sess-1'),
            connected: true,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('正在压缩上下文…'), findsOneWidget);

    container.read(runtimeControllerProvider.notifier).emitEventForTest({
      'type': 'session.compaction',
      'sessionId': 'sess-1',
      'phase': 'end',
      'reason': 'manual',
      'errorMessage': '上下文压缩失败',
    });
    await tester.pumpAndSettle();
    expect(find.text('上下文压缩失败'), findsOneWidget);
    expect(find.text('手动压缩上下文'), findsOneWidget);
    expect(find.text('重试上一轮'), findsOneWidget);
  });

  testWidgets('检视器上下文页展示文件分类并支持只读预览与手动压缩弹窗', (tester) async {
    final fake = _Phase4b1FakeApi();
    final container = _createContainer(fake);
    addTearDown(container.dispose);

    await container.read(sessionsProvider.notifier).refresh();
    container.read(sessionsProvider.notifier).selectSession('sess-1');
    container.read(inspectorProvider.notifier).setTab(InspectorTab.context);
    await container.read(inspectorProvider.notifier).loadContext('sess-1');

    await tester.pumpWidget(_wrapApp(container, const InspectorPanel()));
    await tester.pumpAndSettle();
    expect(find.text('AGENTS.md'), findsNothing);
    await tester.tap(find.textContaining('本会话可用工具'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('已加载上下文文件'));
    await tester.pumpAndSettle();
    final contextScroll = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text('AGENTS.md'),
      180,
      scrollable: contextScroll,
    );
    expect(find.text('AGENTS.md'), findsOneWidget);
    expect(find.text('APPEND_SYSTEM.md'), findsOneWidget);
    expect(find.text('当前会话未启用本地文件与命令工具。'), findsOneWidget);
    expect(find.textContaining('工作区 · 上下文'), findsOneWidget);
    expect(find.textContaining('工作区 · 追加系统提示词'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('AGENTS.md'));
    await tester.pumpAndSettle();
    expect(find.text('Workspace guidance content.'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('手动压缩上下文'),
      -180,
      scrollable: contextScroll,
    );
    await tester.tap(find.text('手动压缩上下文'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '保留接口契约');
    await tester.tap(find.text('开始压缩'));
    await tester.pumpAndSettle();
    expect(fake.compactCount, 1);
    expect(fake.lastCompactInstructions, '保留接口契约');
  });

  testWidgets('低高度窗口从检视器压缩失败时只在时间线提示', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1264, 581);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final fake = _Phase4b1FakeApi()..failCompaction = true;
    final container = _createContainer(fake);
    addTearDown(container.dispose);
    final sessions = container.read(sessionsProvider.notifier);
    await sessions.refresh();
    sessions.selectSession('sess-1');
    sessions.setInspectorOpen(true);
    container.read(inspectorProvider.notifier).setTab(InspectorTab.context);
    await container.read(inspectorProvider.notifier).loadContext('sess-1');

    await tester.pumpWidget(_wrapApp(container, const WorkbenchScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('手动压缩上下文'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('开始压缩'));
    await tester.pumpAndSettle();

    expect(fake.compactCount, 1);
    expect(find.text('Nothing to compact (session too small)'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byTooltip('发送').hitTestable(), findsOneWidget);
  });
}
