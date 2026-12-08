import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../core/storage/shortcut_settings.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import '../session/session_status_style.dart';
import '../workspace/workspace_provider.dart';
import 'desktop_commands.dart';

class _PaletteItem {
  const _PaletteItem(
    this.intent,
    this.title,
    this.subtitle,
    this.icon, {
    this.shortcut,
    this.statusColor,
  });
  final DesktopCommandIntent intent;
  final String title;
  final String subtitle;
  final IconData icon;
  final String? shortcut;
  final Color? statusColor;
  bool get isSession => intent.command == DesktopCommand.session;

  bool matches(String query) =>
      '$title $subtitle'.toLowerCase().contains(query);
}

class CommandPalette extends ConsumerStatefulWidget {
  const CommandPalette({super.key});

  @override
  ConsumerState<CommandPalette> createState() => _CommandPaletteState();
}

class _CommandPaletteState extends ConsumerState<CommandPalette> {
  static const _rowHeight = 50.0;
  static const _groupHeight = 25.0;
  final _scroll = ScrollController();
  final _controller = TextEditingController();
  final _searchFocus = FocusNode();
  String _query = '';
  int _selected = 0;

  @override
  void dispose() {
    _scroll.dispose();
    _controller.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  List<_PaletteItem> _results(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final sessions = ref.watch(sessionsProvider);
    final workspaces = ref.watch(workspacesProvider);
    final shortcuts = ref.watch(appearanceProvider).shortcuts;
    final platform = Theme.of(context).platform;
    final items = [
      for (final session in sessions.sessions.where((item) => !item.archived))
        _PaletteItem(
          DesktopCommandIntent(DesktopCommand.session, sessionId: session.id),
          session.title,
          '${session.isFreeChat ? l10n.freeChat : workspaces.where((ws) => ws.id == session.workspaceId).firstOrNull?.name ?? session.cwd} · ${sessionStatusStyle(context, session.status).label}',
          sessionStatusStyle(context, session.status).icon,
          statusColor: sessionStatusStyle(context, session.status).color,
        ),
      _PaletteItem(
        const DesktopCommandIntent(DesktopCommand.newChat),
        l10n.newChat,
        l10n.paletteNewChatHint,
        LucideIcons.plus,
        shortcut: shortcuts.label(DesktopShortcut.newChat, platform),
      ),
      _PaletteItem(
        const DesktopCommandIntent(DesktopCommand.toggleInspector),
        l10n.toggleInspector,
        l10n.paletteInspectorHint,
        LucideIcons.panelRight,
      ),
      _PaletteItem(
        const DesktopCommandIntent(DesktopCommand.toggleSidebar),
        sessions.sidebarCollapsed ? l10n.expandSidebar : l10n.collapseSidebar,
        l10n.paletteSidebarHint,
        LucideIcons.panelLeft,
        shortcut: shortcuts.label(DesktopShortcut.sidebar, platform),
      ),
      _PaletteItem(
        const DesktopCommandIntent(DesktopCommand.assistants),
        l10n.paletteManageAssistants,
        l10n.paletteAssistantsHint,
        LucideIcons.bot,
      ),
      _PaletteItem(
        const DesktopCommandIntent(DesktopCommand.resources),
        l10n.paletteManageResources,
        l10n.paletteResourcesHint,
        LucideIcons.package,
      ),
      _PaletteItem(
        const DesktopCommandIntent(DesktopCommand.settings),
        l10n.paletteOpenSettings,
        l10n.paletteSettingsHint,
        LucideIcons.settings,
      ),
      _PaletteItem(
        const DesktopCommandIntent(DesktopCommand.shortcuts),
        l10n.settingsShortcuts,
        l10n.paletteShortcutsHint,
        LucideIcons.keyboard,
      ),
    ];
    return items
        .where((item) => item.matches(_query.trim().toLowerCase()))
        .toList(growable: false);
  }

  bool _startsGroup(List<_PaletteItem> items, int index) =>
      index == 0 || items[index - 1].isSession != items[index].isSession;

  double _extent(List<_PaletteItem> items, int index) =>
      _rowHeight + (_startsGroup(items, index) ? _groupHeight : 0);

  void _move(int step, List<_PaletteItem> items) {
    if (items.isEmpty) return;
    setState(
      () => _selected = (_selected.clamp(0, items.length - 1) + step).clamp(
        0,
        items.length - 1,
      ),
    );
    if (!_scroll.hasClients) return;
    final sessionCount = items.where((item) => item.isSession).length;
    final headers = sessionCount > 0 && _selected >= sessionCount ? 2 : 1;
    final start = _selected * _rowHeight + headers * _groupHeight;
    final end = start + _rowHeight;
    final viewport = _scroll.position.viewportDimension;
    if (start < _scroll.offset) {
      _scroll.jumpTo(_selected == 0 ? 0 : start);
    } else if (end > _scroll.offset + viewport) {
      _scroll.jumpTo(
        math.min(end - viewport, _scroll.position.maxScrollExtent),
      );
    }
  }

  void _choose(List<_PaletteItem> items) {
    if (items.isNotEmpty) {
      Navigator.of(context)
          .pop(items[_selected.clamp(0, items.length - 1)].intent);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final results = _results(context);
    final selected = results.isEmpty
        ? -1
        : _selected.clamp(0, results.length - 1);
    final shortcuts = ref.watch(appearanceProvider).shortcuts;
    final platform = Theme.of(context).platform;
    return Dialog(
      alignment: Alignment.topCenter,
      insetPadding: EdgeInsets.fromLTRB(
        24,
        MediaQuery.sizeOf(context).height * .12,
        24,
        24,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
      ),
      child: SizedBox(
        width: 560,
        height: math.min(
          440,
          math.max(158, 95 + results.length * _rowHeight + _groupHeight * 2),
        ),
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                Navigator.of(context).pop(),
            shortcuts.activator(DesktopShortcut.search, platform): () =>
                Navigator.of(context).pop(),
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Focus(
                  canRequestFocus: false,
                  onKeyEvent: (_, event) => _handleSearchKey(event, results),
                  child: TextField(
                    key: const Key('command_palette_search'),
                    controller: _controller,
                    focusNode: _searchFocus,
                    autofocus: true,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(LucideIcons.search, size: 18),
                      hintText: l10n.paletteSearchHint,
                      suffixIcon: IconButton(
                        tooltip: l10n.cancel,
                        icon: const Icon(LucideIcons.x, size: 16),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    onChanged: (text) {
                      setState(() {
                        _query = text;
                        _selected = 0;
                      });
                      if (_scroll.hasClients) _scroll.jumpTo(0);
                    },
                    onSubmitted: (_) {
                      if (_controller.value.composing.isCollapsed) {
                        _choose(results);
                      }
                    },
                  ),
                ),
              ),
              Divider(height: 1, color: surfaces.border),
              Expanded(
                child: results.isEmpty
                    ? Center(
                        child: Text(
                          l10n.paletteNoResults,
                          style: TextStyle(color: surfaces.inkMuted),
                        ),
                      )
                    : ListView.builder(
                        controller: _scroll,
                        itemExtentBuilder: (index, _) =>
                            _extent(results, index),
                        itemCount: results.length,
                        itemBuilder: (context, index) => Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_startsGroup(results, index))
                              SizedBox(
                                height: _groupHeight,
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    5,
                                    16,
                                    0,
                                  ),
                                  child: Text(
                                    results[index].isSession
                                        ? l10n.paletteSessions
                                        : l10n.paletteActions,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: surfaces.inkMuted,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            Expanded(
                              child: _buildItem(
                                results[index],
                                index == selected,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              Divider(height: 1, color: surfaces.border),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 9,
                ),
                child: Text(
                  l10n.paletteKeyboardHint,
                  style: TextStyle(fontSize: 11, color: surfaces.inkSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  KeyEventResult _handleSearchKey(KeyEvent event, List<_PaletteItem> results) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (!_controller.value.composing.isCollapsed ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed ||
        keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown) {
      _move(key == LogicalKeyboardKey.arrowUp ? -1 : 1, results);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (event is KeyDownEvent) _choose(results);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget _buildItem(_PaletteItem item, bool selected) {
    final surfaces = context.surfaces;
    return ListTile(
      dense: true,
      selected: selected,
      selectedTileColor: surfaces.hover,
      leading: Icon(item.icon, size: 17, color: item.statusColor),
      title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        item.subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: item.shortcut == null
          ? null
          : Text(
              item.shortcut!,
              style: TextStyle(fontSize: 11, color: surfaces.inkSecondary),
            ),
      onTap: () => Navigator.of(context).pop(item.intent),
    );
  }
}
