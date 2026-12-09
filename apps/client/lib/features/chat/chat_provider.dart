import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/runtime/runtime_models.dart';
import '../../core/runtime/runtime_providers.dart';
import '../inspector/inspector_provider.dart';
import '../session/session_models.dart';
import '../session/session_provider.dart';
import '../settings/settings_provider.dart';
import '../workspace/workspace_provider.dart';
import 'attachment_models.dart';
import 'chat_detail_merge.dart';
import 'chat_event_reducer.dart';
import 'session_queue.dart';

class ChatState {
  const ChatState({this.bySession = const {}});

  final Map<String, SessionChatState> bySession;

  SessionChatState forSession(String? sessionId) {
    if (sessionId == null) return const SessionChatState();
    return bySession[sessionId] ?? const SessionChatState();
  }
}

final chatProvider = NotifierProvider<ChatNotifier, ChatState>(
  ChatNotifier.new,
);

class ChatNotifier extends Notifier<ChatState> {
  StreamSubscription<Map<String, dynamic>>? _wsSub;
  final _resolvedApprovalIds = <String, Set<String>>{};
  final _detailRequests = <String, Object>{};
  final _stopRequests = <String>{};

  @override
  ChatState build() {
    final controller = ref.read(runtimeControllerProvider.notifier);
    _wsSub?.cancel();
    _wsSub = controller.events.listen(_handleWsEvent);
    ref.onDispose(() {
      unawaited(_wsSub?.cancel());
      _wsSub = null;
    });

    ref.listen<RuntimeConnectionState>(runtimeControllerProvider, (prev, next) {
      if (next.isConnected && prev?.isConnected != true) {
        unawaited(_resyncAfterConnect());
      }
    });

    return const ChatState();
  }

  Future<void> _resyncAfterConnect() async {
    await Future.wait([
      ref.read(workspacesProvider.notifier).refresh(),
      ref.read(sessionsProvider.notifier).refresh(),
      ref.read(settingsBundleProvider.notifier).refreshAll(),
    ]);
    final selectedId = ref.read(sessionsProvider).selectedSessionId;
    if (selectedId != null) {
      await loadSession(selectedId);
      _refreshGitStatusForSession(selectedId);
    }
  }

  void _handleWsEvent(Map<String, dynamic> event) {
    final type = event['type'] as String?;
    if (type == 'session.status') {
      final sessionId = event['sessionId'] as String?;
      if (sessionId == null) return;
      final status = SessionRunStatus.fromWire(event['status'] as String?);
      final errMsg = event['errorMessage'] as String?;
      ref
          .read(sessionsProvider.notifier)
          .applyStatusEvent(
            sessionId: sessionId,
            status: status,
            errorMessage: errMsg,
          );
      if (status == SessionRunStatus.failed &&
          isContextOverflowErrorMessage(errMsg)) {
        _updateSessionState(
          sessionId,
          (chat) => chat.copyWith(contextOverflow: true),
        );
      }
      if (!status.isBusy) {
        unawaited(loadSession(sessionId));
        _refreshInspectorIfActive(sessionId, includeTopBarGit: true);
      }
      return;
    }

    if (type == 'session.updated') {
      unawaited(ref.read(sessionsProvider.notifier).refresh());
      return;
    }

    if (type == 'context.updated') {
      final sessionId = event['sessionId'] as String?;
      if (sessionId != null &&
          ref.read(inspectorProvider).tab == InspectorTab.context) {
        _refreshInspectorIfActive(sessionId);
      }
      return;
    }

    final sessionId =
        (event['sessionId'] as String?) ??
        ((event['approval'] as Map<String, dynamic>?)?['sessionId'] as String?);
    if (sessionId == null) return;

    if (type == 'approval.resolved') {
      final approvalId = event['approvalId'] as String?;
      if (approvalId != null) {
        _resolvedApprovalIds
            .putIfAbsent(sessionId, () => <String>{})
            .add(approvalId);
      }
    }

    final current = state.forSession(sessionId);
    final updated = reduceChatSessionEvent(current, event);
    if (!identical(updated, current)) {
      _putSessionState(sessionId, updated);
    }
    if (type == 'session.compaction' &&
        event['phase'] == 'end' &&
        event['aborted'] != true &&
        (event['errorMessage'] as String?) == null) {
      unawaited(loadSession(sessionId));
      _refreshInspectorIfActive(sessionId);
    }
  }

