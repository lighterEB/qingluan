import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/runtime/runtime_api_client.dart';
import '../../core/runtime/runtime_models.dart';
import '../../core/runtime/runtime_providers.dart';

class GlobalPromptsData {
  const GlobalPromptsData({
    this.appendSystem = '',
    this.appendSystemPath = '',
    this.systemOverride = '',
    this.systemOverridePath = '',
    this.personalRules = '',
    this.personalRulesPath = '',
  });

  final String appendSystem;
  final String appendSystemPath;
  final String systemOverride;
  final String systemOverridePath;
  final String personalRules;
  final String personalRulesPath;

  factory GlobalPromptsData.fromJson(Map<String, dynamic> json) {
    return GlobalPromptsData(
      appendSystem: json['appendSystem'] as String? ?? '',
      appendSystemPath: json['appendSystemPath'] as String? ?? '',
      systemOverride: json['systemOverride'] as String? ?? '',
      systemOverridePath: json['systemOverridePath'] as String? ?? '',
      personalRules: json['personalRules'] as String? ?? '',
      personalRulesPath: json['personalRulesPath'] as String? ?? '',
    );
  }
}

class PromptTemplateItem {
  const PromptTemplateItem({
    required this.name,
    required this.command,
    required this.description,
    this.argumentHint,
    required this.content,
    required this.scope,
    required this.filePath,
    required this.editable,
  });

  final String name;
  final String command;
  final String description;
  final String? argumentHint;
  final String content;
  final String scope;
  final String filePath;
  final bool editable;

  factory PromptTemplateItem.fromJson(Map<String, dynamic> json) {
    return PromptTemplateItem(
      name: json['name'] as String? ?? '',
      command: json['command'] as String? ?? '',
      description: json['description'] as String? ?? '',
      argumentHint: json['argumentHint'] as String?,
      content: json['content'] as String? ?? '',
      scope: json['scope'] as String? ?? 'user',
      filePath: json['filePath'] as String? ?? '',
      editable: json['editable'] as bool? ?? false,
    );
  }
}

class PromptLayerItem {
  const PromptLayerItem({
    required this.kind,
    required this.label,
    this.sourcePath,
    required this.content,
    required this.charCount,
  });

  final String kind;
  final String label;
  final String? sourcePath;
  final String content;
  final int charCount;

  factory PromptLayerItem.fromJson(Map<String, dynamic> json) {
    return PromptLayerItem(
      kind: json['kind'] as String? ?? '',
      label: json['label'] as String? ?? '',
      sourcePath: json['sourcePath'] as String?,
      content: json['content'] as String? ?? '',
      charCount: json['charCount'] as int? ?? 0,
    );
  }
}

class PromptPreviewData {
  const PromptPreviewData({
    this.layers = const [],
    this.composedPreview = '',
    this.totalChars = 0,
  });

  final List<PromptLayerItem> layers;
  final String composedPreview;
  final int totalChars;

  factory PromptPreviewData.fromJson(Map<String, dynamic> json) {
    return PromptPreviewData(
      layers: (json['layers'] as List<dynamic>? ?? const [])
          .map((e) => PromptLayerItem.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      composedPreview: json['composedPreview'] as String? ?? '',
      totalChars: json['totalChars'] as int? ?? 0,
    );
  }
}

enum PromptsLoadStatus { loading, loaded, failed }

class PromptsState {
  const PromptsState({
    this.global = const GlobalPromptsData(),
    this.templates = const [],
    this.preview = const PromptPreviewData(),
    this.loadStatus = PromptsLoadStatus.loading,
    this.errorMessage,
  });

  final GlobalPromptsData global;
  final List<PromptTemplateItem> templates;
  final PromptPreviewData preview;
  final PromptsLoadStatus loadStatus;
  final String? errorMessage;

  bool get isLoaded => loadStatus == PromptsLoadStatus.loaded;

