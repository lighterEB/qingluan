import 'dart:convert';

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
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/session/session_provider.dart';

const phase4b2Endpoint = RuntimeEndpoint(
  host: '127.0.0.1',
  port: 4747,
  token: 'test-token',
  version: '1.0.0-dev',
  piVersion: '1.6.1',
  pid: 1001,
);

final phase4b2PngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAABAAAAAKCAYAAAC9vt6cAAAAHklEQVR4nGN49eXLf0owA4jgqO8hC48aMLwMoAQDAGXUnyAMSbS+AAAAAElFTkSuQmCC',
);

Map<String, dynamic> phase4b2SessionJson(String id, [String? workspaceId]) => {
  'id': id,
  'title': '测试会话',
  'workspaceId': workspaceId,
  'cwd': workspaceId == null ? '' : '/tmp/demo-repo',
  'archived': false,
  'modelProvider': 'test',
  'modelId': 'test-model',
  'thinkingLevel': 'medium',
  'workspaceMissing': false,
  'status': 'completed',
  'pendingApprovalsCount': 0,
  'createdAt': '2026-01-01T00:00:00Z',
  'updatedAt': '2026-01-01T00:00:00Z',
};

class Phase4b2RuntimeFake {
  Phase4b2RuntimeFake({List<Map<String, dynamic>>? sessions})
    : sessions = sessions ?? [];

  bool supportsImages = true;
  final List<Map<String, dynamic>> sessions;
  final Map<String, List<Map<String, dynamic>>> messages = {};
  Map<String, dynamic>? lastMessageBody;
  Map<String, dynamic>? lastSubmitBody;
  Map<String, dynamic>? lastContinueBody;
  Map<String, dynamic>? lastRenameBody;
  bool failNextSubmit = false;
  int compactCount = 0;

  MockClient client() => MockClient((request) async {
    final path = request.url.path;
    if (request.method == 'GET') return _get(request);
    if (request.method == 'POST') return _post(path, request.body);
    if (request.method == 'PATCH') return _patch(path, request.body);
    return _json({});
  });

  http.Response _get(http.Request request) {
    final path = request.url.path;
    if (path == '/api/health') return _json({'status': 'ok'});
    if (path == '/api/workspaces') {
      return _json({
        'workspaces': [_workspace('ws-1', 'demo-repo')],
      });
    }
    if (path == '/api/sessions') return _json({'sessions': sessions});
    if (path == '/api/providers') return _json({'providers': []});
    if (path == '/api/models') {
      return _json({
        'models': [_model()],
      });
    }
    if (path == '/api/settings') return _json({'settings': {}});
    if (path == '/api/commands') return _json({'commands': _commands()});
    if (path == '/api/workspaces/ws-1/files') {
      final query = request.url.queryParameters['q'] ?? '';
      return _json({
        'entries': [
          if ('readme.md'.contains(query.toLowerCase()))
            {'path': 'README.md', 'name': 'README.md'},
        ],
      });
    }
    final sessionId = _sessionId(path);
    if (sessionId != null) {
      final session = _findSession(sessionId);
      if (session != null) {
        return _json({
          'session': session,
          'messages': messages[sessionId] ?? const [],
          'pendingApprovals': const [],
        });
      }
    }
    return _json({});
  }

  http.Response _post(String path, String bodyText) {
    final body = jsonDecode(bodyText) as Map<String, dynamic>;
    if (path == '/api/sessions/submit') {
      lastSubmitBody = body;
      if (failNextSubmit) {
        failNextSubmit = false;
        return _error();
      }
      final session = phase4b2SessionJson(
        'new-1',
        body['workspaceId'] as String?,
      );
      sessions.add(session);
      return _detail(session);
    }
    final continueMatch = RegExp(
      r'^/api/sessions/([^/]+)/continue-in-workspace$',
    ).firstMatch(path);
    if (continueMatch != null) {
      lastContinueBody = body;
      final session = phase4b2SessionJson(
        'continued-1',
        body['workspaceId'] as String?,
      );
      sessions.add(session);
      return _detail(session);
    }
    final messageMatch = RegExp(r'^/api/sessions/([^/]+)/messages$')
        .firstMatch(path);
    if (messageMatch != null) {
      lastMessageBody = body;
      return _json({'accepted': true});
    }
    if (RegExp(r'^/api/sessions/[^/]+/compact$').hasMatch(path)) {
      compactCount += 1;
      return _json({
        'compaction': {
          'summary': '摘要',
          'firstKeptEntryId': 'e-2',
          'tokensBefore': 100,
        },
      });
    }
    return _json({});
  }

