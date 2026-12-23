import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/runtime/runtime_providers.dart';
import '../session/session_provider.dart';
import 'inspector_models.dart';
import 'html_artifact.dart';
import 'subagents_provider.dart';

enum InspectorTab { changes, files, context, subagents, artifact }

enum _InspectorRead {
  gitStatus,
  diff,
  files,
  preview,
  context,
  contextPreview,
  artifact,
}

class InspectorState {
  const InspectorState({
    this.tab = InspectorTab.changes,
    this.width = 400,
    this.gitStatus,
    this.selectedDiff,
    this.files = const [],
    this.fileFilter = '',
    this.selectedPreview,
    this.selectedArtifact,
    this.contextData,
    this.selectedContextFilePreview,
    this.loading = false,
    this.error,
  });

  final InspectorTab tab;
  final double width;
  final GitStatusData? gitStatus;
  final GitDiffData? selectedDiff;
  final List<WorkspaceFileItem> files;
  final String fileFilter;
  final FilePreviewData? selectedPreview;
  final HtmlArtifact? selectedArtifact;
  final SessionContextData? contextData;
  final ContextFilePreviewData? selectedContextFilePreview;
  final bool loading;
  final String? error;

  InspectorState copyWith({
    InspectorTab? tab,
    double? width,
    GitStatusData? gitStatus,
    bool clearGit = false,
    GitDiffData? selectedDiff,
    bool clearDiff = false,
    List<WorkspaceFileItem>? files,
    String? fileFilter,
    FilePreviewData? selectedPreview,
    bool clearPreview = false,
    HtmlArtifact? selectedArtifact,
    bool clearArtifact = false,
    SessionContextData? contextData,
    bool clearContext = false,
    ContextFilePreviewData? selectedContextFilePreview,
    bool clearContextFilePreview = false,
    bool? loading,
    String? error,
    bool clearError = false,
  }) {
    return InspectorState(
      tab: tab ?? this.tab,
      width: width ?? this.width,
      gitStatus: clearGit ? null : (gitStatus ?? this.gitStatus),
      selectedDiff: clearDiff ? null : (selectedDiff ?? this.selectedDiff),
      files: files ?? this.files,
      fileFilter: fileFilter ?? this.fileFilter,
      selectedPreview: clearPreview
          ? null
          : (selectedPreview ?? this.selectedPreview),
      selectedArtifact: clearArtifact
          ? null
          : (selectedArtifact ?? this.selectedArtifact),
      contextData: clearContext ? null : (contextData ?? this.contextData),
      selectedContextFilePreview: clearContextFilePreview
          ? null
          : (selectedContextFilePreview ?? this.selectedContextFilePreview),
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final inspectorProvider = NotifierProvider<InspectorNotifier, InspectorState>(
  InspectorNotifier.new,
);

class InspectorNotifier extends Notifier<InspectorState> {
  final _requests = <_InspectorRead, Object>{};
  (String, String?)? _loadedGitScope;
  (String, String?)? _inFlightGitScope;

  @override
  InspectorState build() {
    ref.listen(
      sessionsProvider.select(
        (s) => (
          s.activeWorkspaceId,
          s.selectedSessionId,
          s.selectedSession?.workspaceMissing ?? false,
        ),
      ),
      (previous, next) {
        final workspaceChanged = previous?.$1 != next.$1;
        // Git turn changes and context belong to the selected session;
        // the file tree and file previews belong to its workspace.
        _requests.remove(_InspectorRead.gitStatus);
        _requests.remove(_InspectorRead.diff);
        _requests.remove(_InspectorRead.context);
        _requests.remove(_InspectorRead.contextPreview);
        _requests.remove(_InspectorRead.artifact);
        _loadedGitScope = null;
        _inFlightGitScope = null;
        if (workspaceChanged) {
          _requests.remove(_InspectorRead.files);
          _requests.remove(_InspectorRead.preview);
        }
        state = state.copyWith(
          clearGit: true,
          clearDiff: true,
          clearContext: true,
          clearContextFilePreview: true,
          clearArtifact: true,
          tab: state.tab == InspectorTab.artifact ? InspectorTab.files : null,
          files: workspaceChanged ? const [] : null,
          clearPreview: workspaceChanged,
          loading: false,
          clearError: true,
        );
        final inspectorOpen = ref.read(sessionsProvider).inspectorOpen;
        if (inspectorOpen) {
          unawaited(refreshActiveTab());
        }
        final workspaceId = next.$1;
        final sessionId = next.$2;
        final workspaceMissing = next.$3;
        if (sessionId != null &&
            !workspaceMissing &&
            ref.read(appearanceProvider).showUsage &&
            (!inspectorOpen || state.tab != InspectorTab.context)) {
          unawaited(loadContext(sessionId, silent: true));
        }
        if (workspaceId != null &&
            sessionId != null &&
            !workspaceMissing &&
            (!inspectorOpen || state.tab != InspectorTab.changes)) {
          unawaited(
            loadGitStatus(
              workspaceId,
              sessionId: sessionId,
              force: false,
              silentError: true,
            ),
          );
        }
      },
    );
    return const InspectorState();
  }

  void setTab(InspectorTab tab) {
    state = state.copyWith(tab: tab, clearError: true);
  }

  void setWidth(double width) {
    state = state.copyWith(width: width.clamp(300.0, 620.0));
  }

  void setFileFilter(String filter) {
    state = state.copyWith(fileFilter: filter);
  }

  Future<void> refreshActiveTab() async {
    final sessionsState = ref.read(sessionsProvider);
    final session = sessionsState.selectedSession;
    final workspaceId = sessionsState.activeWorkspaceId;

    switch (state.tab) {
      case InspectorTab.changes:
        await loadGitStatus(workspaceId, sessionId: session?.id);
      case InspectorTab.files:
        await loadFiles(workspaceId);
      case InspectorTab.context:
        await loadContext(session?.id);
      case InspectorTab.subagents:
        await ref.read(subagentsProvider.notifier).refresh(session?.id);
      case InspectorTab.artifact:
        break;
    }
  }

  Future<void> loadGitStatus(
    String? workspaceId, {
    String? sessionId,
    bool force = true,
    bool silentError = false,
  }) async {
    if (workspaceId == null) return;
    final scope = (workspaceId, sessionId);
    if (!force && (_inFlightGitScope == scope || _loadedGitScope == scope)) {
      return;
    }
    _inFlightGitScope = scope;
    final query = sessionId != null ? '?sessionId=$sessionId' : '';
    GitDiffData? refreshTarget;
    try {
      await _read(
        _InspectorRead.gitStatus,
        '/api/workspaces/$workspaceId/git/status$query',
        (data) {
          _loadedGitScope = scope;
          _requests.remove(_InspectorRead.diff);
          final nextStatus = GitStatusData.fromJson(
            data['status'] as Map<String, dynamic>,
          );
          final existingDiff = state.selectedDiff;
          final inspectorShowsChanges =
              ref.read(sessionsProvider).inspectorOpen &&
              state.tab == InspectorTab.changes;
          final stillValid =
              existingDiff != null &&
              nextStatus.isGitRepo &&
              nextStatus.containsDiffTarget(
                existingDiff.path,
                existingDiff.staged,
              );
          if (stillValid && inspectorShowsChanges) {
            refreshTarget = existingDiff;
          }
          return state.copyWith(
            gitStatus: nextStatus,
            clearDiff:
                existingDiff != null && (!stillValid || !inspectorShowsChanges),
          );
        },
        silentError: silentError,
      );
    } finally {
      if (_inFlightGitScope == scope) _inFlightGitScope = null;
    }
    final target = refreshTarget;
    if (target != null && ref.mounted && _loadedGitScope == scope) {
      await loadDiff(workspaceId, target.path, staged: target.staged);
    }
  }

  Future<void> loadDiff(
    String workspaceId,
    String path, {
    bool staged = false,
  }) async {
    final encoded = Uri.encodeQueryComponent(path);
    await _read(
      _InspectorRead.diff,
      '/api/workspaces/$workspaceId/git/diff?path=$encoded&staged=$staged',
      (data) => state.copyWith(
        selectedDiff: GitDiffData.fromJson(
          data['diff'] as Map<String, dynamic>,
          staged: staged,
        ),
      ),
    );
  }

  Future<void> loadFiles(String? workspaceId) async {
    if (workspaceId == null) return;
    final q = state.fileFilter.trim();
    final query = q.isEmpty ? '' : '?q=${Uri.encodeQueryComponent(q)}';
    await _read(
      _InspectorRead.files,
      '/api/workspaces/$workspaceId/files$query',
      (data) => state.copyWith(
        files: (data['entries'] as List<dynamic>? ?? const [])
            .map((e) => WorkspaceFileItem.fromJson(e as Map<String, dynamic>))
            .toList(growable: false),
      ),
    );
  }

  Future<void> loadFilePreview(String workspaceId, String path) async {
    final encoded = Uri.encodeQueryComponent(path);
    await _read(
      _InspectorRead.preview,
      '/api/workspaces/$workspaceId/file-content?path=$encoded',
      (data) => state.copyWith(
        selectedPreview: FilePreviewData.fromJson(
          data['preview'] as Map<String, dynamic>,
        ),
      ),
    );
  }

  void openArtifact(HtmlArtifact artifact) {
    _requests.remove(_InspectorRead.artifact);
    state = state.copyWith(
      tab: InspectorTab.artifact,
      selectedArtifact: artifact,
      loading: false,
      clearError: true,
    );
    ref.read(sessionsProvider.notifier).setInspectorOpen(true);
  }

  Future<void> refreshArtifact() async {
    final current = state.selectedArtifact;
    final workspaceId = current?.workspaceId;
    final path = current?.path;
    if (current == null || workspaceId == null || path == null) return;
    final encoded = Uri.encodeQueryComponent(path);
    await _read(
      _InspectorRead.artifact,
      '/api/workspaces/$workspaceId/file-content?path=$encoded',
      (data) {
        final preview = FilePreviewData.fromJson(
          data['preview'] as Map<String, dynamic>,
        );
        if (preview.isBinary) {
          return state.copyWith(
            clearArtifact: true,
            tab: InspectorTab.files,
            selectedPreview: preview,
          );
        }
        return state.copyWith(
          selectedArtifact: HtmlArtifact(
            title: preview.path,
            source: preview.content ?? '',
            workspaceId: workspaceId,
            path: preview.path,
            truncated: preview.truncated,
          ),
          selectedPreview: preview,
        );
      },
    );
  }

  Future<void> loadContext(String? sessionId, {bool silent = false}) async {
    if (sessionId == null) return;
    await _read(_InspectorRead.context, '/api/sessions/$sessionId/context', (
      data,
    ) {
      _requests.remove(_InspectorRead.contextPreview);
      return state.copyWith(
        contextData: SessionContextData.fromJson(
          data['context'] as Map<String, dynamic>,
        ),
        clearContextFilePreview: true,
      );
    }, silentError: silent);
  }

  Future<void> loadContextFilePreview(String sessionId, String path) async {
    final encoded = Uri.encodeQueryComponent(path);
    await _read(
      _InspectorRead.contextPreview,
      '/api/sessions/$sessionId/context-file?path=$encoded',
      (data) => state.copyWith(
        selectedContextFilePreview: ContextFilePreviewData.fromJson(
          data['file'] as Map<String, dynamic>,
        ),
      ),
    );
  }

  Future<void> _read(
    _InspectorRead kind,
    String path,
    InspectorState Function(Map<String, dynamic>) apply, {
    bool silentError = false,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    final request = Object();
    _requests[kind] = request;
    bool isCurrent() =>
        ref.mounted &&
        _requests[kind] == request &&
        ref.read(runtimeApiProvider) == api;

    state = state.copyWith(
      loading: !silentError ? true : null,
      clearError: !silentError,
    );
    try {
      final data = await api.getJson(path);
      if (isCurrent()) {
        state = apply(data).copyWith(loading: !silentError ? false : null);
      }
    } catch (e) {
      if (isCurrent() && !silentError) {
        state = state.copyWith(loading: false, error: e.toString());
      }
    }
  }

  void clearContextFilePreview() {
    _requests.remove(_InspectorRead.contextPreview);
    state = state.copyWith(clearContextFilePreview: true);
  }
}
