import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qingluan/core/runtime/runtime_api_client.dart';
import 'package:qingluan/core/runtime/runtime_models.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/chat/chat_detail_merge.dart';
import 'package:qingluan/features/chat/chat_event_reducer.dart';
import 'package:qingluan/features/inspector/subagents_provider.dart';
import 'package:qingluan/features/session/session_models.dart';
import 'package:qingluan/features/session/session_provider.dart';
import 'package:qingluan/features/settings/advanced_settings_card.dart';
import 'package:qingluan/features/settings/settings_provider.dart';
import 'package:qingluan/features/workspace/workspace_provider.dart';

const _endpoint = RuntimeEndpoint(
  host: '127.0.0.1',
  port: 4999,
  token: 'test-token',
  version: '1.0.0-dev',
  piVersion: '1.10.0',
  pid: 42,
);

class _RecordingTimeoutApiClient extends RuntimeApiClient {
  _RecordingTimeoutApiClient(super.endpoint, {super.client});

  final Map<String, Duration> recordedPostTimeouts = {};

  @override
  Future<Map<String, dynamic>> postJson(
    String path, [
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 20),
  ]) {
    recordedPostTimeouts[path] = timeout;
    return super.postJson(path, body, timeout);
  }
}

class _MutableSessionsNotifier extends SessionsNotifier {
  @override
  SessionsState build() => const SessionsState();

  void selectForTest(String? sessionId) {
    state = state.copyWith(
      selectedSessionId: sessionId,
      clearSelectedSession: sessionId == null,
    );
  }
}

http.Response _json(Map<String, dynamic> body) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

SessionSummary _session({
  SessionRunStatus status = SessionRunStatus.idle,
  String? errorMessage,
}) => SessionSummary(
  id: 'sess-1',
  title: '测试会话',
  workspaceId: 'ws-1',
  cwd: '/tmp/ws',
  archived: false,
  modelProvider: null,
  modelId: null,
  thinkingLevel: null,
  assistantId: 'builtin-default',
  parentSessionId: null,
  status: status,
  errorMessage: errorMessage,
  workspaceMissing: false,
  pendingApprovalsCount: 0,
  createdAt: '2026-01-01T00:00:00Z',
  updatedAt: '2026-01-01T00:00:00Z',
);

