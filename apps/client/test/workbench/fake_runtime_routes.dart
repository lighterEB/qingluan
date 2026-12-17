import 'dart:convert';

import 'package:http/http.dart' as http;

import 'fake_runtime_fixtures.dart';
import 'fake_runtime_state.dart';

http.Response handleFakeDelete(FakeRuntimeState state, http.Request request) {
  final path = request.url.path;
  final id = path.split('/').last;
  final archivedOnly = request.url.queryParameters['archivedOnly'] == 'true';
  if (archivedOnly) state.archiveOnlyDeleteRequests.add(id);
  final session = state.sessions.where((item) => item['id'] == id).firstOrNull;
  if (session == null) return http.Response('{}', 404);
  if (state.restoredBeforeDelete.contains(id)) session['archived'] = false;
  if (archivedOnly && session['archived'] != true) {
    return fakeJsonResponse({
      'error': 'session_not_archived',
      'message': '会话已恢复，不能清理',
    }, 409);
  }
  state.deletedSessionIds.add(id);
  state.sessions.remove(session);
  state.messagesBySession.remove(id);
  return http.Response('', 204);
}

http.Response handleFakeGet(FakeRuntimeState state, String path) {
  if (path == '/api/health') return fakeJsonResponse({'ok': true});
  if (path == '/api/workspaces') {
    return fakeJsonResponse({'workspaces': state.workspaces});
  }
  if (path == '/api/sessions') {
    return fakeJsonResponse({'sessions': state.sessions});
  }
  if (path == '/api/assistants') {
    return fakeJsonResponse({'assistants': state.assistants});
  }
  if (path == '/api/assistants/resources') {
    return fakeJsonResponse({'resources': []});
  }
  if (path == '/api/providers') return fakeProvidersResponse(state.hasModels);
  if (path == '/api/models') {
    return fakeModelsResponse(state.hasModels, state.extraModels);
  }
  if (path == '/api/commands') {
    return fakeJsonResponse({'commands': state.commands});
  }
  if (path == '/api/settings') {
    return fakeJsonResponse({
      'settings': {
        'defaultModel': {'mode': 'auto'},
        'defaultThinkingLevel': 'medium',
        'approvalPolicy': state.approvalPolicy,
      },
    });
  }
  if (path == '/api/auto-approval/rules') {
    return fakeJsonResponse({
      'rules': state.autoApprovalRules,
      'redlines': state.autoApprovalRedlines,
    });
  }
  if (path == '/api/diagnostics') {
    state.diagnosticsRequests += 1;
    return fakeJsonResponse({
      'diagnostics': {
        'connected': true,
        'runMode': 'local',
        'activeTasks': state.activeTasks,
        'availableModels': state.hasModels ? 1 : 0,
        'appVersion': '1.0.0-dev',
        'piVersion': '1.6.1',
        'pid': 100,
      },
    });
  }
  return _handleSessionOrStaticGet(state, path);
}