  void _refreshInspectorIfActive(
    String sessionId, {
    bool includeTopBarGit = false,
  }) {
    final sessions = ref.read(sessionsProvider);
    if (sessions.selectedSessionId != sessionId) return;
    final inspector = ref.read(inspectorProvider.notifier);
    if (sessions.inspectorOpen) {
      unawaited(inspector.refreshActiveTab());
      if (includeTopBarGit &&
          ref.read(inspectorProvider).tab != InspectorTab.changes) {
        _refreshGitStatusForSession(sessionId);
      }
    } else if (includeTopBarGit) {
      _refreshGitStatusForSession(sessionId);
    }
  }

  void _refreshGitStatusForSession(String sessionId) {
    final session = ref.read(sessionsProvider).selectedSession;
    if (session == null ||
        session.id != sessionId ||
        session.workspaceId == null ||
        session.workspaceMissing) {
      return;
    }
    unawaited(
      ref
          .read(inspectorProvider.notifier)
          .loadGitStatus(
            session.workspaceId,
            sessionId: session.id,
            silentError: true,
          ),
    );
  }

  void _updateSessionState(
    String sessionId,
    SessionChatState Function(SessionChatState) update,
  ) {
    _putSessionState(sessionId, update(state.forSession(sessionId)));
  }

  void _putSessionState(String sessionId, SessionChatState next) {
    final map = Map<String, SessionChatState>.from(state.bySession);
    map[sessionId] = next;
    state = ChatState(bySession: map);
  }

  void forgetSession(String id) {
    _detailRequests.remove(id);
    _resolvedApprovalIds.remove(id);
    _stopRequests.remove(id);
    state = ChatState(
      bySession: Map<String, SessionChatState>.from(state.bySession)
        ..remove(id),
    );
  }

