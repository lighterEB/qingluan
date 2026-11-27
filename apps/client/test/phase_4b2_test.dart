import 'dart:convert';
import 'dart:io';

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
import 'package:qingluan/features/chat/attachment_models.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/session/session_composer_drafts.dart';
import 'package:qingluan/features/session/session_provider.dart';
import 'package:qingluan/features/settings/settings_provider.dart';

const _endpoint = RuntimeEndpoint(
  host: '127.0.0.1',
  port: 4747,
  token: 'test-token',
  version: '1.0.0-dev',
  piVersion: '1.6.1',
  pid: 1001,
);

final _pngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAABAAAAAKCAYAAAC9vt6cAAAAHklEQVR4nGN49eXLf0owA4jgqO8hC48aMLwMoAQDAGXUnyAMSbS+AAAAAElFTkSuQmCC',
);

Map<String, dynamic> _sessionJson(String id, [String? workspaceId]) => {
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

class _RuntimeFake {
  _RuntimeFake({List<Map<String, dynamic>>? sessions})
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
      final session = _sessionJson('new-1', body['workspaceId'] as String?);
      sessions.add(session);
      return _detail(session);
    }
    final continueMatch = RegExp(
      r'^/api/sessions/([^/]+)/continue-in-workspace$',
    ).firstMatch(path);
    if (continueMatch != null) {
      lastContinueBody = body;
      final session = _sessionJson(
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

Future<ProviderContainer> _pumpWorkbench(
  WidgetTester tester,
  _RuntimeFake fake,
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
        return RuntimeApiClient(_endpoint, client: fake.client());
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

Future<void> _selectSession(
  WidgetTester tester,
  ProviderContainer container,
  String sessionId,
) async {
  container.read(sessionsProvider.notifier).selectSession(sessionId);
  await container.read(chatProvider.notifier).loadSession(sessionId);
  await tester.pumpAndSettle();
}

TextField _composerField(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField).last);

Future<void> _showSuggestions(WidgetTester tester, String text) async {
  final field = find.byType(TextField).last;
  await tester.tap(field);
  await tester.enterText(field, text);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pumpAndSettle();
}

Future<void> _pickFiles(WidgetTester tester) async {
  await tester.runAsync(() async {
    await tester.tap(find.byTooltip('添加附件'));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });
  await tester.pumpAndSettle();
}

void main() {
  _registerReferenceTests();
  _registerCommandTests();
  _registerAttachmentTests();
  _registerTimelineTests();
}

void _registerReferenceTests() {
  testWidgets('自由草稿可从 @ 选择工作区并添加文件引用芯片', (tester) async {
    final container = await _pumpWorkbench(tester, _RuntimeFake());
    await _showSuggestions(tester, '@REA');
    expect(find.text('选择工作区后即可引用文件'), findsOneWidget);
    await tester.tap(find.text('demo-repo').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(container.read(sessionsProvider).draft.workspaceId, 'ws-1');
    expect(find.text('README.md'), findsOneWidget);

    await tester.tap(find.text('README.md'));
    await tester.pumpAndSettle();
    expect(container.read(sessionsProvider).draft.fileRefs, ['README.md']);
    expect(find.text('@README.md'), findsOneWidget);
  });

  testWidgets('自由对话的 @ 引导提供在工作区中继续入口', (tester) async {
    final fake = _RuntimeFake(sessions: [_sessionJson('free-1')]);
    final container = await _pumpWorkbench(tester, fake);
    await _selectSession(tester, container, 'free-1');
    await _showSuggestions(tester, '@');
    expect(find.text('自由对话未绑定工作区，无法引用文件'), findsOneWidget);
    await tester.tap(find.text('在工作区中继续'));
    await tester.pumpAndSettle();
    expect(find.text('同时归档原自由对话'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '确定'));
    await tester.pumpAndSettle();
    expect(fake.lastContinueBody, {
      'workspaceId': 'ws-1',
      'archiveSource': true,
    });
  });
}

void _registerCommandTests() {
  testWidgets('动态命令包含内置与技能，键盘可选择并执行命令', (tester) async {
    final fake = _RuntimeFake(sessions: [_sessionJson('sess-1', 'ws-1')]);
    final container = await _pumpWorkbench(tester, fake);
    await _selectSession(tester, container, 'sess-1');
    await _showSuggestions(tester, '/');
    expect(find.text('内置'), findsWidgets);
    expect(find.text('技能'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('重命名'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, '新名称');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();
    expect(fake.lastRenameBody?['title'], '新名称');

    await _showSuggestions(tester, '/compact');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(fake.compactCount, 1);

    await _showSuggestions(tester, '/skill:');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_composerField(tester).controller!.text, '/skill:review ');

    await _showSuggestions(tester, '/new');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(container.read(sessionsProvider).selectedSession, isNull);
    expect(container.read(sessionsProvider).draft.workspaceId, 'ws-1');
    expect(_composerField(tester).controller!.text, isEmpty);
  });
}

void _registerAttachmentTests() {
  testWidgets('文件选择添加与移除图片和文本附件；提交失败保留草稿并携带引用', (tester) async {
    final fake = _RuntimeFake()..failNextSubmit = true;
    final container = await _pumpWorkbench(tester, fake);
    final dir = Directory.systemTemp.createTempSync('qingluan-4b2-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final image = File('${dir.path}/preview.png');
    final text = File('${dir.path}/notes.md');
    image.writeAsBytesSync(_pngBytes);
    text.writeAsStringSync('notes from file');
    final channel = const MethodChannel('plugins.flutter.io/file_selector');
    final binaryMessenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var selectedPaths = [image.path, text.path];
    var usedMultipleSelection = false;
    binaryMessenger.setMockMethodCallHandler(channel, (call) async {
      usedMultipleSelection =
          call.method == 'openFile' &&
          (call.arguments as Map)['multiple'] == true;
      return selectedPaths;
    });
    addTearDown(() => binaryMessenger.setMockMethodCallHandler(channel, null));

    await _showSuggestions(tester, '@');
    await tester.tap(find.text('demo-repo').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('README.md'));
    await tester.pumpAndSettle();

    await _pickFiles(tester);
    expect(usedMultipleSelection, isTrue);
    expect(find.text('preview.png'), findsOneWidget);
    expect(find.text('notes.md'), findsOneWidget);

    await tester.tap(find.byTooltip('移除 notes.md'));
    await tester.pumpAndSettle();
    expect(find.text('notes.md'), findsNothing);
    selectedPaths = [text.path];
    await _pickFiles(tester);

    await tester.enterText(find.byType(TextField).last, '请总结');
    await tester.tap(find.byTooltip('发送'));
    await tester.pumpAndSettle();
    expect(container.read(sessionsProvider).draft.attachments, hasLength(2));
    expect(container.read(sessionsProvider).draft.fileRefs, ['README.md']);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('发送'));
    await tester.pumpAndSettle();
    expect(fake.lastSubmitBody?['text'], '请总结');
    expect(fake.lastSubmitBody?['fileRefs'], ['README.md']);
    final attachments = fake.lastSubmitBody?['attachments'] as List<dynamic>;
    expect(attachments[0]['name'], 'preview.png');
    expect(attachments[1]['name'], 'notes.md');
    expect(attachments[0]['kind'], 'image');
    expect(attachments[0]['data'], base64Encode(_pngBytes));
    expect(attachments[1]['textContent'], 'notes from file');
    fake.supportsImages = false;
    await container.read(settingsBundleProvider.notifier).refreshAll();
    await tester.pumpAndSettle();
    selectedPaths = [image.path];
    await _pickFiles(tester);
    expect(find.text('当前模型不支持图片输入'), findsOneWidget);
    final sendButton = tester.widget<IconButton>(find.byType(IconButton).last);
    expect(sendButton.onPressed, isNull);
    expect(
      container.read(sessionComposerDraftsProvider)['new-1']?.attachments,
      hasLength(1),
    );
  });
}

void _registerTimelineTests() {
  testWidgets('会话消息提交保留附件引用，时间线展示图片缩略图和文件名', (tester) async {
    final fake = _RuntimeFake(sessions: [_sessionJson('sess-1', 'ws-1')]);
    fake.messages['sess-1'] = [
      {
        'id': 'm1',
        'role': 'user',
        'text': '已发送',
        'timestamp': '2026-01-01T00:00:00Z',
        'attachments': [
          {
            'name': 'preview.png',
            'kind': 'image',
            'mimeType': 'image/png',
            'data': base64Encode(_pngBytes),
            'size': _pngBytes.length,
          },
        ],
        'fileRefs': ['README.md'],
      },
    ];
    final container = await _pumpWorkbench(tester, fake);
    await _selectSession(tester, container, 'sess-1');
    expect(find.text('preview.png'), findsOneWidget);
    expect(find.text('README.md'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Image && widget.image is MemoryImage,
      ),
      findsOneWidget,
    );

    final attachment = ComposerAttachment.fromBytes(
      id: 'a1',
      name: 'notes.md',
      bytes: utf8.encode('session attachment'),
    );
    await container
        .read(chatProvider.notifier)
        .sendMessage(
          'sess-1',
          'follow-up',
          attachments: [attachment],
          fileRefs: ['README.md'],
        );
    expect(fake.lastMessageBody?['text'], 'follow-up');
    expect(fake.lastMessageBody?['fileRefs'], ['README.md']);
    expect(fake.lastMessageBody?['attachments'], [
      {
        'name': 'notes.md',
        'kind': 'text',
        'mimeType': 'text/markdown',
        'textContent': 'session attachment',
        'size': 18,
      },
    ]);
  });
}
