import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

import 'shortcut_settings.dart';

@immutable
class AppearanceSettings {
  const AppearanceSettings({
    this.themeMode = ThemeMode.system,
    this.compactMode = false,
    this.chatFontSize = 14.0,
    this.showThinking = true,
    this.shortcuts = const ShortcutSettings(),
  });

  final ThemeMode themeMode;
  final bool compactMode;
  final double chatFontSize;
  final bool showThinking;
  final ShortcutSettings shortcuts;

  AppearanceSettings copyWith({
    ThemeMode? themeMode,
    bool? compactMode,
    double? chatFontSize,
    bool? showThinking,
    ShortcutSettings? shortcuts,
  }) {
    return AppearanceSettings(
      themeMode: themeMode ?? this.themeMode,
      compactMode: compactMode ?? this.compactMode,
      chatFontSize: chatFontSize ?? this.chatFontSize,
      showThinking: showThinking ?? this.showThinking,
      shortcuts: shortcuts ?? this.shortcuts,
    );
  }

  Map<String, dynamic> toJson() => {
    'themeMode': themeMode.name,
    'compactMode': compactMode,
    'chatFontSize': chatFontSize,
    'showThinking': showThinking,
    'shortcuts': shortcuts.toJson(),
  };

  factory AppearanceSettings.fromJson(Map<String, dynamic> json) {
    final modeName = json['themeMode'] as String?;
    final themeMode = switch (modeName) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    final rawSize = (json['chatFontSize'] as num?)?.toDouble() ?? 14.0;
    final clampedSize = rawSize.clamp(13.0, 15.0);
    return AppearanceSettings(
      themeMode: themeMode,
      compactMode: json['compactMode'] as bool? ?? false,
      chatFontSize: clampedSize,
      showThinking: json['showThinking'] as bool? ?? true,
      shortcuts: ShortcutSettings.fromJson(json['shortcuts']),
    );
  }
}

abstract class AppearanceStorage {
  Future<AppearanceSettings> load();
  Future<void> save(AppearanceSettings settings);
}

class FileAppearanceStorage implements AppearanceStorage {
  FileAppearanceStorage({String? filePath}) : _overridePath = filePath;

  final String? _overridePath;

  String _resolvePath() {
    if (_overridePath != null) return _overridePath;
    final dataDir = Platform.environment['QINGLUAN_DATA_DIR']?.trim();
    if (dataDir != null && dataDir.isNotEmpty) {
      return '$dataDir${Platform.pathSeparator}appearance.json';
    }
    final home =
        Platform.environment['HOME'] ??
        Platform.environment['USERPROFILE'] ??
        Directory.current.path;
    if (Platform.isMacOS) {
      return '$home/Library/Application Support/Qingluan/appearance.json';
    }
    if (Platform.isWindows) {
      final appData =
          Platform.environment['APPDATA'] ?? '$home\\AppData\\Roaming';
      return '$appData\\Qingluan\\appearance.json';
    }
    final xdg = Platform.environment['XDG_DATA_HOME'] ?? '$home/.local/share';
    return '$xdg/qingluan/appearance.json';
  }

  @override
  Future<AppearanceSettings> load() async {
    try {
      final file = File(_resolvePath());
      if (!await file.exists()) return const AppearanceSettings();
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return AppearanceSettings.fromJson(decoded);
    } catch (_) {
      return const AppearanceSettings();
    }
  }

  @override
  Future<void> save(AppearanceSettings settings) async {
    final file = File(_resolvePath());
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(settings.toJson()));
  }
}

class MemoryAppearanceStorage implements AppearanceStorage {
  AppearanceSettings _value = const AppearanceSettings();

  @override
  Future<AppearanceSettings> load() async => _value;

  @override
  Future<void> save(AppearanceSettings settings) async {
    _value = settings;
  }
}