http.Response _handleSessionOrStaticGet(FakeRuntimeState state, String path) {
  final detailMatch = RegExp(r'^/api/sessions/([^/]+)$').firstMatch(path);
  if (detailMatch != null) {
    final id = detailMatch.group(1)!;
    final session = state.sessions.firstWhere((s) => s['id'] == id);
    return fakeJsonResponse({
      'session': session,
      'messages': state.messagesBySession[id] ?? const [],
      'queue': state.queueFor(id),
      'pendingApprovals': const [],
    });
  }
  if (path.endsWith('/git/status')) {
    return fakeJsonResponse({
      'status': {'isRepo': true, 'turnChanges': [], 'workspaceChanges': []},
    });
  }
  if (path.endsWith('/files')) {
    return fakeJsonResponse({'entries': [], 'truncated': false});
  }
  if (path.endsWith('/context')) {
    return fakeJsonResponse({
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
  return fakeStaticSettingsGet(path);
}

http.Response handleFakePost(
  FakeRuntimeState state,
  String path,
  String rawBody,
) {
  if (path == '/api/workspaces') {
    final body = jsonDecode(rawBody) as Map<String, dynamic>;
    final workspace = {
      'id': 'ws-${state.workspaces.length + 1}',
      'name': body['name'],
      'path': body['path'],
      'exists': true,
      'createdAt': '2026-01-01T00:00:00Z',
    };
    state.workspaces.add(workspace);
    return fakeJsonResponse({'workspace': workspace});
  }
  if (path == '/api/sessions/submit') return _handleSubmitPost(state, rawBody);
  final queueMatch = RegExp(r'^/api/sessions/([^/]+)/queue(/retrieve)?$')
      .firstMatch(path);
  if (queueMatch != null) {
    return _handleQueuePost(state, queueMatch, rawBody);
  }
  final msgMatch = RegExp(r'^/api/sessions/([^/]+)/messages$').firstMatch(path);
  if (msgMatch != null) {
    state.messageCount += 1;
    state.lastMessageBody = jsonDecode(rawBody) as Map<String, dynamic>;
    return fakeJsonResponse({'accepted': true, 'sessionId': msgMatch.group(1)});
  }
  final stopMatch = RegExp(r'^/api/sessions/([^/]+)/stop$').firstMatch(path);
  if (stopMatch != null) {
    state.stopCount += 1;
    final queue = state.queueFor(stopMatch.group(1)!);
    queue['returned']!.addAll(queue['steering']!);
    queue['returned']!.addAll(queue['followUp']!);
    queue['steering']!.clear();
    queue['followUp']!.clear();
    return fakeJsonResponse({'stopped': true});
  }
  if (RegExp(r'^/api/sessions/([^/]+)/approvals/([^/]+)$').hasMatch(path)) {
    state.approvalCount += 1;
    final body = jsonDecode(rawBody) as Map<String, dynamic>;
    state.lastApprovalDecision = body['decision'] as String?;
    state.lastApprovalAddToWhitelist = body['addToWhitelist'] == true;
    return fakeJsonResponse({'resolved': true});
  }
  return fakeJsonResponse({});
}

http.Response _handleSubmitPost(FakeRuntimeState state, String rawBody) {
  state.submitCount += 1;
  final body = jsonDecode(rawBody) as Map<String, dynamic>;
  state.lastSubmitBody = body;
  final session = {
    'id': 'sess-${state.submitCount}',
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
    'approvalPolicy': body['approvalPolicy'] ?? state.approvalPolicy,
    'workspaceMissing': false,
    'createdAt': '2026-01-01T00:00:00Z',
    'updatedAt': '2026-01-01T00:00:00Z',
  };
  state.sessions.add(session);
  state.messagesBySession[session['id'] as String] = [
    {
      'id': 'm-1',
      'role': 'user',
      'text': body['text'],
      'createdAt': '2026-01-01T00:00:00Z',
    },
  ];
  return fakeJsonResponse({
    'session': session,
    'messages': state.messagesBySession[session['id']],
    'pendingApprovals': [],
  });
}

http.Response _handleQueuePost(
  FakeRuntimeState state,
  RegExpMatch match,
  String rawBody,
) {
  final id = match.group(1)!;
  final queue = state.queueFor(id);
  if (match.group(2) != null) {
    final messages = [
      ...queue['returned']!,
      ...queue['steering']!,
      ...queue['followUp']!,
    ];
    for (final bucket in queue.values) {
      bucket.clear();
    }
    return fakeJsonResponse({'messages': messages});
  }
  final body = jsonDecode(rawBody) as Map<String, dynamic>;
  state.queueRequests.add({'sessionId': id, ...body});
  if (state.rejectQueue) {
    return fakeJsonResponse({
      'error': 'queue_unavailable',
      'message': '当前任务已结束',
    }, 409);
  }
  final key = body['mode'] == 'steer' ? 'steering' : 'followUp';
  queue[key]!.add(body['text'] as String);
  return fakeJsonResponse({'disposition': 'queued'});
}

http.Response handleFakePatch(
  FakeRuntimeState state,
  String path,
  String rawBody,
) {
  final body = jsonDecode(rawBody) as Map<String, dynamic>;
  final match = RegExp(r'^/api/sessions/([^/]+)$').firstMatch(path);
  if (match != null && body.containsKey('assistantId')) {
    state.sessionAssistantPatchCount += 1;
    if (state.rejectAssistantPatch) {
      return fakeJsonResponse({
        'error': {'code': 'session_busy', 'message': '任务执行中'},
      }, 409);
    }
    final session = state.sessions.firstWhere(
      (item) => item['id'] == match.group(1),
    );
    session['assistantId'] = body['assistantId'] ?? 'builtin-default';
    return fakeJsonResponse({'session': session});
  }
  if (match != null && body['approvalPolicy'] is String) {
    state.sessionPolicyPatchCount += 1;
    state.lastSessionPolicy = body['approvalPolicy'] as String;
    final session = state.sessions.firstWhere(
      (item) => item['id'] == match.group(1),
    );
    session['approvalPolicy'] = state.lastSessionPolicy;
    return fakeJsonResponse({'session': session});
  }
  if (path == '/api/settings') {
    state.approvalPolicy =
        body['approvalPolicy'] as String? ?? state.approvalPolicy;
    return fakeJsonResponse({
      'settings': {
        'defaultModel': {'mode': 'auto'},
        'defaultThinkingLevel': 'medium',
        'approvalPolicy': state.approvalPolicy,
      },
    });
  }
  return fakeJsonResponse({});
}