  Future<void> loadSession(String sessionId) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    final request = Object();
    _detailRequests[sessionId] = request;
    final queueAtRequest = state.forSession(sessionId).queue;
    final approvalIdsAtRequest = state
        .forSession(sessionId)
        .pendingApprovals
        .map((approval) => approval.approvalId)
        .toSet();
    _updateSessionState(sessionId, (chat) => chat.copyWith(loading: true));
    try {
      final data = await api.getJson('/api/sessions/$sessionId');
      if (!ref.mounted || _detailRequests[sessionId] != request) return;
      if (ref.read(runtimeApiProvider) == api) {
        _applyDetailPayload(
          data,
          approvalIdsAtRequest: approvalIdsAtRequest,
          queueAtRequest: queueAtRequest,
        );
      } else {
        _updateSessionState(sessionId, (chat) => chat.copyWith(loading: false));
      }
    } catch (_) {
      if (ref.mounted && _detailRequests[sessionId] == request) {
        _updateSessionState(sessionId, (chat) => chat.copyWith(loading: false));
      }
    } finally {
      if (_detailRequests[sessionId] == request) {
        _detailRequests.remove(sessionId);
      }
    }
  }

  SessionSummary _applyDetailPayload(
    Map<String, dynamic> data, {
    Set<String>? approvalIdsAtRequest,
    SessionQueueSnapshot? queueAtRequest,
  }) {
    final session = SessionSummary.fromJson(
      data['session'] as Map<String, dynamic>,
    );
    _putSessionState(
      session.id,
      mergeSessionDetailState(
        data,
        session: session,
        existing: state.forSession(session.id),
        approvalIdsAtRequest: approvalIdsAtRequest,
        queueAtRequest: queueAtRequest,
        resolvedApprovalIds: _resolvedApprovalIds[session.id] ?? const {},
      ),
    );
    return session;
  }

  Future<String> submitDraft({
    String? thinkingLevel,
    List<ComposerAttachment>? attachments,
    List<String>? fileRefs,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    final sessionsState = ref.read(sessionsProvider);
    final draft = sessionsState.draft;
    final submissionAttachments = attachments ?? draft.attachments;
    final submissionFileRefs = fileRefs ?? draft.fileRefs;
    final submissionThinkingLevel = thinkingLevel ?? draft.thinkingLevel;
    final data = await api.postJson('/api/sessions/submit', {
      'text': draft.text,
      if (submissionAttachments.isNotEmpty)
        'attachments': submissionAttachments
            .map((item) => item.toJson())
            .toList(),
      if (submissionFileRefs.isNotEmpty) 'fileRefs': submissionFileRefs,
      if (draft.workspaceId != null) 'workspaceId': draft.workspaceId,
      if (draft.assistantId != null) 'assistantId': draft.assistantId,
      if (draft.modelProvider != null) 'modelProvider': draft.modelProvider,
      if (draft.modelId != null) 'modelId': draft.modelId,
      'thinkingLevel': ?submissionThinkingLevel,
      if (draft.approvalPolicy != null) 'approvalPolicy': draft.approvalPolicy,
    });
    final session = _applyDetailPayload(data);
    ref
        .read(sessionsProvider.notifier)
        .acceptSubmittedDraft(draft, sessionsState.selectedSessionId, session);
    return session.id;
  }

  Future<void> sendMessage(
    String sessionId,
    String text, {
    bool replaceSelection = false,
    String? modelProvider,
    String? modelId,
    String? thinkingLevel,
    String? approvalPolicy,
    List<ComposerAttachment>? attachments,
    List<String>? fileRefs,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.postJson('/api/sessions/$sessionId/messages', {
      'text': text,
      if (replaceSelection || modelProvider != null)
        'modelProvider': modelProvider,
      if (replaceSelection || modelId != null) 'modelId': modelId,
      if (replaceSelection || thinkingLevel != null)
        'thinkingLevel': thinkingLevel,
      'approvalPolicy': ?approvalPolicy,
      if (attachments != null && attachments.isNotEmpty)
        'attachments': attachments.map((item) => item.toJson()).toList(),
      if (fileRefs != null && fileRefs.isNotEmpty) 'fileRefs': fileRefs,
    });
    _updateSessionState(
      sessionId,
      (chat) =>
          chat.copyWith(clearCompactionError: true, contextOverflow: false),
    );
  }

  Future<String> queueMessage(
    String sessionId,
    String text,
    QueueDelivery delivery,
  ) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    final data = await api.postJson('/api/sessions/$sessionId/queue', {
      'text': text,
      'mode': delivery.wire,
    });
    return data['disposition'] as String;
  }

  Future<List<String>> retrieveQueue(String sessionId) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    final data = await api.postJson('/api/sessions/$sessionId/queue/retrieve');
    return (data['messages'] as List<dynamic>).cast<String>();
  }

  Future<bool> compactSession(String sessionId, {String? instructions}) async {
    final api = ref.read(runtimeApiProvider);
    _updateSessionState(
      sessionId,
      (chat) => chat.copyWith(compacting: true, clearCompactionError: true),
    );
    try {
      if (api == null) throw StateError(runtimeNotConnectedMessage);
      await api.postJson('/api/sessions/$sessionId/compact', {
        if (instructions != null && instructions.trim().isNotEmpty)
          'instructions': instructions.trim(),
      }, const Duration(seconds: 60));
    } catch (error) {
      _updateSessionState(
        sessionId,
        (chat) => chat.copyWith(compacting: false, compactionError: '$error'),
      );
      return false;
    }
    _updateSessionState(
      sessionId,
      (chat) => chat.copyWith(
        compacting: false,
        clearCompactionError: true,
        contextOverflow: false,
      ),
    );
    await loadSession(sessionId);
    if (ref.read(sessionsProvider).selectedSessionId == sessionId) {
      await ref.read(inspectorProvider.notifier).loadContext(sessionId);
    }
    return true;
  }

  Future<void> retryLastUserMessage(String sessionId) async {
    final payload = buildRetryUserPayload(state.forSession(sessionId).messages);
    if (payload == null) return;
    await sendMessage(
      sessionId,
      payload.text,
      attachments: payload.attachments,
    );
  }

  Future<void> stopSession(String sessionId) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    if (!_stopRequests.add(sessionId)) return;
    try {
      // Runtime events distinguish an accepted stop from a stopped task.
      await api.postJson('/api/sessions/$sessionId/stop');
    } finally {
      _stopRequests.remove(sessionId);
    }
  }

  Future<void> resolveApproval(
    String sessionId,
    String approvalId,
    String decision, {
    String? reason,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.postJson('/api/sessions/$sessionId/approvals/$approvalId', {
      'decision': decision,
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    });
  }

  Future<String> forkSession(String sessionId) =>
      _openDerivedSession('/api/sessions/$sessionId/fork');

  Future<String> continueInWorkspace(
    String sessionId,
    String workspaceId, {
    bool archiveSource = false,
  }) => _openDerivedSession('/api/sessions/$sessionId/continue-in-workspace', {
    'workspaceId': workspaceId,
    'archiveSource': archiveSource,
  });

  Future<String> _openDerivedSession(
    String path, [
    Map<String, Object?> body = const {},
  ]) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    final data = await api.postJson(path, body);
    final created = _applyDetailPayload(data);
    final notifier = ref.read(sessionsProvider.notifier);
    await notifier.refresh();
    notifier.selectSession(created.id);
    return created.id;
  }
}
