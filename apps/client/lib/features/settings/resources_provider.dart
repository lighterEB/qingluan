import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/runtime/runtime_models.dart';
import '../../core/runtime/runtime_providers.dart';
import '../session/session_provider.dart';
import 'resource_models.dart';

class ResourcesState {
  const ResourcesState({
    this.catalog = const ResourceCatalog(),
    this.loading = true,
    this.reloadMessage,
  });

  final ResourceCatalog catalog;
  final bool loading;
  final String? reloadMessage;

  ResourcesState copyWith({
    ResourceCatalog? catalog,
    bool? loading,
    String? reloadMessage,
    bool clearReloadMessage = false,
  }) {
    return ResourcesState(
      catalog: catalog ?? this.catalog,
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
  @override
  ResourcesState build() {
    final api = ref.watch(runtimeApiProvider);
    ref.watch(
      sessionsProvider.select((sessions) => sessions.activeWorkspaceId),
    );
    if (api != null) Future.microtask(refresh);
    return const ResourcesState();
  }

  String? get _workspaceId => ref.read(sessionsProvider).activeWorkspaceId;

  Future<void> refresh() async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    final workspaceId = _workspaceId;
    final data = await api.getJson(
      workspaceId == null
          ? '/api/resources'
          : '/api/resources?workspaceId=$workspaceId',
    );
    if (!ref.mounted ||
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

  Future<void> install({
    required String source,
    required String scope,
    bool? local,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.postJson('/api/resources/install', {
      'source': source,
      'scope': scope,
      'workspaceId': ?_workspaceId,
      'local': ?local,
    });
    await refresh();
  }

  Future<void> remove({required String source, required String scope}) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.postJson('/api/resources/remove', {
      'source': source,
      'scope': scope,
      'workspaceId': ?_workspaceId,
    });
    await refresh();
  }

  Future<void> toggle({
    required ResourceItem item,
    required bool enabled,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.postJson('/api/resources/toggle', {
      'kind': item.kind,
      'path': item.path,
      'enabled': enabled,
      'scope': item.scope,
      'workspaceId': ?_workspaceId,
    });
    await refresh();
  }

  Future<void> reload() async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    final data = await api.postJson('/api/resources/reload');
    final reloaded = data['reloaded'] as bool? ?? false;
    state = state.copyWith(
      reloadMessage: reloaded ? 'reloaded' : 'busy:${data['activeTasks']}',
    );
    await refresh();
  }
}
