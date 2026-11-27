import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/runtime/runtime_providers.dart';
import 'workspace_models.dart';

final workspacesProvider =
    NotifierProvider<WorkspacesNotifier, List<WorkspaceItem>>(
      WorkspacesNotifier.new,
    );

class WorkspacesNotifier extends Notifier<List<WorkspaceItem>> {
  @override
  List<WorkspaceItem> build() {
    final api = ref.watch(runtimeApiProvider);
    if (api != null) {
      Future.microtask(refresh);
    }
    return const [];
  }

  Future<void> refresh() async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    final data = await api.getJson('/api/workspaces');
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
    if (api == null) throw StateError('运行环境未连接');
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

  Future<void> removeWorkspace(String id) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError('运行环境未连接');
    await api.delete('/api/workspaces/$id');
    state = state.where((w) => w.id != id).toList(growable: false);
  }
}
