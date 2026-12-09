import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/runtime/runtime_models.dart';
import '../../core/runtime/runtime_providers.dart';
import '../inspector/inspector_provider.dart';
import '../chat/attachment_models.dart';
import '../chat/chat_provider.dart';
import 'session_models.dart';
import 'session_composer_drafts.dart';

typedef SessionReadingAnchor = ({String messageId, double offset});

class SessionsState {
  const SessionsState({
    this.sessions = const [],
    this.selectedSessionId,
    this.draft = DraftState.empty,
    this.searchQuery = '',
    this.sidebarCollapsed = false,
    this.inspectorOpen = false,
    this.scrollOffsets = const {},
    this.readingAnchors = const {},
  });

  final List<SessionSummary> sessions;
  final String? selectedSessionId;
  final DraftState draft;
  final String searchQuery;
  final bool sidebarCollapsed;
  final bool inspectorOpen;
  final Map<String, double> scrollOffsets;
  final Map<String, SessionReadingAnchor> readingAnchors;

  SessionSummary? get selectedSession {
    final id = selectedSessionId;
    if (id == null) return null;
    for (final s in sessions) {
      if (s.id == id) return s;
    }
    return null;
  }

  String? get activeWorkspaceId {
    final session = selectedSession;
    return session == null ? draft.workspaceId : session.workspaceId;
  }

  SessionsState copyWith({
    List<SessionSummary>? sessions,
    String? selectedSessionId,
    bool clearSelectedSession = false,
    DraftState? draft,
    String? searchQuery,
    bool? sidebarCollapsed,
    bool? inspectorOpen,
    Map<String, double>? scrollOffsets,
    Map<String, SessionReadingAnchor>? readingAnchors,
  }) {
    return SessionsState(
      sessions: sessions ?? this.sessions,
      selectedSessionId: clearSelectedSession
          ? null
          : (selectedSessionId ?? this.selectedSessionId),
      draft: draft ?? this.draft,
      searchQuery: searchQuery ?? this.searchQuery,
      sidebarCollapsed: sidebarCollapsed ?? this.sidebarCollapsed,
      inspectorOpen: inspectorOpen ?? this.inspectorOpen,
      scrollOffsets: scrollOffsets ?? this.scrollOffsets,
      readingAnchors: readingAnchors ?? this.readingAnchors,
    );
  }
}

final sessionsProvider = NotifierProvider<SessionsNotifier, SessionsState>(
  SessionsNotifier.new,
);

class SessionsNotifier extends Notifier<SessionsState> {
  final _latestStatusEvents = <String, _SessionStatusSnapshot>{};
  final _sessionStatusRevisions = <String, int>{};
  int _refreshGeneration = 0;

  @override
  SessionsState build() => const SessionsState();