void main() {
  test('CR-049 clears contextOverflow after compaction or newer successful reply while preserving active overflow', () {
    final recoveredData = {
      'messages': [
        {
          'id': 'm-1',
          'role': 'assistant',
          'text': '',
          'stopReason': 'error',
          'errorMessage': 'maximum context length exceeded',
          'createdAt': '2026-01-01T00:00:00Z',
        },
        {
          'id': 'm-2',
          'role': 'compaction',
          'text': '已压缩上下文',
          'createdAt': '2026-01-01T00:01:00Z',
        },
        {
          'id': 'm-3',
          'role': 'assistant',
          'text': '压缩后继续正常回答。',
          'stopReason': 'stop',
          'createdAt': '2026-01-01T00:02:00Z',
        },
      ],
      'pendingApprovals': const [],
    };
    final recovered = mergeSessionDetailState(
      recoveredData,
      session: _session(),
      existing: const SessionChatState(contextOverflow: true),
    );
    expect(recovered.contextOverflow, isFalse);

    final compactedOnly = mergeSessionDetailState(
      {
        'messages': [
          {
            'id': 'm-1',
            'role': 'assistant',
            'text': '',
            'stopReason': 'error',
            'errorMessage': 'context_length_exceeded',
            'createdAt': '2026-01-01T00:00:00Z',
          },
          {
            'id': 'm-2',
            'role': 'compaction',
            'text': '已压缩上下文',
            'createdAt': '2026-01-01T00:01:00Z',
          },
        ],
        'pendingApprovals': const [],
      },
      session: _session(),
      existing: const SessionChatState(contextOverflow: true),
    );
    expect(compactedOnly.contextOverflow, isFalse);

    final activeOverflow = mergeSessionDetailState(
      {
        'messages': [
          {
            'id': 'm-1',
            'role': 'assistant',
            'text': '',
            'stopReason': 'error',
            'errorMessage': 'maximum context length exceeded',
            'createdAt': '2026-01-01T00:00:00Z',
          },
        ],
        'pendingApprovals': const [],
      },
      session: _session(),
      existing: const SessionChatState(),
    );
    expect(activeOverflow.contextOverflow, isTrue);
  });

  test('CR-022 discards stale subagent snapshot when switching sessions under out-of-order responses', () async {
    final sessionACompleter = Completer<http.Response>();
    final client = MockClient((request) async {
      if (request.url.path == '/api/pipelines') {
        return _json({'pipelines': []});
      }
      if (request.url.path == '/api/sessions/sess-A/subagents') {
        return sessionACompleter.future;
      }
      if (request.url.path == '/api/sessions/sess-B/subagents') {
        return _json({
          'runs': [
            {
              'id': 'run-B',
              'roleId': 'builtin-reviewer',
              'roleName': '代码评审',
              'roleIcon': 'reviewer',
              'task': '会话 B 任务',
              'status': 'completed',
              'depth': 1,
            },
          ],
        });
      }
      return _json({});
    });

    final api = RuntimeApiClient(_endpoint, client: client);
    final container = ProviderContainer(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        runtimeApiProvider.overrideWithValue(api),
        sessionsProvider.overrideWith(_MutableSessionsNotifier.new),
      ],
    );
    addTearDown(container.dispose);

    final sessionsNotifier =
        container.read(sessionsProvider.notifier) as _MutableSessionsNotifier;
    sessionsNotifier.selectForTest('sess-A');
    container.read(subagentsProvider);
    await Future<void>.delayed(Duration.zero);

    // Switch to sess-B before sess-A completes
    sessionsNotifier.selectForTest('sess-B');
    container.read(subagentsProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(container.read(subagentsProvider).runs.single.id, 'run-B');

    // Now complete stale sess-A response late
    sessionACompleter.complete(
      _json({
        'runs': [
          {
            'id': 'run-A',
            'roleId': 'builtin-reviewer',
            'roleName': '代码评审',
            'roleIcon': 'reviewer',
            'task': '会话 A 旧任务',
            'status': 'completed',
            'depth': 1,
          },
        ],
      }),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(container.read(subagentsProvider).runs.single.id, 'run-B');
  });

  test(
    'CR-060 ignores stale SettingsBundle and AdvancedSettings responses',
    () async {
      final firstSettings = Completer<http.Response>();
      var blockNextSettings = false;
      final firstAdvanced = Completer<http.Response>();
      var blockNextAdvanced = false;

      final client = MockClient((request) async {
        if (request.url.path == '/api/providers') {
          return _json({'providers': []});
        }
        if (request.url.path == '/api/models') {
          return _json({'models': []});
        }
        if (request.url.path == '/api/diagnostics') {
          return _json({'diagnostics': {}});
        }
        if (request.url.path == '/api/settings') {
          if (blockNextSettings) {
            blockNextSettings = false;
            return firstSettings.future;
          }
          return _json({
            'settings': {
              'defaultModel': {'mode': 'auto'},
              'defaultThinkingLevel': 'high',
              'approvalPolicy': 'lead_auto',
            },
          });
        }
        if (request.url.path == '/api/settings/advanced') {
          if (blockNextAdvanced) {
            blockNextAdvanced = false;
            return firstAdvanced.future;
          }
          return _json({
            'advanced': {
              'transport': 'websocket',
              'httpProxy': 'http://127.0.0.1:7890',
            },
          });
        }
        return _json({});
      });

      final api = RuntimeApiClient(_endpoint, client: client);
      final container = ProviderContainer(
        overrides: [
          runtimeAutoStartProvider.overrideWithValue(false),
          runtimeApiProvider.overrideWithValue(api),
        ],
      );
      addTearDown(container.dispose);

      container.read(settingsBundleProvider);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      blockNextSettings = true;
      final s1 = container.read(settingsBundleProvider.notifier).refreshAll();
      final s2 = container.read(settingsBundleProvider.notifier).refreshAll();
      await s2;
      expect(
        container.read(settingsBundleProvider).settings.approvalPolicy,
        'lead_auto',
      );
      firstSettings.complete(
        _json({
          'settings': {
            'defaultModel': {'mode': 'auto'},
            'defaultThinkingLevel': 'low',
            'approvalPolicy': 'always',
          },
        }),
      );
      await s1;
      expect(
        container.read(settingsBundleProvider).settings.approvalPolicy,
        'lead_auto',
      );

      container.read(advancedSettingsProvider);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      blockNextAdvanced = true;
      final a1 = container.read(advancedSettingsProvider.notifier).refresh();
      final a2 = container.read(advancedSettingsProvider.notifier).refresh();
      await a2;
      expect(container.read(advancedSettingsProvider).transport, 'websocket');
      firstAdvanced.complete(
        _json({
          'advanced': {'transport': 'sse', 'httpProxy': ''},
        }),
      );
      await a1;
      expect(container.read(advancedSettingsProvider).transport, 'websocket');
    },
  );

  test('CR-021 assigns extended timeouts for git clone, git worktree, and pipeline runs', () async {
    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/workspaces/git/clone' ||
          request.url.path == '/api/workspaces/git/worktree') {
        return _json({
          'workspace': {
            'id': 'ws-git',
            'name': 'repo',
            'path': '/tmp/repo',
            'exists': true,
            'createdAt': '2026-01-01T00:00:00Z',
          },
        });
      }
      return _json({'runs': [], 'pipelines': []});
    });

    final api = _RecordingTimeoutApiClient(_endpoint, client: mockClient);
    final container = ProviderContainer(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        runtimeApiProvider.overrideWithValue(api),
      ],
    );
    addTearDown(container.dispose);

    await container
        .read(workspacesProvider.notifier)
        .cloneGitWorkspace(
          repoUrl: 'https://example.com/org/repo.git',
          targetDir: '/tmp/repo',
        );
    await container
        .read(workspacesProvider.notifier)
        .createGitWorktree(
          repoPath: '/tmp/main',
          targetDir: '/tmp/wt',
          branch: 'feat/x',
        );
    await container
        .read(subagentsProvider.notifier)
        .runPipeline(sessionId: 'sess-1', pipelineId: 'pipe-1', input: 'hello');

    expect(
      api.recordedPostTimeouts['/api/workspaces/git/clone'],
      greaterThanOrEqualTo(const Duration(seconds: 120)),
    );
    expect(
      api.recordedPostTimeouts['/api/workspaces/git/worktree'],
      greaterThanOrEqualTo(const Duration(seconds: 120)),
    );
    expect(
      api.recordedPostTimeouts['/api/sessions/sess-1/pipelines/pipe-1/run'],
      greaterThanOrEqualTo(const Duration(minutes: 5)),
    );
  });
}