  PromptsState copyWith({
    GlobalPromptsData? global,
    List<PromptTemplateItem>? templates,
    PromptPreviewData? preview,
    PromptsLoadStatus? loadStatus,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PromptsState(
      global: global ?? this.global,
      templates: templates ?? this.templates,
      preview: preview ?? this.preview,
      loadStatus: loadStatus ?? this.loadStatus,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final promptsProvider = NotifierProvider<PromptsNotifier, PromptsState>(
  PromptsNotifier.new,
);

class PromptsNotifier extends Notifier<PromptsState> {
  String? _previewWorkspaceId;
  String? _previewAssistantId;
  int _refreshGeneration = 0;

  @override
  PromptsState build() {
    final api = ref.watch(runtimeApiProvider);
    if (api != null) {
      Future.microtask(() => refresh());
    }
    return const PromptsState();
  }

  Future<void> refresh({String? workspaceId, String? assistantId}) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    final generation = ++_refreshGeneration;
    if (workspaceId != null) _previewWorkspaceId = workspaceId;
    if (assistantId != null) _previewAssistantId = assistantId;
    state = state.copyWith(
      loadStatus: PromptsLoadStatus.loading,
      clearError: true,
    );
    final queryParts = <String>[
      if (_previewWorkspaceId != null && _previewWorkspaceId!.isNotEmpty)
        'workspaceId=${Uri.encodeQueryComponent(_previewWorkspaceId!)}',
      if (_previewAssistantId != null && _previewAssistantId!.isNotEmpty)
        'assistantId=${Uri.encodeQueryComponent(_previewAssistantId!)}',
    ];
    final previewQuery = queryParts.isEmpty ? '' : '?${queryParts.join('&')}';
    final tplQuery =
        _previewWorkspaceId != null && _previewWorkspaceId!.isNotEmpty
        ? '?workspaceId=${Uri.encodeQueryComponent(_previewWorkspaceId!)}'
        : '';

    try {
      final results = await Future.wait([
        api.getJson('/api/prompts/global'),
        api.getJson('/api/prompts/templates$tplQuery'),
        api.getJson('/api/prompts/preview$previewQuery'),
      ]);
      if (!_isCurrent(api, generation)) return;
      state = state.copyWith(
        global: GlobalPromptsData.fromJson(
          results[0]['global'] as Map<String, dynamic>? ?? const {},
        ),
        templates: (results[1]['templates'] as List<dynamic>? ?? const [])
            .map((e) => PromptTemplateItem.fromJson(e as Map<String, dynamic>))
            .toList(growable: false),
        preview: PromptPreviewData.fromJson(
          results[2]['preview'] as Map<String, dynamic>? ?? const {},
        ),
        loadStatus: PromptsLoadStatus.loaded,
        clearError: true,
      );
    } catch (error) {
      if (!_isCurrent(api, generation)) return;
      state = state.copyWith(
        loadStatus: PromptsLoadStatus.failed,
        errorMessage: '$error',
      );
    }
  }

  bool _isCurrent(RuntimeApiClient api, int generation) {
    return ref.mounted &&
        generation == _refreshGeneration &&
        ref.read(runtimeApiProvider) == api;
  }

  Future<void> setPreviewContext({
    String? workspaceId,
    String? assistantId,
  }) async {
    _previewWorkspaceId = workspaceId;
    _previewAssistantId = assistantId;
    await refresh();
  }

  Future<void> saveGlobal({
    String? appendSystem,
    String? personalRules,
    String? systemOverride,
  }) async {
    if (!state.isLoaded) {
      throw StateError('提示词尚未加载完成，无法保存');
    }
    final payload = <String, String>{
      'appendSystem': ?appendSystem,
      'personalRules': ?personalRules,
      'systemOverride': ?systemOverride,
    };
    if (payload.isEmpty) return;
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.putJson('/api/prompts/global', payload);
    await refresh();
  }

  Future<void> saveTemplate({
    required String name,
    required String description,
    required String argumentHint,
    required String content,
    required bool isEdit,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    if (isEdit) {
      await api.putJson('/api/prompts/templates/${Uri.encodeComponent(name)}', {
        'description': description,
        'argumentHint': argumentHint,
        'content': content,
      });
    } else {
      await api.postJson('/api/prompts/templates', {
        'name': name,
        'description': description,
        'argumentHint': argumentHint,
        'content': content,
      });
    }
    await refresh();
  }

  Future<void> deleteTemplate(String name) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.delete('/api/prompts/templates/${Uri.encodeComponent(name)}');
    await refresh();
  }
}