  Future<void> refresh() async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    final generation = ++_refreshGeneration;
    final revisionsAtStart = Map<String, int>.from(_sessionStatusRevisions);
    final Map<String, dynamic> data;
    try {
      data = await api.getJson('/api/sessions');
    } on Exception {
      // The previous client can close an in-flight read on disconnect or exit.
      if (!ref.mounted || ref.read(runtimeApiProvider) != api) return;
      rethrow;
    }
    if (!ref.mounted ||
        ref.read(runtimeApiProvider) != api ||
        generation != _refreshGeneration) {
      return;
    }
    final raw = data['sessions'] as List<dynamic>? ?? const [];
    final list = raw
        .map((e) => SessionSummary.fromJson(e as Map<String, dynamic>))
        .map((session) {
          final revision = _sessionStatusRevisions[session.id] ?? 0;
          if (revision == (revisionsAtStart[session.id] ?? 0)) return session;
          final latest = _latestStatusEvents[session.id];
          return latest == null
              ? session
              : session.copyWith(
                  status: latest.status,
                  errorMessage: latest.errorMessage,
                  clearError: latest.errorMessage == null,
                );
        })
        .toList(growable: false);
    final selected = state.selectedSessionId;
    final exists = selected != null && list.any((s) => s.id == selected);
    state = state.copyWith(
      sessions: list,
      clearSelectedSession: selected != null && !exists,
    );
  }

  void selectSession(String sessionId) {
    state = state.copyWith(selectedSessionId: sessionId);
  }

  void startNewDraft({String? workspaceId, bool clearWorkspace = false}) {
    final nextWorkspaceId = clearWorkspace
        ? null
        : (workspaceId ?? state.draft.workspaceId);
    state = state.copyWith(
      clearSelectedSession: true,
      draft: _draftForWorkspace(nextWorkspaceId),
    );
  }

  void updateDraftText(String text) {
    state = state.copyWith(draft: state.draft.copyWith(text: text));
  }

  void updateDraftWorkspace(String? workspaceId) {
    state = state.copyWith(draft: _draftForWorkspace(workspaceId));
  }

  DraftState _draftForWorkspace(String? workspaceId) {
    final draft = state.draft;
    if (workspaceId == draft.workspaceId) return draft;
    return draft.copyWith(
      workspaceId: workspaceId,
      clearWorkspace: workspaceId == null,
      fileRefs: const [],
      clearApprovalPolicy: draft.approvalPolicy == 'full_access',
    );
  }

  void addDraftAttachment(ComposerAttachment attachment) {
    final attachments = state.draft.attachments;
    if (attachments.any((item) => item.id == attachment.id)) return;
    if (attachments.length >= attachmentCountLimit) {
      throw const ComposerAttachmentException(
        AttachmentValidationError.tooManyAttachments,
      );
    }
    final totalSize = attachments.fold<int>(
      attachment.size,
      (total, item) => total + item.size,
    );
    if (totalSize > attachmentTotalBytesLimit) {
      throw const ComposerAttachmentException(
        AttachmentValidationError.totalTooLarge,
      );
    }
    state = state.copyWith(
      draft: state.draft.copyWith(attachments: [...attachments, attachment]),
    );
  }

  void removeDraftAttachment(String attachmentId) {
    final attachments = state.draft.attachments
        .where((item) => item.id != attachmentId)
        .toList(growable: false);
    if (attachments.length == state.draft.attachments.length) return;
    state = state.copyWith(
      draft: state.draft.copyWith(attachments: attachments),
    );
  }

  void addDraftFileRef(String fileRef) {
    final fileRefs = state.draft.fileRefs;
    if (fileRefs.contains(fileRef)) return;
    if (fileRefs.length >= fileReferenceLimit) {
      throw const ComposerAttachmentException(
        AttachmentValidationError.tooManyFileReferences,
      );
    }
    state = state.copyWith(
      draft: state.draft.copyWith(fileRefs: [...fileRefs, fileRef]),
    );
  }

  void removeDraftFileRef(String fileRef) {
    final fileRefs = state.draft.fileRefs
        .where((path) => path != fileRef)
        .toList(growable: false);
    if (fileRefs.length == state.draft.fileRefs.length) return;
    state = state.copyWith(draft: state.draft.copyWith(fileRefs: fileRefs));
  }

  void acceptSubmittedDraft(
    DraftState submittedDraft,
    String? submittedSelectedSessionId,
    SessionSummary session,
  ) {
    final currentDraft = state.draft;
    final hasNewDraftChanges =
        !identical(currentDraft, submittedDraft) ||
        state.selectedSessionId != submittedSelectedSessionId;
    final latest = _latestStatusEvents[session.id];
    final accepted = latest != null
        ? session.copyWith(
            status: latest.status,
            errorMessage: latest.errorMessage,
            clearError: latest.errorMessage == null,
          )
        : session;
    final sessions = [
      accepted,
      ...state.sessions.where((item) => item.id != session.id),
    ];
    final usedFullAccess =
        submittedDraft.approvalPolicy == 'full_access' &&
        currentDraft.approvalPolicy == 'full_access';
    if (hasNewDraftChanges) {
      state = state.copyWith(
        sessions: sessions,
        draft: usedFullAccess
            ? currentDraft.copyWith(clearApprovalPolicy: true)
            : currentDraft,
      );
      return;
    }
    state = state.copyWith(
      sessions: sessions,
      selectedSessionId: session.id,
      draft: currentDraft.copyWith(
        text: '',
        attachments: const [],
        fileRefs: const [],
        clearApprovalPolicy: usedFullAccess,
      ),
    );
  }

  void updateDraftModel(String? providerId, String? modelId) {
    state = state.copyWith(
      draft: (providerId == null || modelId == null)
          ? state.draft.copyWith(clearModel: true)
          : state.draft.copyWith(modelProvider: providerId, modelId: modelId),
    );
  }

  void updateDraftAssistant(String? assistantId) {
    state = state.copyWith(
      draft: assistantId == null
          ? state.draft.copyWith(clearAssistant: true)
          : state.draft.copyWith(assistantId: assistantId),
    );
  }

  void updateDraftThinking(String? level) {
    state = state.copyWith(
      draft: level == null
          ? state.draft.copyWith(clearThinking: true)
          : state.draft.copyWith(thinkingLevel: level),
    );
  }

  void updateDraftApprovalPolicy(String? approvalPolicy) {
    state = state.copyWith(
      draft: approvalPolicy == null
          ? state.draft.copyWith(clearApprovalPolicy: true)
          : state.draft.copyWith(approvalPolicy: approvalPolicy),
    );
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void toggleSidebar() {
    state = state.copyWith(sidebarCollapsed: !state.sidebarCollapsed);
  }

  void setInspectorOpen(bool open) {
    state = state.copyWith(inspectorOpen: open);
  }

  void saveScrollOffset(
    String key,
    double offset, {
    SessionReadingAnchor? anchor,
    bool followLatest = false,
  }) {
    if (followLatest &&
        !state.scrollOffsets.containsKey(key) &&
        !state.readingAnchors.containsKey(key)) {
      return;
    }
    if (!followLatest &&
        state.scrollOffsets[key] == offset &&
        state.readingAnchors[key] == anchor) {
      return;
    }
    final offsets = Map<String, double>.from(state.scrollOffsets);
    final anchors = Map<String, SessionReadingAnchor>.from(
      state.readingAnchors,
    );
    if (followLatest) {
      offsets.remove(key);
      anchors.remove(key);
    } else {
      offsets[key] = offset;
      if (anchor == null) {
        anchors.remove(key);
      } else {
        anchors[key] = anchor;
      }
    }
    state = state.copyWith(scrollOffsets: offsets, readingAnchors: anchors);
  }

  void applyStatusEvent({
    required String sessionId,
    required SessionRunStatus status,
    String? errorMessage,
  }) {
    _latestStatusEvents[sessionId] = _SessionStatusSnapshot(
      status: status,
      errorMessage: errorMessage,
    );
    _sessionStatusRevisions[sessionId] =
        (_sessionStatusRevisions[sessionId] ?? 0) + 1;
    final next = state.sessions
        .map(
          (s) => s.id == sessionId
              ? s.copyWith(
                  status: status,
                  errorMessage: errorMessage,
                  clearError: errorMessage == null,
                )
              : s,
        )
        .toList(growable: false);
    state = state.copyWith(sessions: next);
  }

  Future<SessionSummary> renameSession(String id, String title) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    final data = await api.patchJson('/api/sessions/$id', {'title': title});
    final updated = SessionSummary.fromJson(
      data['session'] as Map<String, dynamic>,
    );
    state = state.copyWith(
      sessions: state.sessions
          .map((s) => s.id == id ? updated : s)
          .toList(growable: false),
    );
    return updated;
  }

  Future<void> setArchived(String id, bool archived) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.patchJson('/api/sessions/$id', {'archived': archived});
    await refresh();
  }

  Future<void> updateSessionApprovalPolicy(
    String sessionId,
    String approvalPolicy,
  ) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.patchJson('/api/sessions/$sessionId', {
      'approvalPolicy': approvalPolicy,
    });
    await refresh();
    final sessionsState = state;
    if (sessionsState.inspectorOpen &&
        sessionsState.selectedSessionId == sessionId) {
      await ref.read(inspectorProvider.notifier).loadContext(sessionId);
    }
  }

  Future<void> updateSessionAssistant(String id, String? assistantId) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.patchJson('/api/sessions/$id', {'assistantId': assistantId});
    await refresh();
    if (state.inspectorOpen && state.selectedSessionId == id) {
      await ref.read(inspectorProvider.notifier).loadContext(id);
    }
  }

  Future<void> deleteSession(String id, {bool archivedOnly = false}) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.delete(
      '/api/sessions/$id${archivedOnly ? '?archivedOnly=true' : ''}',
    );
    if (!ref.mounted || ref.read(runtimeApiProvider) != api) return;
    _refreshGeneration++;
    ref.read(chatProvider.notifier).forgetSession(id);
    ref.read(sessionComposerDraftsProvider).remove(id);
    _latestStatusEvents.remove(id);
    _sessionStatusRevisions.remove(id);
    final wasSelected = state.selectedSessionId == id;
    final offsets = Map<String, double>.from(state.scrollOffsets)..remove(id);
    final anchors = Map<String, SessionReadingAnchor>.from(state.readingAnchors)
      ..remove(id);
    state = state.copyWith(
      scrollOffsets: offsets,
      readingAnchors: anchors,
      sessions: state.sessions.where((s) => s.id != id).toList(growable: false),
      clearSelectedSession: wasSelected,
    );
  }
}

class _SessionStatusSnapshot {
  const _SessionStatusSnapshot({required this.status, this.errorMessage});

  final SessionRunStatus status;
  final String? errorMessage;
}