  http.Response _patch(String path, String bodyText) {
    final match = RegExp(r'^/api/sessions/([^/]+)$').firstMatch(path);
    if (match == null) return _json({});
    final body = jsonDecode(bodyText) as Map<String, dynamic>;
    lastRenameBody = body;
    final session = _findSession(match.group(1)!)!;
    session['title'] = body['title'];
    return _json({'session': session});
  }

  Map<String, dynamic> _model() => {
    'providerId': 'test',
    'modelId': 'test-model',
    'available': true,
    'supportsImages': supportsImages,
  };

  List<Map<String, dynamic>> _commands() => [
    for (final command in ['/compact', '/name', '/new'])
      {
        'name': command.substring(1),
        'command': command,
        'description': command,
        'source': 'builtin',
        'available': true,
      },
    {
      'name': 'skill:review',
      'command': '/skill:review',
      'description': 'review skill',
      'source': 'skill',
      'available': true,
    },
  ];

  Map<String, dynamic>? _findSession(String id) =>
      sessions.where((session) => session['id'] == id).firstOrNull;

  http.Response _detail(Map<String, dynamic> session) => _json({
    'session': session,
    'messages': const [],
    'pendingApprovals': const [],
  });

  http.Response _error() => http.Response('{"error":"request_failed"}', 500);

  Map<String, dynamic> _workspace(String id, String name) => {
    'id': id,
    'name': name,
    'path': '/tmp/$name',
    'exists': true,
  };

  String? _sessionId(String path) =>
      RegExp(r'^/api/sessions/([^/]+)$').firstMatch(path)?.group(1);

  http.Response _json(Map<String, dynamic> value) => http.Response(
    jsonEncode(value),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

Future<ProviderContainer> pumpPhase4b2Workbench(
  WidgetTester tester,
  Phase4b2RuntimeFake fake,
) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final container = ProviderContainer(
    overrides: [
      runtimeAutoStartProvider.overrideWithValue(false),
      appearanceStorageProvider.overrideWithValue(MemoryAppearanceStorage()),
      runtimeApiProvider.overrideWith((ref) {
        if (!ref.watch(runtimeControllerProvider).isConnected) return null;
        return RuntimeApiClient(phase4b2Endpoint, client: fake.client());
      }),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const QingluanApp()),
  );
  container
      .read(runtimeControllerProvider.notifier)
      .setExternalEndpointForTest(phase4b2Endpoint);
  await tester.pumpAndSettle();
  return container;
}

Future<void> selectPhase4b2Session(
  WidgetTester tester,
  ProviderContainer container,
  String sessionId,
) async {
  container.read(sessionsProvider.notifier).selectSession(sessionId);
  await container.read(chatProvider.notifier).loadSession(sessionId);
  await tester.pumpAndSettle();
}

TextField phase4b2ComposerField(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField).last);

Future<void> showPhase4b2Suggestions(WidgetTester tester, String text) async {
  final field = find.byType(TextField).last;
  await tester.tap(field);
  await tester.enterText(field, text);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pumpAndSettle();
}

Future<void> pickPhase4b2Files(WidgetTester tester) async {
  await tester.runAsync(() async {
    await tester.tap(find.byTooltip('添加附件'));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });
  await tester.pumpAndSettle();
}
