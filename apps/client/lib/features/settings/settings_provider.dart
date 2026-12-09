import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/runtime/runtime_models.dart';
import '../../core/runtime/runtime_providers.dart';
import '../workspace/workspace_provider.dart';
import 'settings_models.dart';

final settingsBundleProvider =
    NotifierProvider<SettingsBundleNotifier, SettingsBundle>(
      SettingsBundleNotifier.new,
    );

class SettingsBundleNotifier extends Notifier<SettingsBundle> {
  @override
  SettingsBundle build() {
    final api = ref.watch(runtimeApiProvider);
    if (api != null) {
      Future.microtask(refreshAll);
    }
    return const SettingsBundle();
  }

  Future<void> refreshAll() async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    final results = await Future.wait([
      api.getJson('/api/providers'),
      api.getJson('/api/models'),
      api.getJson('/api/settings'),
      api.getJson('/api/diagnostics'),
    ]);

    final providers = (results[0]['providers'] as List<dynamic>? ?? const [])
        .map((e) => ProviderItem.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    final models = (results[1]['models'] as List<dynamic>? ?? const [])
        .map((e) => ModelItem.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    final settings = RuntimeSettingsData.fromJson(
      results[2]['settings'] as Map<String, dynamic>? ?? const {},
    );
    final diagnostics = RuntimeDiagnosticsData.fromJson(
      results[3]['diagnostics'] as Map<String, dynamic>? ?? const {},
    );
    state = SettingsBundle(
      providers: providers,
      models: models,
      settings: settings,
      diagnostics: diagnostics,
    );
  }

  Future<void> addCustomProvider({
    required String id,
    required String name,
    required String apiType,
    required String baseUrl,
    String? apiKey,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.postJson('/api/providers', {
      'id': id,
      'name': name,
      'api': apiType,
      'baseUrl': baseUrl,
      if (apiKey != null && apiKey.trim().isNotEmpty) 'apiKey': apiKey.trim(),
    });
    await refreshAll();
  }

  Future<void> updateProvider(
    String providerId, {
    String? name,
    String? apiType,
    String? baseUrl,
    bool? enabled,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.patchJson('/api/providers/$providerId', {
      'name': ?name,
      'api': ?apiType,
      'baseUrl': ?baseUrl,
      'enabled': ?enabled,
    });
    await refreshAll();
  }

  Future<void> deleteProvider(String providerId) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.delete('/api/providers/$providerId');
    await refreshAll();
  }

  Future<void> setApiKey(String providerId, String apiKey) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.putJson('/api/providers/$providerId/api-key', {'apiKey': apiKey});
    await refreshAll();
  }

  Future<void> removeApiKey(String providerId) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.delete('/api/providers/$providerId/api-key');
    await refreshAll();
  }

  Future<ProviderCheckInfo> checkConnection(String providerId) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    final res = await api.postJson('/api/providers/$providerId/check');
    await refreshAll();
    return ProviderCheckInfo.fromJson(res['result'] as Map<String, dynamic>);
  }

  Future<void> addCustomModel(
    String providerId, {
    required String id,
    required String name,
    required bool reasoning,
    bool supportsImages = false,
    required List<String> thinkingLevels,
    required int contextWindow,
    required int maxTokens,
    bool edit = false,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    final body = <String, dynamic>{
      'id': id,
      'name': name,
      'reasoning': reasoning,
      'supportsImages': supportsImages,
      'thinkingLevels': thinkingLevels,
      'contextWindow': contextWindow,
      'maxTokens': maxTokens,
    };
    if (edit) {
      await api.putJson(
        '/api/models/${Uri.encodeComponent(providerId)}/${Uri.encodeComponent(id)}',
        body,
      );
    } else {
      await api.postJson(
        '/api/providers/${Uri.encodeComponent(providerId)}/models',
        body,
      );
    }
    await refreshAll();
  }

  Future<void> setModelEnabled(
    String providerId,
    String modelId,
    bool enabled,
  ) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.patchJson(
      '/api/models/${Uri.encodeComponent(providerId)}/${Uri.encodeComponent(modelId)}',
      {'enabled': enabled},
    );
    await refreshAll();
  }

  Future<void> deleteCustomModel(String providerId, String modelId) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.delete(
      '/api/models/${Uri.encodeComponent(providerId)}/${Uri.encodeComponent(modelId)}',
    );
    await refreshAll();
  }

  Future<void> updateAppSettings({
    Map<String, dynamic>? defaultModel,
    String? defaultThinkingLevel,
    String? approvalPolicy,
    String? projectResourcePolicy,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.patchJson('/api/settings', {
      'defaultModel': ?defaultModel,
      'defaultThinkingLevel': ?defaultThinkingLevel,
      'approvalPolicy': ?approvalPolicy,
      'projectResourcePolicy': ?projectResourcePolicy,
    });
    await refreshAll();
    if (projectResourcePolicy != null) {
      await ref.read(workspacesProvider.notifier).refresh();
    }
  }
}
