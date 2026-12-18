import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/runtime/runtime_models.dart';
import '../../core/runtime/runtime_providers.dart';
import '../inspector/inspector_provider.dart';
import '../session/session_provider.dart';
import 'workspace_models.dart';

final workspacesProvider =
    NotifierProvider<WorkspacesNotifier, List<WorkspaceItem>>(
      WorkspacesNotifier.new,
    );

class WorkspacesNotifier extends Notifier<List<WorkspaceItem>> {
  @override
  List<WorkspaceItem> build() => const [];

  Future<void> refresh() async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    final data = await api.getJson('/api/workspaces');
    if (!ref.mounted || ref.read(runtimeApiProvider) != api) return;
    final raw = (data['workspaces'] as List<dynamic>? ?? const []);
    state = raw
        .map((e) => WorkspaceItem.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<WorkspaceItem> addWorkspace({
    required String path,
    String? name,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    final data = await api.postJson('/api/workspaces', {
      'path': path,
      if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
    });
    final created = WorkspaceItem.fromJson(
      data['workspace'] as Map<String, dynamic>,
    );
    state = [...state, created];
    return created;
  }

  Future<WorkspaceItem> cloneGitWorkspace({
    required String repoUrl,
    required String targetDir,
    String? name,
    String? branch,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    try {
      final data = await api.postJson('/api/workspaces/git/clone', {
        'repoUrl': repoUrl.trim(),
        'targetDir': targetDir.trim(),
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        if (branch != null && branch.trim().isNotEmpty) 'branch': branch.trim(),
      }, const Duration(seconds: 130));
      final created = WorkspaceItem.fromJson(
        data['workspace'] as Map<String, dynamic>,
      );
      state = [...state, created];
      return created;
    } on TimeoutException {
      await refresh();
      final matched = state
          .where((w) => w.path == targetDir.trim())
          .firstOrNull;
      if (matched != null) return matched;
      rethrow;
    }
  }

  Future<WorkspaceItem> createGitWorktree({
    required String repoPath,
    required String targetDir,
    required String branch,
    bool createBranch = false,
    String? name,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    try {
      final data = await api.postJson('/api/workspaces/git/worktree', {
        'repoPath': repoPath.trim(),
        'targetDir': targetDir.trim(),
        'branch': branch.trim(),
        'createBranch': createBranch,
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      }, const Duration(seconds: 130));
      final created = WorkspaceItem.fromJson(
        data['workspace'] as Map<String, dynamic>,
      );
      state = [...state, created];
      return created;
    } on TimeoutException {
      await refresh();
      final matched = state
          .where((w) => w.path == targetDir.trim())
          .firstOrNull;
      if (matched != null) return matched;
      rethrow;
    }
  }

  Future<void> removeWorkspace(String id) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.delete('/api/workspaces/$id');
    state = state.where((w) => w.id != id).toList(growable: false);
    final sessions = ref.read(sessionsProvider);
    if (sessions.draft.workspaceId == id) {
      ref.read(sessionsProvider.notifier).updateDraftWorkspace(null);
    }
  }

  Future<WorkspaceItem> updateTrust(String workspaceId, String decision) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    final data = await api.putJson('/api/workspaces/$workspaceId/trust', {
      'decision': decision,
    });
    final updated = WorkspaceItem.fromJson(
      data['workspace'] as Map<String, dynamic>,
    );
    state = state
        .map((w) => w.id == workspaceId ? updated : w)
        .toList(growable: false);
    final selected = ref.read(sessionsProvider).selectedSession;
    if (selected != null &&
        selected.workspaceId == workspaceId &&
        ref.read(sessionsProvider).inspectorOpen) {
      unawaited(ref.read(inspectorProvider.notifier).refreshActiveTab());
    }
    return updated;
  }
}
