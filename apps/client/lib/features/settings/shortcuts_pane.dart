import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/theme.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../core/storage/shortcut_settings.dart';
import '../../l10n/generated/app_localizations.dart';

String _label(AppLocalizations l10n, DesktopShortcut action) =>
    switch (action) {
      DesktopShortcut.newChat => l10n.newChat,
      DesktopShortcut.search => l10n.paletteTitle,
      DesktopShortcut.sidebar => l10n.shortcutToggleSidebar,
    };

class ShortcutsPane extends ConsumerWidget {
  const ShortcutsPane({super.key});

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    ShortcutSettings next,
  ) async {
    final appearance = ref.read(appearanceProvider);
    try {
      await ref
          .read(appearanceProvider.notifier)
          .update(appearance.copyWith(shortcuts: next));
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Future<void> _record(
    BuildContext context,
    WidgetRef ref,
    DesktopShortcut action,
  ) async {
    final key = await showDialog<String>(
      context: context,
      builder: (_) => _RecordShortcutDialog(action: action),
    );
    if (key == null || !context.mounted) return;
    final current = ref.read(appearanceProvider).shortcuts;
    if (current.conflicts(action, key)) return;
    await _save(context, ref, current.withKey(action, key));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final shortcuts = ref.watch(appearanceProvider).shortcuts;
    final platform = Theme.of(context).platform;
    final surfaces = context.surfaces;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.settingsShortcuts,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            TextButton(
              onPressed: () => _save(context, ref, const ShortcutSettings()),
              child: Text(l10n.shortcutReset),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          l10n.shortcutRecordingHint,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        for (final action in DesktopShortcut.values) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_label(l10n, action)),
            trailing: OutlinedButton(
              key: ValueKey('record-shortcut-${action.name}'),
              onPressed: () => _record(context, ref, action),
              child: Text(shortcuts.label(action, platform)),
            ),
          ),
          Divider(height: 1, color: surfaces.border),
        ],
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.paletteOpenSettings),
          trailing: Text(platform == TargetPlatform.macOS ? '⌘ ,' : 'Ctrl + ,'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.findTitle),
          trailing: Text(platform == TargetPlatform.macOS ? '⌘ F' : 'Ctrl + F'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.shortcutSend),
          trailing: Text(
            !ref.watch(appearanceProvider).modifiedEnter
                ? 'Enter'
                : platform == TargetPlatform.macOS
                ? l10n.settingsCmdEnter
                : l10n.settingsCtrlEnter,
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.shortcutNewLine),
          trailing: const Text('Shift + Enter'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.shortcutDismiss),
          trailing: const Text('Esc'),
        ),
      ],
    );
  }
}

class _RecordShortcutDialog extends ConsumerStatefulWidget {
  const _RecordShortcutDialog({required this.action});
  final DesktopShortcut action;

  @override
  ConsumerState<_RecordShortcutDialog> createState() =>
      _RecordShortcutDialogState();
}

class _RecordShortcutDialogState extends ConsumerState<_RecordShortcutDialog> {
  String? _error;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.handled;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.tab) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey.keyLabel.toLowerCase();
    if (!RegExp(r'^[a-z0-9]$').hasMatch(key)) return KeyEventResult.handled;
    final l10n = AppLocalizations.of(context)!;
    final settings = ref.read(appearanceProvider).shortcuts;
    if (ShortcutSettings.isReserved(key) ||
        settings.conflicts(widget.action, key)) {
      setState(() => _error = l10n.shortcutConflict);
    } else {
      Navigator.of(context).pop(key);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: QingluanAlertDialog(
        title: Text(_label(l10n, widget.action)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.shortcutPressKey),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
        ],
      ),
    );
  }
}
