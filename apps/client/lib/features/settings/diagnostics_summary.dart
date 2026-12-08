import 'package:flutter/foundation.dart';

import '../../core/app_version.dart';
import '../../core/runtime/runtime_models.dart';
import 'settings_models.dart';

/// Only structured operational fields may leave the diagnostics pane.
/// Do not add raw errors, URLs, tokens, paths, logs or conversation data.
String buildDiagnosticsSummary({
  required RuntimeConnectionState connection,
  required TargetPlatform platform,
  required RuntimeDiagnosticsData? diagnostics,
}) {
  String version(String? value) {
    if (value == null ||
        !RegExp(r'^\d+\.\d+\.\d+(?:-[A-Za-z0-9.-]{1,24})?$').hasMatch(value)) {
      return 'unknown';
    }
    return value;
  }

  return [
    'Qingluan diagnostics',
    'Client: ${version(appVersion)}',
    'Platform: ${platform.name}',
    'Connection: ${connection.phase.name}',
    'Mode: local',
    'Runtime: ${version(connection.endpoint?.version)}',
    'Pi: ${version(connection.endpoint?.piVersion)}',
    'Active tasks: ${diagnostics?.activeTasks ?? 'unknown'}',
    'Available models: ${diagnostics?.availableModels ?? 'unknown'}',
  ].join('\n');
}
