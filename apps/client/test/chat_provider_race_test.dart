import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qingluan/core/runtime/runtime_api_client.dart';
import 'package:qingluan/core/runtime/runtime_models.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/session/session_models.dart';
import 'package:qingluan/features/session/session_provider.dart';

const _endpoint = RuntimeEndpoint(
  host: '127.0.0.1',
  port: 4646,
  token: 'test-token',
  version: '1.0.0-dev',
  piVersion: '1.6.1',
  pid: 1001,
);

class _ReconnectableController extends RuntimeController {
  void disconnect() =>
      state = state.copyWith(phase: RuntimeConnectionPhase.reconnecting);
}

void main() {
  _registerSessionRefreshTest();
  _registerStopRequestTest();
  _registerApprovalReconnectTest();
  _registerFirstTurnOrderingTest();
}

void _registerSessionRefreshTest() {
  test('断开连接时会话列表读取失败不覆盖现状或抛出过期错误', () async {
    final requested = Completer<void>();
    final response = Completer<http.Response>();
    var reads = 0;
    final api = RuntimeApiClient(
      _endpoint,
      client: MockClient((request) async {
        if (++reads > 1) {
          requested.complete();
          return response.future;
        }
        return _json({
          'sessions': [_busySnapshot()['session']],
        });
      }),
    );
    final container = ProviderContainer(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        runtimeControllerProvider.overrideWith(_ReconnectableController.new),
        runtimeApiProvider.overrideWith((ref) {
          return ref.watch(runtimeControllerProvider).isConnected ? api : null;
        }),
      ],
    );
    addTearDown(api.close);
    addTearDown(container.dispose);
    final runtime = container.read(
      runtimeControllerProvider.notifier,
    ) as _ReconnectableController;
    runtime.setExternalEndpointForTest(_endpoint);
    final sessions = container.read(sessionsProvider.notifier);
    await sessions.refresh();
    sessions.selectSession('session-1');
    final previous = container.read(sessionsProvider).selectedSession;

    final request = sessions.refresh();
    final completed = expectLater(request, completes);
    await requested.future;
    runtime.disconnect();
    response.completeError(http.ClientException('connection closed'));
    await completed;
    expect(reads, 2);
    expect(container.read(sessionsProvider).selectedSession, same(previous));
  });
}

void _registerStopRequestTest() {
  test('停止请求失败时仍保留 Runtime 报告的执行状态，可重新请求', () async {
    final result = Completer<http.Response>();
    var stopRequests = 0;
    final session = _busySnapshot()['session'] as Map<String, dynamic>;
    final api = RuntimeApiClient(
      _endpoint,
      client: MockClient((request) async {
        if (request.url.path.endsWith('/stop')) {
          return ++stopRequests == 1 ? result.future : _json({'stopped': true});
        }
        return switch (request.url.path) {
          '/api/sessions' => _json({
            'sessions': [session],
          }),

          '/api/sessions/session-1' => _json(_busySnapshot()),
          _ => _json({}),
        };
      }),
    );
    final container = ProviderContainer(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        runtimeApiProvider.overrideWithValue(api),
      ],
    );
    addTearDown(api.close);
    addTearDown(container.dispose);
    final runtime = container.read(runtimeControllerProvider.notifier);
    runtime.setExternalEndpointForTest(_endpoint);
    final sessions = container.read(sessionsProvider.notifier);
    await sessions.refresh();
    sessions.selectSession('session-1');
    final chat = container.read(chatProvider.notifier);
    final original = container.read(sessionsProvider).selectedSession!.status;
    expect(original.isBusy, isTrue);

    final request = expectLater(chat.stopSession('session-1'), throwsException);
    result.complete(http.Response('{"message":"stop rejected"}', 503));
    await request;
    expect(container.read(sessionsProvider).selectedSession!.status, original);

    await chat.stopSession('session-1');
    expect(stopRequests, 2);
    expect(container.read(sessionsProvider).selectedSession!.status, original);
    for (final status in [
      SessionRunStatus.stopping,
      SessionRunStatus.stopped,
    ]) {
      runtime.emitEventForTest({
        'type': 'session.status',
        'sessionId': 'session-1',
        'status': status.name,
      });
      await Future<void>.delayed(Duration.zero);
      expect(container.read(sessionsProvider).selectedSession!.status, status);
    }
  });
}

