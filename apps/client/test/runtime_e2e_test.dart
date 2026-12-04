import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:qingluan/core/runtime/runtime_api_client.dart';
import 'package:qingluan/core/runtime/runtime_process.dart';
import 'package:qingluan/core/runtime/runtime_ws_client.dart';

class _FakeOpenAiSseServer {
  HttpServer? _server;
  int requestIndex = 0;

  Uri get baseUri => Uri.parse('http://127.0.0.1:${_server!.port}/v1');

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    unawaited(_serve());
  }

  Future<void> close() async {
    await _server?.close(force: true);
    _server = null;
  }

  Future<void> _serve() async {
    await for (final req in _server!) {
      try {
        await _handleRequest(req);
      } catch (_) {
        // Ignore closed socket on client abort.
      }
    }
  }

  Future<void> _handleRequest(HttpRequest req) async {
    if (req.uri.path.endsWith('/models')) {
      req.response
        ..statusCode = 200
        ..headers.contentType = ContentType.json
        ..write(
          jsonEncode({
            'data': [
              {'id': 'mock-model'},
            ],
          }),
        );
      await req.response.close();
      return;
    }

    final rawBody = await utf8.decoder.bind(req).join();
    final body = jsonDecode(rawBody) as Map<String, dynamic>;
    final messages = body['messages'] as List<dynamic>? ?? const [];
    final allText = jsonEncode(messages);
    requestIndex += 1;

    req.response
      ..statusCode = 200
      ..headers.set('content-type', 'text/event-stream; charset=utf-8')
      ..headers.set('cache-control', 'no-cache');

    if (allText.contains('慢速任务')) {
      await _writeSseChunk(
        req.response,
        _textChunk('chatcmpl-slow', '开始处理慢速任务'),
      );
      await Future<void>.delayed(const Duration(seconds: 6));
      await _writeSseDone(req.response);
      return;
    }

    final hasToolResult = messages.any(
      (m) => m is Map<String, dynamic> && m['role'] == 'tool',
    );
    if (allText.contains('创建文件') && !hasToolResult) {
      await _writeSseChunk(req.response, _toolCallChunk());
      await _writeSseDone(req.response);
      return;
    }

    final reply = hasToolResult ? '已写入 e2e-note.txt。' : '你好，我是青鸾自由对话回复。';
    await _writeSseChunk(
      req.response,
      _textChunk('chatcmpl-text-$requestIndex', reply, finishReason: 'stop'),
    );
    await _writeSseDone(req.response);
  }

  Map<String, dynamic> _textChunk(
    String id,
    String text, {
    String? finishReason,
  }) {
    return {
      'id': id,
      'object': 'chat.completion.chunk',
      'choices': [
        {
          'index': 0,
          'delta': {'role': 'assistant', 'content': text},
          'finish_reason': finishReason,
        },
      ],
    };
  }

  Map<String, dynamic> _toolCallChunk() {
    return {
      'id': 'chatcmpl-tool',
      'object': 'chat.completion.chunk',
      'choices': [
        {
          'index': 0,
          'delta': {
            'role': 'assistant',
            'tool_calls': [
              {
                'index': 0,
                'id': 'call_e2e_write_1',
                'type': 'function',
                'function': {
                  'name': 'write',
                  'arguments': jsonEncode({
                    'path': 'e2e-note.txt',
                    'content': 'hello from client e2e\n',
                  }),
                },
              },
            ],
          },
          'finish_reason': 'tool_calls',
        },
      ],
    };
  }

  Future<void> _writeSseChunk(
    HttpResponse res,
    Map<String, dynamic> payload,
  ) async {
    res.write('data: ${jsonEncode(payload)}\n\n');
    await res.flush();
  }

  Future<void> _writeSseDone(HttpResponse res) async {
    res.write('data: [DONE]\n\n');
    await res.close();
  }
}

