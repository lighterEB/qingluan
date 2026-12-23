import '../../core/runtime/runtime_models.dart';
import '../../l10n/generated/app_localizations.dart';

const providerApiOptions = <String>[
  'openai-completions',
  'openai-responses',
  'anthropic-messages',
  'google-generative-ai',
];

String runtimeConnectionLabel(
  AppLocalizations l10n,
  RuntimeConnectionPhase phase,
) {
  return switch (phase) {
    RuntimeConnectionPhase.connected => l10n.connConnected,
    RuntimeConnectionPhase.starting => l10n.connConnecting,
    RuntimeConnectionPhase.reconnecting => l10n.connReconnecting,
    RuntimeConnectionPhase.error => l10n.connDisconnected,
  };
}

typedef ModelSelection = ({String providerId, String modelId});

String encodeModelSelection(String providerId, String modelId) {
  return '$providerId::$modelId';
}

ModelSelection? parseModelSelection(String? encoded) {
  if (encoded == null) return null;
  final separatorIndex = encoded.indexOf('::');
  if (separatorIndex <= 0 || separatorIndex + 2 >= encoded.length) {
    return null;
  }
  return (
    providerId: encoded.substring(0, separatorIndex),
    modelId: encoded.substring(separatorIndex + 2),
  );
}

String thinkingLevelLabel(AppLocalizations l10n, String level) {
  return switch (level) {
    'off' => l10n.thinkingOff,
    'minimal' => l10n.thinkingMinimal,
    'low' => l10n.thinkingLow,
    'medium' => l10n.thinkingMedium,
    'high' => l10n.thinkingHigh,
    'xhigh' => l10n.thinkingXHigh,
    'max' => l10n.thinkingMax,
    _ => level,
  };
}

class DiscoveredModel {
  const DiscoveredModel({
    required this.id,
    required this.name,
    this.contextWindow,
    this.maxTokens,
    this.reasoning,
    this.supportsImages,
  });

  final String id;
  final String name;
  final int? contextWindow;
  final int? maxTokens;
  final bool? reasoning;
  final bool? supportsImages;

  bool get hasCapabilities =>
      contextWindow != null ||
      maxTokens != null ||
      reasoning != null ||
      supportsImages != null;

  factory DiscoveredModel.fromJson(Map<String, dynamic> json) {
    final capabilities = json['capabilities'] as Map<String, dynamic>?;
    return DiscoveredModel(
      id: json['id'] as String,
      name: json['name'] as String,
      contextWindow: capabilities?['contextWindow'] as int?,
      maxTokens: capabilities?['maxTokens'] as int?,
      reasoning: capabilities?['reasoning'] as bool?,
      supportsImages: capabilities?['supportsImages'] as bool?,
    );
  }
}

class DirectoryRefreshResult {
  const DirectoryRefreshResult({
    required this.models,
    required this.refreshedAt,
    required this.missingCount,
  });
  final List<DiscoveredModel> models;
  final String refreshedAt;
  final int missingCount;

  factory DirectoryRefreshResult.fromJson(Map<String, dynamic> json) =>
      DirectoryRefreshResult(
        models: (json['models'] as List<dynamic>)
            .map(
              (model) =>
                  DiscoveredModel.fromJson(model as Map<String, dynamic>),
            )
            .toList(growable: false),
        refreshedAt: json['refreshedAt'] as String,
        missingCount: json['missingCount'] as int,
      );
}

class ModelCheckInfo {
  const ModelCheckInfo({
    required this.ok,
    required this.latencyMs,
    required this.message,
  });
  final bool ok;
  final int latencyMs;
  final String message;

  factory ModelCheckInfo.fromJson(Map<String, dynamic> json) => ModelCheckInfo(
    ok: json['ok'] as bool,
    latencyMs: json['latencyMs'] as int,
    message: json['message'] as String,
  );
}

class ProviderCheckInfo {
  const ProviderCheckInfo({
    required this.ok,
    this.statusCode,
    required this.latencyMs,
    required this.message,
    required this.checkedAt,
  });

  final bool ok;
  final int? statusCode;
  final int latencyMs;
  final String message;
  final String checkedAt;

