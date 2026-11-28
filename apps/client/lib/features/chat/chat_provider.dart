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
import 'chat_models.dart';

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
        _putSessionState(
          sessionId,
          state.forSession(sessionId).copyWith(contextOverflow: true),
        );
      }
      if (!status.isBusy) {
        unawaited(loadSession(sessionId));
        if (ref.read(sessionsProvider).inspectorOpen &&
            ref.read(sessionsProvider).selectedSessionId == sessionId) {
          unawaited(ref.read(inspectorProvider.notifier).refreshActiveTab());
        }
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
          ref.read(sessionsProvider).inspectorOpen &&
          ref.read(sessionsProvider).selectedSessionId == sessionId) {
        unawaited(ref.read(inspectorProvider.notifier).refreshActiveTab());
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
      if (ref.read(sessionsProvider).inspectorOpen &&
          ref.read(sessionsProvider).selectedSessionId == sessionId) {
        unawaited(ref.read(inspectorProvider.notifier).refreshActiveTab());
      }
    }
  }

  void _putSessionState(String sessionId, SessionChatState next) {
    final map = Map<String, SessionChatState>.from(state.bySession);
    map[sessionId] = next;
    state = ChatState(bySession: map);
  }

  Future<void> loadSession(String sessionId) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    _putSessionState(
      sessionId,
      state.forSession(sessionId).copyWith(loading: true),
    );
    try {
      final data = await api.getJson('/api/sessions/$sessionId');
      _applyDetailPayload(data);
    } catch (_) {
      _putSessionState(
        sessionId,
        state.forSession(sessionId).copyWith(loading: false),
      );
    }
  }

  void _applyDetailPayload(Map<String, dynamic> data) {
    final session = SessionSummary.fromJson(
      data['session'] as Map<String, dynamic>,
    );
    final messages = (data['messages'] as List<dynamic>? ?? const [])
        .map((e) => TimelineMessageItem.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    final approvals = (data['pendingApprovals'] as List<dynamic>? ?? const [])
        .map((e) => PendingApprovalItem.fromJson(e as Map<String, dynamic>))
        .where(
          (approval) =>
              !(_resolvedApprovalIds[session.id]?.contains(
                    approval.approvalId,
                  ) ??
                  false),
        )
        .toList(growable: false);
    final existing = state.forSession(session.id);
    final busy = session.status.isBusy;
    final resolvedMessages = busy
        ? mergeBusyTimelineMessages(messages, existing.messages)
        : messages;
    final resolvedApprovals = busy
        ? mergePendingApprovals(approvals, existing.pendingApprovals)
        : approvals;
    _putSessionState(
      session.id,
      SessionChatState(
        messages: resolvedMessages,
        pendingApprovals: resolvedApprovals,
        retryNotice: busy ? existing.retryNotice : null,
        compacting: existing.compacting,
        compactionNotice: existing.compactionNotice,
        compactionError: existing.compactionError,
        contextOverflow:
            existing.contextOverflow ||
            isContextOverflowErrorMessage(session.errorMessage) ||
            resolvedMessages.any(
              (m) => isContextOverflowErrorMessage(m.errorMessage),
            ),
        loading: false,
      ),
    );
  }

  Future<String> submitDraft({
    List<ComposerAttachment>? attachments,
    List<String>? fileRefs,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError('运行环境未连接');
    final sessionsState = ref.read(sessionsProvider);
    final draft = sessionsState.draft;
    final submissionAttachments = attachments ?? draft.attachments;
    final submissionFileRefs = fileRefs ?? draft.fileRefs;
    final data = await api.postJson('/api/sessions/submit', {
      'text': draft.text,
      if (submissionAttachments.isNotEmpty)
        'attachments': submissionAttachments
            .map((item) => item.toJson())
            .toList(),
      if (submissionFileRefs.isNotEmpty) 'fileRefs': submissionFileRefs,
      if (draft.workspaceId != null) 'workspaceId': draft.workspaceId,
      if (draft.modelProvider != null) 'modelProvider': draft.modelProvider,
      if (draft.modelId != null) 'modelId': draft.modelId,
      if (draft.thinkingLevel != null) 'thinkingLevel': draft.thinkingLevel,
      if (draft.approvalPolicy != null) 'approvalPolicy': draft.approvalPolicy,
    });
    _applyDetailPayload(data);
    final session = SessionSummary.fromJson(
      data['session'] as Map<String, dynamic>,
    );
    ref
        .read(sessionsProvider.notifier)
        .acceptSubmittedDraft(draft, sessionsState.selectedSessionId, session);
    return session.id;
  }

  Future<void> sendMessage(
    String sessionId,
    String text, {
    String? modelProvider,
    String? modelId,
    String? thinkingLevel,
    String? approvalPolicy,
    List<ComposerAttachment>? attachments,
    List<String>? fileRefs,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError('运行环境未连接');
    await api.postJson('/api/sessions/$sessionId/messages', {
      'text': text,
      'modelProvider': ?modelProvider,
      'modelId': ?modelId,
      'thinkingLevel': ?thinkingLevel,
      'approvalPolicy': ?approvalPolicy,
      if (attachments != null && attachments.isNotEmpty)
        'attachments': attachments.map((item) => item.toJson()).toList(),
      if (fileRefs != null && fileRefs.isNotEmpty) 'fileRefs': fileRefs,
    });
    _putSessionState(
      sessionId,
      state
          .forSession(sessionId)
          .copyWith(clearCompactionError: true, contextOverflow: false),
    );
  }

  Future<void> compactSession(String sessionId, {String? instructions}) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError('运行环境未连接');
    _putSessionState(
      sessionId,
      state
          .forSession(sessionId)
          .copyWith(
            compacting: true,
            compactionNotice: '正在压缩上下文…',
            clearCompactionError: true,
          ),
    );
    try {
      await api.postJson('/api/sessions/$sessionId/compact', {
        if (instructions != null && instructions.trim().isNotEmpty)
          'instructions': instructions.trim(),
      }, const Duration(seconds: 60));
      _putSessionState(
        sessionId,
        state
            .forSession(sessionId)
            .copyWith(
              compacting: false,
              clearCompactionNotice: true,
              clearCompactionError: true,
              contextOverflow: false,
            ),
      );
      await loadSession(sessionId);
      if (ref.read(sessionsProvider).selectedSessionId == sessionId) {
        await ref.read(inspectorProvider.notifier).loadContext(sessionId);
      }
    } catch (error) {
      _putSessionState(
        sessionId,
        state
            .forSession(sessionId)
            .copyWith(
              compacting: false,
              clearCompactionNotice: true,
              compactionError: '$error',
            ),
      );
      rethrow;
    }
  }

  Future<void> retryLastUserMessage(String sessionId) async {
    final messages = state.forSession(sessionId).messages;
    for (var i = messages.length - 1; i >= 0; i--) {
      final msg = messages[i];
      if (msg.role == 'user' &&
          (msg.text.trim().isNotEmpty ||
              msg.attachments.any(
                (attachment) =>
                    attachment.kind == 'image' && attachment.imageBytes != null,
              ))) {
        final attachments = <ComposerAttachment>[];
        for (var index = 0; index < msg.attachments.length; index++) {
          final attachment = msg.attachments[index];
          final imageBytes = attachment.kind == 'image'
              ? attachment.imageBytes
              : null;
          if (imageBytes != null) {
            attachments.add(
              ComposerAttachment.fromBytes(
                id: '${msg.id}-$index',
                name: attachment.name,
                mimeType: attachment.mimeType,
                bytes: imageBytes,
              ),
            );
          }
        }
        await sendMessage(sessionId, msg.text, attachments: attachments);
        return;
      }
    }
  }

  Future<void> stopSession(String sessionId) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    ref
        .read(sessionsProvider.notifier)
        .applyStatusEvent(
          sessionId: sessionId,
          status: SessionRunStatus.stopping,
        );
    await api.postJson('/api/sessions/$sessionId/stop');
  }

  Future<void> resolveApproval(
    String sessionId,
    String approvalId,
    String decision, {
    String? reason,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError('运行环境未连接');
    await api.postJson('/api/sessions/$sessionId/approvals/$approvalId', {
      'decision': decision,
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    });
  }

  Future<String> forkSession(String sessionId) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError('运行环境未连接');
    final data = await api.postJson('/api/sessions/$sessionId/fork', {});
    _applyDetailPayload(data);
    final forked = SessionSummary.fromJson(
      data['session'] as Map<String, dynamic>,
    );
    final notifier = ref.read(sessionsProvider.notifier);
    await notifier.refresh();
    notifier.selectSession(forked.id);
    return forked.id;
  }

  Future<String> continueInWorkspace(
    String sessionId,
    String workspaceId, {
    bool archiveSource = false,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError('运行环境未连接');
    final data = await api.postJson(
      '/api/sessions/$sessionId/continue-in-workspace',
      {'workspaceId': workspaceId, 'archiveSource': archiveSource},
    );
    _applyDetailPayload(data);
    final created = SessionSummary.fromJson(
      data['session'] as Map<String, dynamic>,
    );
    final notifier = ref.read(sessionsProvider.notifier);
    await notifier.refresh();
    notifier.selectSession(created.id);
    return created.id;
  }
}