void main() {
  final nodePath =
      Platform.environment['QINGLUAN_NODE_PATH'] ??
      Platform.environment['QINGLUAN_SPIKE_NODE'];
  final runtimeEntry = File(
    Platform.environment['QINGLUAN_RUNTIME_ENTRY'] ?? '../runtime/dist/main.js',
  );
  final skipReason = (nodePath == null || nodePath.isEmpty)
      ? '需要设置 QINGLUAN_NODE_PATH (Node >= 26) 运行双进程 E2E 测试'
      : (!runtimeEntry.existsSync()
            ? '未找到 apps/runtime/dist/main.js，请先构建 Runtime'
            : null);

  test(
    '双进程 Client <-> Runtime 全闭环 E2E',
    skip: skipReason,
    timeout: const Timeout(Duration(seconds: 45)),
    () => _runE2eScenario(nodePath!, runtimeEntry.absolute.path),
  );

  test('启动和退出重叠时 Runtime 不会留在后台', skip: skipReason, () async {
    final dataDir = await Directory.systemTemp.createTemp('qingluan-exit-');
    addTearDown(() => dataDir.delete(recursive: true));
    final manager = RuntimeProcessManager(
      nodeExecutableOverride: nodePath,
      runtimeEntryOverride: runtimeEntry.absolute.path,
      dataDirOverride: dataDir.path,
    );
    addTearDown(manager.dispose);

    final startup = manager.start();
    final shutdown = manager.shutdown();
    final endpoint = await startup;
    await shutdown;
    expect(manager.endpoint, isNull);
    await expectLater(
      Socket.connect(endpoint.host, endpoint.port),
      throwsA(isA<SocketException>()),
    );
  });
}

Future<void> _runE2eScenario(String nodePath, String entryPath) async {
  final tempRoot = await Directory.systemTemp.createTemp('qingluan-e2e-');
  final dataDir = Directory('${tempRoot.path}/data')..createSync();
  final wsDir = Directory('${tempRoot.path}/workspace')..createSync();
  final sseServer = _FakeOpenAiSseServer();
  await sseServer.start();

  final manager = RuntimeProcessManager(
    nodeExecutableOverride: nodePath,
    runtimeEntryOverride: entryPath,
    dataDirOverride: dataDir.path,
  );
  RuntimeApiClient? api;
  RuntimeWsClient? ws;

  try {
    final endpoint = await manager.start();
    api = RuntimeApiClient(endpoint);
    ws = RuntimeWsClient(endpoint);
    final events = <Map<String, dynamic>>[];
    final sub = ws.events.listen(events.add);
    await ws.connect();

    final wsId = await _setupProviderAndWorkspace(
      api,
      sseServer.baseUri,
      wsDir.path,
    );
    final wsSessionId = await _verifyFreeChatAndContinue(api, events, wsId);
    await _verifyWorkspaceWriteApprovalAndStop(
      api,
      events,
      wsId,
      wsDir.path,
      wsSessionId,
    );

    await sub.cancel();
    await ws.dispose();
    api.close();
    await manager.shutdown();
    expect(manager.endpoint, isNull);
  } finally {
    await sseServer.close();
    if (tempRoot.existsSync()) {
      await tempRoot.delete(recursive: true);
    }
  }
}

Future<String> _setupProviderAndWorkspace(
  RuntimeApiClient api,
  Uri baseUri,
  String wsPath,
) async {
  await api.postJson('/api/providers', {
    'id': 'mock-openai',
    'name': 'Mock OpenAI',
    'api': 'openai-completions',
    'baseUrl': baseUri.toString(),
    'apiKey': 'sk-mock-e2e',
  });
  await api.postJson('/api/providers/mock-openai/models', {
    'id': 'mock-model',
    'name': 'Mock Model',
    'reasoning': false,
    'thinkingLevels': ['off'],
    'contextWindow': 32000,
    'maxTokens': 2048,
  });
  final wsRes = await api.postJson('/api/workspaces', {
    'path': wsPath,
    'name': 'e2e-ws',
  });
  return (wsRes['workspace'] as Map<String, dynamic>)['id'] as String;
}