void _registerApprovalReconnectTest() {
  test('重连清除离线时已处理的审批，保留详情请求期间新到的审批', () async {
    final detailRequested = Completer<void>();
    final detailResponse = Completer<http.Response>();
    var reconnecting = false;
    final session = _busySnapshot()['session'] as Map<String, dynamic>;
    final client = MockClient((request) {
      switch (request.url.path) {
        case '/api/sessions':
          return Future.value(
            _json({
              'sessions': [session],
            }),
          );
        case '/api/sessions/session-1':
          if (!reconnecting) return Future.value(_json(_busySnapshot()));
          detailRequested.complete();
          return detailResponse.future;
        default:
          return Future.value(_json({}));
      }
    });
    final api = RuntimeApiClient(_endpoint, client: client);
    final container = ProviderContainer(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        runtimeControllerProvider.overrideWith(_ReconnectableController.new),
        runtimeApiProvider.overrideWith((ref) {
          return ref.watch(runtimeControllerProvider).isConnected ? api : null;
        }),
      ],
    );
    addTearDown(api.close);
    addTearDown(container.dispose);
    final runtime = container.read(
      runtimeControllerProvider.notifier,
    ) as _ReconnectableController;
    runtime.setExternalEndpointForTest(_endpoint);
    final sessions = container.read(sessionsProvider.notifier);
    final chat = container.read(chatProvider.notifier);
    await sessions.refresh();
    sessions.selectSession('session-1');
    await chat.loadSession('session-1');
    expect(
      container.read(chatProvider).forSession('session-1').pendingApprovals,
      hasLength(2),
    );

    runtime.emitEventForTest({
      'type': 'session.activity',
      'sessionId': 'session-1',
      'phase': 'thinking',
    });
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(chatProvider).forSession('session-1').activity?.phase,
      'thinking',
    );

    runtime.disconnect();
    expect(
      container.read(chatProvider).forSession('session-1').activity,
      isNull,
    );
    reconnecting = true;
    runtime.setExternalEndpointForTest(_endpoint);
    await detailRequested.future;
    runtime.emitEventForTest(_approvalEvent('approval-just-arrived'));
    await Future<void>.delayed(Duration.zero);
    detailResponse.complete(
      _json({
        ..._busySnapshot(),
        'pendingApprovals': [_approval('approval-pending')],
      }),
    );
    await Future<void>.delayed(Duration.zero);

    final recovered = container.read(chatProvider).forSession('session-1');
    expect(recovered.loading, isFalse);
    expect(recovered.activity, isNull);
    expect(recovered.pendingApprovals.map((approval) => approval.approvalId), [
      'approval-pending',
      'approval-just-arrived',
    ]);
  });
}

void _registerFirstTurnOrderingTest() {
  test('首轮提交遇到乱序 WS 与旧 HTTP 快照时保留消息和审批状态', () async {
    final submitReceived = Completer<void>();
    final releaseSubmit = Completer<void>();
    final client = MockClient((request) async {
      if (request.method == 'POST' &&
          request.url.path == '/api/sessions/submit') {
        if (!submitReceived.isCompleted) submitReceived.complete();
        await releaseSubmit.future;
        return _json(_busySnapshot());
      }
      if (request.method == 'GET' && request.url.path == '/api/sessions') {
        return _json({'sessions': const []});
      }
      if (request.method == 'GET' &&
          request.url.path == '/api/sessions/session-1') {
        return _json(_busySnapshot());
      }
      return _json({});
    });
    final container = ProviderContainer(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        runtimeApiProvider.overrideWith((ref) {
          final state = ref.watch(runtimeControllerProvider);
          if (!state.isConnected) return null;
          return RuntimeApiClient(_endpoint, client: client);
        }),
      ],
    );
    addTearDown(container.dispose);
    container
        .read(runtimeControllerProvider.notifier)
        .setExternalEndpointForTest(_endpoint);
    container.read(chatProvider.notifier);
    container.read(sessionsProvider.notifier).updateDraftText('读取并检查文件');

    final submit = container.read(chatProvider.notifier).submitDraft();
    await submitReceived.future;
    _emitCompletedTurn(container.read(runtimeControllerProvider.notifier));
    await Future<void>.delayed(Duration.zero);
    releaseSubmit.complete();
    await submit;
    await Future<void>.delayed(Duration.zero);

    final chat = container.read(chatProvider).forSession('session-1');
    final sessions = container.read(sessionsProvider);
    expect(chat.messages.map((message) => message.id), [
      'user-1',
      'assistant-1',
    ]);
    expect(chat.messages.last.toolCalls, hasLength(1));
    expect(chat.messages.last.toolCalls.single.status, 'completed');
    expect(chat.messages.last.toolCalls.single.output, '文件内容');
    expect(chat.pendingApprovals.map((item) => item.approvalId), [
      'approval-pending',
    ]);
    expect(sessions.selectedSession?.status, SessionRunStatus.completed);
  });
}

