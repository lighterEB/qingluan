import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/runtime/runtime_providers.dart';
import '../../core/storage/shortcut_settings.dart';
import '../inspector/inspector_provider.dart';
import '../session/session_provider.dart';
import 'chat_provider.dart';
import 'command_palette.dart';

enum DesktopCommand {
  newChat,
  findConversation,
  toggleSidebar,
  toggleInspector,
  settings,
  assistants,
  resources,
  shortcuts,
  session,
}

class DesktopCommandIntent extends Intent {
  const DesktopCommandIntent(this.command, {this.sessionId});

  final DesktopCommand command;
  final String? sessionId;
}

class OpenCommandPaletteIntent extends Intent {
  const OpenCommandPaletteIntent();
}

/// Window-local actions. Modal routes do not inherit these bindings.
class DesktopCommands extends ConsumerWidget {
  const DesktopCommands({
    super.key,
    required this.child,
    this.onToggleInspector,
    this.onFindConversation,
    this.onSelectSettings,
    this.canLeaveSettings,
    this.onFocusSettingsSearch,
  });

  final Widget child;
  final VoidCallback? onToggleInspector;
  final VoidCallback? onFindConversation;
  final Future<void> Function(String)? onSelectSettings;
  final Future<bool> Function()? canLeaveSettings;
  final VoidCallback? onFocusSettingsSearch;

  static void openPalette(BuildContext context) =>
      Actions.invoke(context, const OpenCommandPaletteIntent());

  Future<void> _openPalette(BuildContext context, WidgetRef ref) async {
    final selected = await showDialog<DesktopCommandIntent>(
      context: context,
      builder: (_) => const CommandPalette(),
    );
    if (selected != null && context.mounted) {
      await _execute(context, ref, selected);
    }
  }

  Future<void> _execute(
    BuildContext context,
    WidgetRef ref,
    DesktopCommandIntent intent,
  ) async {
    final command = intent.command;
    if (command == DesktopCommand.findConversation) {
      onFindConversation?.call();
      return;
    }
    final section = switch (command) {
      DesktopCommand.settings => 'preferences',
      DesktopCommand.assistants => 'assistants',
      DesktopCommand.resources => 'resources',
      DesktopCommand.shortcuts => 'shortcuts',
      _ => null,
    };
    if (section != null) {
      if (onSelectSettings != null) {
        if (command == DesktopCommand.settings) {
          onFocusSettingsSearch?.call();
        } else {
          await onSelectSettings!(section);
        }
      } else {
        context.go('/settings?section=$section');
      }
      return;
    }
    final sessions = ref.read(sessionsProvider.notifier);
    if (command == DesktopCommand.toggleSidebar) {
      sessions.toggleSidebar();
      return;
    }
    if (canLeaveSettings != null && !await canLeaveSettings!()) return;
    if (!context.mounted) return;
    switch (command) {
      case DesktopCommand.newChat:
        sessions.startNewDraft();
      case DesktopCommand.session:
        final id = intent.sessionId!;
        if (!ref
            .read(sessionsProvider)
            .sessions
            .any((session) => session.id == id && !session.archived)) {
          return;
        }
        sessions.selectSession(id);
        unawaited(ref.read(chatProvider.notifier).loadSession(id));
      case DesktopCommand.toggleInspector:
        if (onToggleInspector != null) {
          onToggleInspector!();
        } else {
          final open = !ref.read(sessionsProvider).inspectorOpen;
          sessions.setInspectorOpen(open);
          if (open) ref.read(inspectorProvider.notifier).refreshActiveTab();
        }
      default:
        return;
    }
    if (onSelectSettings != null && context.mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shortcuts = ref.watch(
      appearanceProvider.select((value) => value.shortcuts),
    );
    final platform = Theme.of(context).platform;
    return Actions(
      actions: {
        OpenCommandPaletteIntent: CallbackAction<OpenCommandPaletteIntent>(
          onInvoke: (_) {
            unawaited(_openPalette(context, ref));
            return null;
          },
        ),
        DesktopCommandIntent: CallbackAction<DesktopCommandIntent>(
          onInvoke: (intent) {
            unawaited(_execute(context, ref, intent));
            return null;
          },
        ),
      },
      child: Shortcuts(
        shortcuts: {
          shortcuts.activator(DesktopShortcut.search, platform):
              const OpenCommandPaletteIntent(),
          shortcuts.activator(DesktopShortcut.newChat, platform):
              const DesktopCommandIntent(DesktopCommand.newChat),
          shortcuts.activator(DesktopShortcut.sidebar, platform):
              const DesktopCommandIntent(DesktopCommand.toggleSidebar),
          if (onFindConversation != null)
            SingleActivator(
              LogicalKeyboardKey.keyF,
              meta: platform == TargetPlatform.macOS,
              control: platform != TargetPlatform.macOS,
              includeRepeats: false,
            ): const DesktopCommandIntent(
              DesktopCommand.findConversation,
            ),
          SingleActivator(
            LogicalKeyboardKey.comma,
            meta: platform == TargetPlatform.macOS,
            control: platform != TargetPlatform.macOS,
            includeRepeats: false,
          ): const DesktopCommandIntent(
            DesktopCommand.settings,
          ),
        },
        child: Focus(
          autofocus: true,
          canRequestFocus: true,
          skipTraversal: true,
          child: child,
        ),
      ),
    );
  }
}