  factory ProviderCheckInfo.fromJson(Map<String, dynamic> json) {
    return ProviderCheckInfo(
      ok: json['ok'] as bool? ?? false,
      statusCode: json['statusCode'] as int?,
      latencyMs: json['latencyMs'] as int? ?? 0,
      message: json['message'] as String? ?? '',
      checkedAt: json['checkedAt'] as String? ?? '',
    );
  }
}

class ProviderItem {
  const ProviderItem({
    required this.id,
    required this.name,
    required this.isCustom,
    required this.enabled,
    this.api,
    this.baseUrl,
    this.directoryProtocol,
    this.directoryRefreshedAt,
    required this.configured,
    this.authSource,
    required this.modelCount,
    this.lastCheck,
  });

  final String id;
  final String name;
  final bool isCustom;
  final bool enabled;
  final String? api;
  final String? baseUrl;
  final String? directoryProtocol;
  final String? directoryRefreshedAt;

  String get effectiveDirectoryProtocol =>
      directoryProtocol ??
      (api == 'anthropic-messages' ? 'anthropic' : 'openai');
  final bool configured;
  final String? authSource;
  final int modelCount;
  final ProviderCheckInfo? lastCheck;

  factory ProviderItem.fromJson(Map<String, dynamic> json) {
    final rawCheck = json['lastCheck'];
    return ProviderItem(
      id: json['id'] as String,
      name: json['name'] as String? ?? json['id'] as String,
      isCustom: json['isCustom'] as bool? ?? false,
      enabled: json['enabled'] as bool? ?? true,
      api: json['api'] as String?,
      baseUrl: json['baseUrl'] as String?,
      directoryProtocol: json['directoryProtocol'] as String?,
      directoryRefreshedAt: json['directoryRefreshedAt'] as String?,
      configured: json['configured'] as bool? ?? false,
      authSource: json['authSource'] as String?,
      modelCount: json['modelCount'] as int? ?? 0,
      lastCheck: rawCheck is Map<String, dynamic>
          ? ProviderCheckInfo.fromJson(rawCheck)
          : null,
    );
  }
}

class CatalogReference {
  const CatalogReference({
    required this.providerId,
    required this.reasoning,
    required this.supportsImages,
    required this.contextWindow,
    required this.maxTokens,
    required this.thinkingLevels,
    required this.thinkingLevelMap,
  });

  final String providerId;
  final bool reasoning;
  final bool supportsImages;
  final int contextWindow;
  final int maxTokens;
  final List<String> thinkingLevels;
  final Map<String, String> thinkingLevelMap;

  factory CatalogReference.fromJson(Map<String, dynamic> json) =>
      CatalogReference(
        providerId: json['providerId'] as String,
        reasoning: json['reasoning'] as bool,
        supportsImages: json['supportsImages'] as bool,
        contextWindow: json['contextWindow'] as int,
        maxTokens: json['maxTokens'] as int,
        thinkingLevels: List<String>.from(json['thinkingLevels'] as List),
        thinkingLevelMap: Map<String, String>.from(
          json['thinkingLevelMap'] as Map? ?? const {},
        ),
      );
}

String capabilitySourceLabel(AppLocalizations l10n, ModelItem model) =>
    switch (model.capabilitySource) {
      'pi' => l10n.capabilitySourcePi,
      'directory' => l10n.capabilitySourceDirectory,
      'unconfirmed' => l10n.capabilitySourceUnconfirmed,
      _ => l10n.capabilitySourceManual,
    };

class ModelItem {
  const ModelItem({
    required this.providerId,
    required this.modelId,
    required this.name,
    required this.api,
    required this.isCustom,
    required this.enabled,
    required this.available,
    this.managed = true,
    required this.reasoning,
    this.supportsImages = false,
    this.discovered = false,
    this.directoryMissing = false,
    this.capabilitySource = 'manual',
    this.catalogReference,
    this.thinkingLevelMap = const {},
    this.compat = const {},
    required this.thinkingLevels,
    required this.contextWindow,
    required this.maxTokens,
  });

  final String providerId;
  final String modelId;
  final String name;
  final String api;
  final bool isCustom;
  final bool enabled;
  final bool available;
  final bool managed;
  final bool reasoning;
  final bool supportsImages;
  final bool discovered;
  final bool directoryMissing;
  final String capabilitySource;
  final CatalogReference? catalogReference;
  final Map<String, String> thinkingLevelMap;
  final Map<String, dynamic> compat;
  final List<String> thinkingLevels;
  final int contextWindow;
  final int maxTokens;

