import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/runtime/runtime_models.dart';
import '../../core/runtime/runtime_providers.dart';

class McpServerItem {
  const McpServerItem({
    required this.name,
    required this.scope,
    required this.transport,
    required this.enabled,
    required this.exposure,
    required this.description,
    this.command,
    this.args = const [],
    this.url,
    this.timeout = 60,
    this.protocol = 'auto',
    this.configPath = '',
    this.toolExposure = const {},
  });

  final String name;
  final String scope;
  final String transport;
  final bool enabled;
  final String exposure;
  final String description;
  final String? command;
  final List<String> args;
  final String? url;
  final int timeout;
  final String protocol;
  final String configPath;
  final Map<String, String> toolExposure;

  Map<String, dynamic> toMutableConfig({
    bool? enabledOverride,
    String? exposureOverride,
    Map<String, String>? toolExposureOverride,
  }) {
    return {
      'enabled': enabledOverride ?? enabled,
      'exposure': exposureOverride ?? exposure,
      'description': description,
      if (transport == 'stdio') ...{
        'command': command ?? '',
        'args': args,
      } else ...{
        'url': url ?? '',
        'protocol': protocol,
      },
      'timeout': timeout,
      'toolExposure': toolExposureOverride ?? toolExposure,
    };
  }

  factory McpServerItem.fromJson(Map<String, dynamic> json) {
    final rawTools = json['toolExposure'] as Map<String, dynamic>? ?? const {};
    return McpServerItem(
      name: json['name'] as String? ?? '',
      scope: json['scope'] as String? ?? 'user',
      transport: json['transport'] as String? ?? 'stdio',
      enabled: json['enabled'] as bool? ?? true,
      exposure: json['exposure'] as String? ?? 'codemode',
      description: json['description'] as String? ?? '',
      command: json['command'] as String?,
      args: (json['args'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      url: json['url'] as String?,
      timeout: (json['timeout'] as num?)?.toInt() ?? 60,
      protocol: json['protocol'] as String? ?? 'auto',
      configPath: json['configPath'] as String? ?? '',
      toolExposure: {
        for (final entry in rawTools.entries) entry.key: entry.value.toString(),
      },
    );
  }
}

class McpSettingsData {
  const McpSettingsData({
    this.autoEnableCodemode = true,
    this.codemodeMode = 'on',
    this.codemodeInlineBudget = 0,
  });

  final bool autoEnableCodemode;
  final String codemodeMode;
  final int codemodeInlineBudget;

  factory McpSettingsData.fromJson(Map<String, dynamic> json) {
    return McpSettingsData(
      autoEnableCodemode: json['autoEnableCodemode'] as bool? ?? true,
      codemodeMode: json['codemodeMode'] as String? ?? 'on',
      codemodeInlineBudget:
          (json['codemodeInlineBudget'] as num?)?.toInt() ?? 0,
    );
  }
}

class McpProbeResult {
  const McpProbeResult({
    required this.ok,
    required this.latencyMs,
    this.serverName,
    this.tools = const [],
    this.error,
  });

  final bool ok;
  final int latencyMs;
  final String? serverName;
  final List<String> tools;
  final String? error;

  factory McpProbeResult.fromJson(Map<String, dynamic> json) {
    return McpProbeResult(
      ok: json['ok'] as bool? ?? false,
      latencyMs: (json['latencyMs'] as num?)?.toInt() ?? 0,
      serverName: json['serverName'] as String?,
      tools: (json['tools'] as List<dynamic>? ?? const [])
          .map((e) => (e as Map<String, dynamic>)['name']?.toString() ?? '')
          .where((n) => n.isNotEmpty)
          .toList(growable: false),
      error: json['error'] as String?,
    );
  }
}

class McpState {
  const McpState({
    this.servers = const [],
    this.settings = const McpSettingsData(),
    this.probeByServer = const {},
    this.probingServers = const {},
  });

  final List<McpServerItem> servers;
  final McpSettingsData settings;
  final Map<String, McpProbeResult> probeByServer;
  final Set<String> probingServers;

  McpState copyWith({
    List<McpServerItem>? servers,
    McpSettingsData? settings,
    Map<String, McpProbeResult>? probeByServer,
    Set<String>? probingServers,
  }) {
    return McpState(
      servers: servers ?? this.servers,
      settings: settings ?? this.settings,
      probeByServer: probeByServer ?? this.probeByServer,
      probingServers: probingServers ?? this.probingServers,
    );
  }
}

final mcpProvider = NotifierProvider<McpNotifier, McpState>(McpNotifier.new);

class McpNotifier extends Notifier<McpState> {
  @override
  McpState build() {
    final api = ref.watch(runtimeApiProvider);
    if (api != null) {
      Future.microtask(refresh);
    }
    return const McpState();
  }

  Future<void> refresh() async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    final data = await api.getJson('/api/mcp/servers');
    final servers = (data['servers'] as List<dynamic>? ?? const [])
        .map((e) => McpServerItem.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    final settings = McpSettingsData.fromJson(
      data['settings'] as Map<String, dynamic>? ?? const {},
    );
    state = state.copyWith(servers: servers, settings: settings);
  }

  Future<void> saveServer({
    required String name,
    required Map<String, dynamic> config,
    String scope = 'user',
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.putJson('/api/mcp/servers/${Uri.encodeComponent(name)}', {
      'scope': scope,
      'config': config,
    });
    await refresh();
  }

  Future<void> deleteServer(String name, {String scope = 'user'}) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.delete(
      '/api/mcp/servers/${Uri.encodeComponent(name)}?scope=$scope',
    );
    await refresh();
  }

  Future<List<String>> importJson(String rawJson) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    final resp = await api.postJson('/api/mcp/import', {
      'scope': 'user',
      'rawJson': rawJson,
    });
    await refresh();
    return (resp['imported'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList(growable: false);
  }

  Future<void> probeServer(String name) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    state = state.copyWith(probingServers: {...state.probingServers, name});
    try {
      final resp = await api.postJson(
        '/api/mcp/servers/${Uri.encodeComponent(name)}/probe',
        const {},
      );
      final result = McpProbeResult.fromJson(
        resp['result'] as Map<String, dynamic>? ?? const {},
      );
      state = state.copyWith(
        probeByServer: {...state.probeByServer, name: result},
      );
    } finally {
      final next = Set<String>.from(state.probingServers)..remove(name);
      state = state.copyWith(probingServers: next);
    }
  }

  Future<void> updateSettings({
    bool? autoEnableCodemode,
    String? codemodeMode,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.patchJson('/api/mcp/settings', {
      'autoEnableCodemode': ?autoEnableCodemode,
      'codemodeMode': ?codemodeMode,
    });
    await refresh();
  }
}