void _emitCompletedTurn(RuntimeController runtime) {
  runtime.emitEventForTest(_messageStart('user-1', 'user', '读取并检查文件'));
  runtime.emitEventForTest(_messageStart('assistant-1', 'assistant', ''));
  runtime.emitEventForTest({
    'type': 'tool.start',
    'sessionId': 'session-1',
    'messageId': 'assistant-1',
    'toolCall': {
      'id': 'call-1',
      'name': 'read',
      'input': {'path': 'README.md'},
      'status': 'running',
    },
  });
  runtime.emitEventForTest({
    'type': 'tool.end',
    'sessionId': 'session-1',
    'toolCallId': 'call-1',
    'output': '文件内容',
    'isError': false,
  });
  runtime.emitEventForTest({
    'type': 'message.complete',
    'sessionId': 'session-1',
    'message': {
      'id': 'assistant-1',
      'role': 'assistant',
      'text': '已检查文件',
      'timestamp': '2026-01-01T00:00:01Z',
      'toolCalls': [
        {
          'id': 'call-1',
          'name': 'read',
          'input': {'path': 'README.md'},
          'status': 'running',
        },
      ],
    },
  });
  runtime.emitEventForTest(_approvalEvent('approval-resolved'));
  runtime.emitEventForTest(_approvalEvent('approval-pending'));
  runtime.emitEventForTest({
    'type': 'approval.resolved',
    'sessionId': 'session-1',
    'approvalId': 'approval-resolved',
  });
  runtime.emitEventForTest({
    'type': 'session.status',
    'sessionId': 'session-1',
    'status': 'completed',
  });
}

Map<String, dynamic> _busySnapshot() => {
  'session': {
    'id': 'session-1',
    'title': '读取并检查文件',
    'workspaceId': null,
    'cwd': '/tmp',
    'status': 'running',
    'archived': false,
    'workspaceMissing': false,
    'approvalPolicy': 'always',
    'createdAt': '2026-01-01T00:00:00Z',
    'updatedAt': '2026-01-01T00:00:00Z',
  },
  'messages': [
    {
      'id': 'user-1',
      'role': 'user',
      'text': '读取并检查文件',
      'timestamp': '2026-01-01T00:00:00Z',
    },
  ],
  'pendingApprovals': [
    _approval('approval-resolved'),
    _approval('approval-pending'),
  ],
};

Map<String, dynamic> _messageStart(String id, String role, String text) => {
  'type': 'message.start',
  'sessionId': 'session-1',
  'message': {
    'id': id,
    'role': role,
    'text': text,
    'timestamp': '2026-01-01T00:00:00Z',
  },
};

Map<String, dynamic> _approvalEvent(String id) => {
  'type': 'approval.requested',
  'sessionId': 'session-1',
  'approval': _approval(id),
};

Map<String, dynamic> _approval(String id) => {
  'approvalId': id,
  'sessionId': 'session-1',
  'toolCallId': 'call-$id',
  'toolName': 'write',
  'input': {'path': 'result.txt'},
  'summary': '写入文件 result.txt',
  'isHighRisk': true,
  'createdAt': '2026-01-01T00:00:02Z',
};

http.Response _json(Map<String, dynamic> data) => http.Response(
  jsonEncode(data),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
