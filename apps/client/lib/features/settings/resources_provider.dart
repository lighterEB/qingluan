import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/runtime/runtime_models.dart';
import '../../core/runtime/runtime_providers.dart';
import '../session/session_provider.dart';
import 'assistants_provider.dart';
import 'resource_models.dart';

class ResourcesState {
  const ResourcesState({
    this.catalog = const ResourceCatalog(),
    this.loading = true,
    this.reloadMessage,
    this.mutating = false,
    this.pendingReload = false,
  });

  final ResourceCatalog catalog;
  final bool loading;
  final String? reloadMessage;
  final bool mutating;
  final bool pendingReload;

  ResourcesState copyWith({
    ResourceCatalog? catalog,
    bool? loading,
    String? reloadMessage,
    bool clearReloadMessage = false,
    bool? mutating,
    bool? pendingReload,
  }) {
    return ResourcesState(
      catalog: catalog ?? this.catalog,
      mutating: mutating ?? this.mutating,
      pendingReload: pendingReload ?? this.pendingReload,
      loading: loading ?? this.loading,
      reloadMessage: clearReloadMessage
          ? null
          : (reloadMessage ?? this.reloadMessage),
    );
  }
}

final resourcesProvider = NotifierProvider<ResourcesNotifier, ResourcesState>(
  ResourcesNotifier.new,
);

class ResourcesNotifier extends Notifier<ResourcesState> {
  int _refreshGeneration = 0;

  @override
  ResourcesState build() {
    final api = ref.watch(runtimeApiProvider);
    ref.watch(
      sessionsProvider.select((sessions) => sessions.activeWorkspaceId),
    );
    _refreshGeneration += 1;
    if (api != null) Future.microtask(refresh);
    return const ResourcesState();
  }

  String? get _workspaceId => ref.read(sessionsProvider).activeWorkspaceId;

  Future<void> refresh() async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    final workspaceId = _workspaceId;
    final generation = ++_refreshGeneration;
    final data = await api.getJson(
      workspaceId == null
          ? '/api/resources'
          : '/api/resources?workspaceId=${Uri.encodeQueryComponent(workspaceId)}',
    );
    if (!ref.mounted ||
        _refreshGeneration != generation ||
        ref.read(runtimeApiProvider) != api ||
        _workspaceId != workspaceId) {
      return;
    }
    state = state.copyWith(
      catalog: ResourceCatalog.fromJson(
        data['resources'] as Map<String, dynamic>? ?? const {},
      ),
      loading: false,
    );
  }

  Future<void> _mutate(
    Future<void> Function() action, {
    bool requiresReload = true,
  }) async {
    if (state.mutating) throw StateError('正在更新资源，请稍后重试');
    state = state.copyWith(mutating: true, clearReloadMessage: true);
    try {
      await action();
      if (!ref.mounted) return;
      state = state.copyWith(
        pendingReload: requiresReload || state.pendingReload,
      );
      await refresh();
      await ref.read(assistantsProvider.notifier).refresh();
    } finally {
      if (ref.mounted) state = state.copyWith(mutating: false);
    }
  }

  Future<void> install({
    required String source,
    required String scope,
    bool? local,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await _mutate(() async {
      await api.postJson('/api/resources/install', {
        'source': source,
        'scope': scope,
        'workspaceId': ?_workspaceId,
        'local': ?local,
      }, const Duration(minutes: 10));
    }, requiresReload: false);
  }

  Future<void> remove({required String source, required String scope}) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await _mutate(() async {
      await api.postJson('/api/resources/remove', {
        'source': source,
        'scope': scope,
        'workspaceId': ?_workspaceId,
      }, const Duration(minutes: 10));
    }, requiresReload: false);
  }

  Future<void> importFile({
    required String kind,
    required String path,
    required String scope,
  }) async {
    await _changeFile('import-file', kind: kind, path: path, scope: scope);
  }

  Future<void> removeFile(ResourceItem item) async {
    await _changeFile(
      'remove-file',
      kind: item.kind,
      path: item.path,
      scope: item.scope,
    );
  }

  Future<void> _changeFile(
    String action, {
    required String kind,
    required String path,
    required String scope,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await _mutate(() async {
      await api.postJson('/api/resources/$action', {
        'kind': kind,
        'path': path,
        'scope': scope,
        'workspaceId': ?_workspaceId,
      });
    }, requiresReload: false);
  }

  Future<void> onReloaded() async {
    state = state.copyWith(pendingReload: false, reloadMessage: 'reloaded');
    if (state.mutating) return;
    await refresh();
    await ref.read(assistantsProvider.notifier).refresh();
  }

  Future<void> toggle({
    required ResourceItem item,
    required bool enabled,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await _mutate(() async {
      await api.postJson('/api/resources/toggle', {
        'kind': item.kind,
        'path': item.path,
        'source': item.source,
        'enabled': enabled,
        'scope': item.scope,
        'workspaceId': ?_workspaceId,
      });
    });
  }

  Future<void> reload() async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    final data = await api.postJson('/api/resources/reload');
    final reloaded = data['reloaded'] as bool? ?? false;
    state = state.copyWith(
      reloadMessage: reloaded ? 'reloaded' : 'busy:${data['activeTasks']}',
      pendingReload: reloaded ? false : state.pendingReload,
    );
    await refresh();
    await ref.read(assistantsProvider.notifier).refresh();
  }
}
