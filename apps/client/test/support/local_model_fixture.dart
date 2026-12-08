import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:qingluan/core/runtime/runtime_api_client.dart';

const localModelId = 'mock-model';
const localProviderId = 'mock-openai';
const localWorkspaceName = 'e2e-ws';
const localFileName = 'e2e-note.txt';
const localFileContent = 'hello from client e2e\n';
const localStreamIntro = '开始核对工作区。';
const localToolReply = '已处理文件操作。';
const localFollowUpReply = '已收到后续问题。';
const localFreeChatReply = '你好，我是青鸾自由对话回复。';

/// Only the upstream model is simulated; Pi tools and approval stay real.
class LocalModelFixture {
  late final HttpServer _server;
  final _releaseTool = Completer<void>();
  final _releaseSlow = Completer<void>();
  bool holdTool = false;
  int chatRequests = 0;

  Uri get baseUri => Uri.parse('http://127.0.0.1:${_server.port}/v1');

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server.listen((request) => unawaited(_handle(request)));
  }

  void releaseTool() => _releaseTool.complete();

  Future<void> close() async {
    await _server.close(force: true);
    if (!_releaseTool.isCompleted) _releaseTool.complete();
    _releaseSlow.complete();
  }

  Future<void> _handle(HttpRequest request) async {
    try {
      await _reply(request);
    } on IOException {
      // Closing or aborting the socket is part of the stop scenario.
    }
  }

  Future<void> _reply(HttpRequest request) async {
    final response = request.response;
    if (request.method == 'GET' && request.uri.path == '/v1/models') {
      response.headers.contentType = ContentType.json;
      response.write(
        jsonEncode({
          'data': [
            {'id': localModelId},
          ],
        }),
      );
      await response.close();
      return;
    }
    if (request.method != 'POST' ||
        request.uri.path != '/v1/chat/completions') {
      response.statusCode = HttpStatus.notFound;
      await response.close();
      return;
    }

    final raw = await utf8.decoder.bind(request).join();
    chatRequests++;
    final body = jsonDecode(raw) as Map<String, dynamic>;
    final messages = (body['messages'] as List).cast<Map<String, dynamic>>();
    final lastUser = messages.lastIndexWhere((m) => m['role'] == 'user');
    final text = jsonEncode(lastUser < 0 ? '' : messages[lastUser]['content']);
    final hasToolResult = messages
        .skip(lastUser + 1)
        .any((m) => m['role'] == 'tool');
    response.bufferOutput = false; // A held SSE stream must emit before close.
    response.headers
      ..set('content-type', 'text/event-stream; charset=utf-8')
      ..set('cache-control', 'no-cache');
    if (text.contains('慢速任务')) {
      await _chunk(response, {'content': '开始处理慢速任务'});
      await _releaseSlow.future;
      return;
    }
    if (text.contains('创建文件') && !hasToolResult) {
      await _chunk(response, {'content': localStreamIntro});
      if (holdTool) await _releaseTool.future;
      await _chunk(response, {
        'tool_calls': [
          {
            'index': 0,
            'id': 'call_e2e_write_$lastUser',
            'type': 'function',
            'function': {
              'name': 'write',
              'arguments': jsonEncode({
                'path': localFileName,
                'content': localFileContent,
              }),
            },
          },
        ],
      }, finishReason: 'tool_calls');
    } else {
      final reply = hasToolResult
          ? localToolReply
          : (text.contains('后续问题') ? localFollowUpReply : localFreeChatReply);
      await _chunk(response, {'content': reply}, finishReason: 'stop');
    }
    response.write('data: [DONE]\n\n');
    await response.close();
  }

  Future<void> _chunk(
    HttpResponse response,
    Map<String, dynamic> delta, {
    String? finishReason,
  }) async {
    final payload = {
      'id': 'chatcmpl-qingluan-fixture',
      'object': 'chat.completion.chunk',
      'choices': [
        {
          'index': 0,
          'delta': {'role': 'assistant', ...delta},
          'finish_reason': finishReason,
        },
      ],
    };
    response.write('data: ${jsonEncode(payload)}\n\n');
    await response.flush();
  }
}

Future<void> configureLocalModel(RuntimeApiClient api, Uri baseUri) async {
  await api.postJson('/api/providers', {
    'id': localProviderId,
    'name': 'Loopback E2E fixture',
    'api': 'openai-completions',
    'baseUrl': baseUri.toString(),
    'apiKey': 'fixture-not-a-credential',
  });
  await api.postJson('/api/providers/$localProviderId/models', {
    'id': localModelId,
    'name': 'Loopback Model',
    'reasoning': false,
    'thinkingLevels': ['off'],
    'contextWindow': 32000,
    'maxTokens': 2048,
  });
}