  String get key => encodeModelSelection(providerId, modelId);

  factory ModelItem.fromJson(Map<String, dynamic> json) {
    final levels = (json['thinkingLevels'] as List<dynamic>? ?? const ['off'])
        .map((e) => e.toString())
        .toList(growable: false);
    return ModelItem(
      providerId: json['providerId'] as String,
      modelId: json['modelId'] as String,
      name: json['name'] as String? ?? json['modelId'] as String,
      api: json['api'] as String? ?? 'openai-completions',
      isCustom: json['isCustom'] as bool? ?? false,
      enabled: json['enabled'] as bool? ?? true,
      available: json['available'] as bool? ?? false,
      managed: json['managed'] as bool? ?? true,
      reasoning: json['reasoning'] as bool? ?? false,
      supportsImages: json['supportsImages'] as bool? ?? false,
      discovered: json['discovered'] as bool? ?? false,
      directoryMissing: json['directoryMissing'] as bool? ?? false,
      capabilitySource:
          json['capabilitySource'] as String? ??
          ((json['isCustom'] as bool? ?? false) ? 'manual' : 'pi'),
      catalogReference: json['catalogReference'] == null
          ? null
          : CatalogReference.fromJson(
              json['catalogReference'] as Map<String, dynamic>,
            ),
      thinkingLevelMap: Map<String, String>.from(
        json['thinkingLevelMap'] as Map? ?? const {},
      ),
      compat: Map<String, dynamic>.from(json['compat'] as Map? ?? const {}),
      thinkingLevels: levels,
      contextWindow: json['contextWindow'] as int? ?? 128000,
      maxTokens: json['maxTokens'] as int? ?? 8192,
    );
  }
}

class RuntimeSettingsData {
  const RuntimeSettingsData({
    this.defaultModelMode = 'auto',
    this.defaultModelProvider,
    this.defaultModelId,
    this.defaultThinkingLevel = 'medium',
    this.approvalPolicy = 'always',
    this.projectResourcePolicy = 'ask',
  });

  final String defaultModelMode;
  final String? defaultModelProvider;
  final String? defaultModelId;
  final String defaultThinkingLevel;
  final String approvalPolicy;
  final String projectResourcePolicy;

  factory RuntimeSettingsData.fromJson(Map<String, dynamic> json) {
    final dm = json['defaultModel'] as Map<String, dynamic>? ?? const {};
    return RuntimeSettingsData(
      defaultModelMode: dm['mode'] as String? ?? 'auto',
      defaultModelProvider: dm['providerId'] as String?,
      defaultModelId: dm['modelId'] as String?,
      defaultThinkingLevel: json['defaultThinkingLevel'] as String? ?? 'medium',
      approvalPolicy: json['approvalPolicy'] as String? ?? 'always',
      projectResourcePolicy: json['projectResourcePolicy'] as String? ?? 'ask',
    );
  }
}

class RuntimeDiagnosticsData {
  const RuntimeDiagnosticsData({
    required this.connected,
    required this.runMode,
    required this.activeTasks,
    required this.availableModels,
    required this.appVersion,
    required this.piVersion,
    required this.pid,
  });

  final bool connected;
  final String runMode;
  final int activeTasks;
  final int availableModels;
  final String appVersion;
  final String? piVersion;
  final int pid;

  factory RuntimeDiagnosticsData.fromJson(Map<String, dynamic> json) {
    return RuntimeDiagnosticsData(
      connected: json['connected'] as bool? ?? false,
      runMode: json['runMode'] as String? ?? 'local',
      activeTasks: json['activeTasks'] as int? ?? 0,
      availableModels: json['availableModels'] as int? ?? 0,
      appVersion: json['appVersion'] as String? ?? '',
      piVersion: json['piVersion'] as String?,
      pid: json['pid'] as int? ?? 0,
    );
  }
}

class SettingsBundle {
  const SettingsBundle({
    this.providers = const [],
    this.models = const [],
    this.settings = const RuntimeSettingsData(),
    this.diagnostics,
  });

  final List<ProviderItem> providers;
  final List<ModelItem> models;
  final RuntimeSettingsData settings;
  final RuntimeDiagnosticsData? diagnostics;

  List<ModelItem> get availableModels =>
      models.where((m) => m.available).toList(growable: false);
}
