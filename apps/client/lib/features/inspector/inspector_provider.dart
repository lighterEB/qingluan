import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/runtime/runtime_providers.dart';
import '../session/session_provider.dart';
import 'inspector_models.dart';

enum InspectorTab { changes, files, context }

class InspectorState {
  const InspectorState({
    this.tab = InspectorTab.changes,
    this.width = 380,
    this.gitStatus,
    this.selectedDiff,
    this.files = const [],
    this.fileFilter = '',
    this.selectedPreview,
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
  String? _filesWorkspaceId;
  int _filesRequest = 0;
  int _previewRequest = 0;

  @override
  InspectorState build() => const InspectorState();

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
    final session = ref.read(sessionsProvider).selectedSession;
    final draftWs = ref.read(sessionsProvider).draft.workspaceId;
    final workspaceId = session?.workspaceId ?? draftWs;

    switch (state.tab) {
      case InspectorTab.changes:
        await loadGitStatus(workspaceId, sessionId: session?.id);
      case InspectorTab.files:
        await loadFiles(workspaceId);
      case InspectorTab.context:
        await loadContext(session?.id);
    }
  }

  Future<void> loadGitStatus(String? workspaceId, {String? sessionId}) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null || workspaceId == null) {
      state = state.copyWith(clearGit: true, clearDiff: true);
      return;
    }
    state = state.copyWith(loading: true, clearError: true);
    try {
      final query = sessionId != null ? '?sessionId=$sessionId' : '';
      final data = await api.getJson(
        '/api/workspaces/$workspaceId/git/status$query',
      );
      state = state.copyWith(
        loading: false,
        gitStatus: GitStatusData.fromJson(
          data['status'] as Map<String, dynamic>,
        ),
      );
    } catch (e) {
      state = state.copyWith(loading: false, error: e.toString());
    }
  }

  Future<void> loadDiff(
    String workspaceId,
    String path, {
    bool staged = false,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    state = state.copyWith(loading: true, clearError: true);
    try {
      final encoded = Uri.encodeQueryComponent(path);
      final data = await api.getJson(
        '/api/workspaces/$workspaceId/git/diff?path=$encoded&staged=$staged',
      );
      state = state.copyWith(
        loading: false,
        selectedDiff: GitDiffData.fromJson(
          data['diff'] as Map<String, dynamic>,
        ),
      );
    } catch (e) {
      state = state.copyWith(loading: false, error: e.toString());
    }
  }

  Future<void> loadFiles(String? workspaceId) async {
    final request = ++_filesRequest;
    final workspaceChanged = _filesWorkspaceId != workspaceId;
    _filesWorkspaceId = workspaceId;
    if (workspaceChanged) _previewRequest++;

    final api = ref.read(runtimeApiProvider);
    if (api == null || workspaceId == null) {
      state = state.copyWith(
        loading: false,
        files: const [],
        clearPreview: true,
      );
      return;
    }
    state = state.copyWith(
      loading: true,
      clearError: true,
      files: workspaceChanged ? const [] : null,
      clearPreview: workspaceChanged,
    );
    try {
      final q = state.fileFilter.trim();
      final query = q.isEmpty ? '' : '?q=${Uri.encodeQueryComponent(q)}';
      final data = await api.getJson(
        '/api/workspaces/$workspaceId/files$query',
      );
      if (!ref.mounted || request != _filesRequest) return;
      final entries = (data['entries'] as List<dynamic>? ?? const [])
          .map((e) => WorkspaceFileItem.fromJson(e as Map<String, dynamic>))
          .toList(growable: false);
      state = state.copyWith(loading: false, files: entries);
    } catch (e) {
      if (!ref.mounted || request != _filesRequest) return;
      state = state.copyWith(loading: false, error: e.toString());
    }
  }

  Future<void> loadFilePreview(String workspaceId, String path) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    final request = ++_previewRequest;
    state = state.copyWith(loading: true, clearError: true);
    try {
      final encoded = Uri.encodeQueryComponent(path);
      final data = await api.getJson(
        '/api/workspaces/$workspaceId/file-content?path=$encoded',
      );
      if (!ref.mounted || request != _previewRequest) return;
      state = state.copyWith(
        loading: false,
        selectedPreview: FilePreviewData.fromJson(
          data['preview'] as Map<String, dynamic>,
        ),
      );
    } catch (e) {
      if (!ref.mounted || request != _previewRequest) return;
      state = state.copyWith(loading: false, error: e.toString());
    }
  }

  Future<void> loadContext(String? sessionId) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null || sessionId == null) {
      state = state.copyWith(clearContext: true, clearContextFilePreview: true);
      return;
    }
    state = state.copyWith(loading: true, clearError: true);
    try {
      final data = await api.getJson('/api/sessions/$sessionId/context');
      state = state.copyWith(
        loading: false,
        contextData: SessionContextData.fromJson(
          data['context'] as Map<String, dynamic>,
        ),
        clearContextFilePreview: true,
      );
    } catch (e) {
      state = state.copyWith(loading: false, error: e.toString());
    }
  }

  Future<void> loadContextFilePreview(String sessionId, String path) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    state = state.copyWith(loading: true, clearError: true);
    try {
      final encoded = Uri.encodeQueryComponent(path);
      final data = await api.getJson(
        '/api/sessions/$sessionId/context-file?path=$encoded',
      );
      state = state.copyWith(
        loading: false,
        selectedContextFilePreview: ContextFilePreviewData.fromJson(
          data['file'] as Map<String, dynamic>,
        ),
      );
    } catch (e) {
      state = state.copyWith(loading: false, error: e.toString());
    }
  }

  void clearContextFilePreview() {
    state = state.copyWith(clearContextFilePreview: true);
  }
}
