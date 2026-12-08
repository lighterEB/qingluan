import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SingleActivator;

enum DesktopShortcut { newChat, search, sidebar }

@immutable
class ShortcutSettings {
  const ShortcutSettings({
    this.newChat = 'n',
    this.search = 'k',
    this.sidebar = 'b',
  });

  final String newChat;
  final String search;
  final String sidebar;

  String keyFor(DesktopShortcut action) => switch (action) {
    DesktopShortcut.newChat => newChat,
    DesktopShortcut.search => search,
    DesktopShortcut.sidebar => sidebar,
  };

  // Preserve text editing, native window actions and conversation find.
  static bool isReserved(String key) => const {
    'a',
    'c',
    'e',
    'f',
    'g',
    'h',
    'j',
    'm',
    'q',
    'v',
    'w',
    'x',
    'y',
    'z',
  }.contains(key);

  static bool isValid(String key) =>
      RegExp(r'^[a-z0-9]$').hasMatch(key) && !isReserved(key);

  bool conflicts(DesktopShortcut action, String key) => DesktopShortcut.values
      .any((other) => other != action && keyFor(other) == key);

  ShortcutSettings withKey(DesktopShortcut action, String key) {
    assert(isValid(key) && !conflicts(action, key));
    return ShortcutSettings(
      newChat: action == DesktopShortcut.newChat ? key : newChat,
      search: action == DesktopShortcut.search ? key : search,
      sidebar: action == DesktopShortcut.sidebar ? key : sidebar,
    );
  }

  SingleActivator activator(DesktopShortcut action, TargetPlatform platform) =>
      SingleActivator(
        LogicalKeyboardKey(keyFor(action).codeUnitAt(0)),
        meta: platform == TargetPlatform.macOS,
        control: platform != TargetPlatform.macOS,
        includeRepeats: false,
      );

  String label(DesktopShortcut action, TargetPlatform platform) =>
      '${platform == TargetPlatform.macOS ? '⌘' : 'Ctrl +'} ${keyFor(action).toUpperCase()}';

  Map<String, dynamic> toJson() => {
    'newChat': newChat,
    'search': search,
    'sidebar': sidebar,
  };

  factory ShortcutSettings.fromJson(Object? raw) {
    const defaults = ShortcutSettings();
    if (raw is! Map<String, dynamic>) return defaults;
    String read(DesktopShortcut action) {
      final value = raw[action.name];
      return value is String && isValid(value)
          ? value
          : defaults.keyFor(action);
    }

    final result = ShortcutSettings(
      newChat: read(DesktopShortcut.newChat),
      search: read(DesktopShortcut.search),
      sidebar: read(DesktopShortcut.sidebar),
    );
    return DesktopShortcut.values.any(
          (action) => result.conflicts(action, result.keyFor(action)),
        )
        ? defaults
        : result;
  }
}
