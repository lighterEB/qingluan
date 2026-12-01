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

String thinkingLevelLabel(AppLocalizations l10n, String level) {
  return switch (level) {
    'off' => l10n.thinkingOff,
    'minimal' => l10n.thinkingMinimal,
    'low' => l10n.thinkingLow,
    'medium' => l10n.thinkingMedium,
    'high' => l10n.thinkingHigh,
    'xhigh' => l10n.thinkingXHigh,
    _ => level,
  };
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
      configured: json['configured'] as bool? ?? false,
      authSource: json['authSource'] as String?,
      modelCount: json['modelCount'] as int? ?? 0,
      lastCheck: rawCheck is Map<String, dynamic>
          ? ProviderCheckInfo.fromJson(rawCheck)
          : null,
    );
  }
}

class ModelItem {
  const ModelItem({
    required this.providerId,
    required this.modelId,
    required this.name,
    required this.api,
    required this.isCustom,
    required this.enabled,
    required this.available,
    required this.reasoning,
    this.supportsImages = false,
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
  final bool reasoning;
  final bool supportsImages;
  final List<String> thinkingLevels;
  final int contextWindow;
  final int maxTokens;

  String get key => '$providerId::$modelId';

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
      reasoning: json['reasoning'] as bool? ?? false,
      supportsImages: json['supportsImages'] as bool? ?? false,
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