Future<String> _verifyFreeChatAndContinue(
  RuntimeApiClient api,
  List<Map<String, dynamic>> events,
  String wsId,
) async {
  final freeRes = await api.postJson('/api/sessions/submit', {
    'text': '自由对话问候',
    'modelProvider': 'mock-openai',
    'modelId': 'mock-model',
  });
  final freeSessionId =
      (freeRes['session'] as Map<String, dynamic>)['id'] as String;
  await _waitUntil(
    () => events.any(
      (e) =>
          e['type'] == 'session.status' &&
          e['sessionId'] == freeSessionId &&
          e['status'] == 'completed',
    ),
  );
  expect(
    events.any(
      (e) =>
          e['type'] == 'message.delta' &&
          e['sessionId'] == freeSessionId &&
          (e['delta'] as String).contains('自由对话回复'),
    ),
    isTrue,
  );

  final contRes = await api.postJson(
    '/api/sessions/$freeSessionId/continue-in-workspace',
    {'workspaceId': wsId, 'archiveSource': false},
  );
  return (contRes['session'] as Map<String, dynamic>)['id'] as String;
}

Future<void> _verifyWorkspaceWriteApprovalAndStop(
  RuntimeApiClient api,
  List<Map<String, dynamic>> events,
  String wsId,
  String wsPath,
  String wsSessionId,
) async {
  await api.postJson('/api/sessions/$wsSessionId/messages', {
    'text': '创建文件 e2e-note.txt',
    'modelProvider': 'mock-openai',
    'modelId': 'mock-model',
  });
  bool isTargetApproval(Map<String, dynamic> e) =>
      e['type'] == 'approval.requested' &&
      (e['approval'] as Map<String, dynamic>)['sessionId'] == wsSessionId;

  await _waitUntil(() => events.any(isTargetApproval));
  final approvalEvent = events.firstWhere(isTargetApproval);
  final approvalId =
      (approvalEvent['approval'] as Map<String, dynamic>)['approvalId']
          as String;
  await api.postJson('/api/sessions/$wsSessionId/approvals/$approvalId', {
    'decision': 'allow',
  });
  await _waitUntil(
    () => events.any(
      (e) =>
          e['type'] == 'session.status' &&
          e['sessionId'] == wsSessionId &&
          e['status'] == 'completed',
    ),
  );

  expect(File('$wsPath/e2e-note.txt').existsSync(), isTrue);
  final filesRes = await api.getJson('/api/workspaces/$wsId/files');
  final entries = filesRes['entries'] as List<dynamic>;
  expect(entries.any((e) => (e as Map)['path'] == 'e2e-note.txt'), isTrue);
  final ctxRes = await api.getJson('/api/sessions/$wsSessionId/context');
  final tools =
      (ctxRes['context'] as Map<String, dynamic>)['availableTools']
          as List<dynamic>;
  expect(tools.any((t) => (t as Map)['name'] == 'write'), isTrue);

  events.clear();
  await api.postJson('/api/sessions/$wsSessionId/messages', {
    'text': '执行慢速任务',
    'modelProvider': 'mock-openai',
    'modelId': 'mock-model',
  });
  await _waitUntil(
    () => events.any(
      (e) => e['type'] == 'message.delta' && e['sessionId'] == wsSessionId,
    ),
  );
  await api.postJson('/api/sessions/$wsSessionId/stop');
  await _waitUntil(
    () => events.any(
      (e) =>
          e['type'] == 'session.status' &&
          e['sessionId'] == wsSessionId &&
          e['status'] == 'stopped',
    ),
  );
}

Future<void> _waitUntil(
  bool Function() predicate, {
  Duration timeout = const Duration(seconds: 12),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    if (predicate()) return;
    await Future<void>.delayed(const Duration(milliseconds: 30));
  }
  throw TimeoutException('Timed out waiting for condition', timeout);
}
