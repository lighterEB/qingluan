import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../inspector/inspector_models.dart';
import '../session/session_models.dart';
import '../workspace/workspace_provider.dart';
import 'attachment_models.dart';

typedef _CommandContext = ({String? workspaceId, String? sessionId});

final _commandCatalog = FutureProvider.autoDispose
    .family<List<CommandMenuItem>, _CommandContext>((ref, target) async {
      final api = ref.watch(runtimeApiProvider);
      final workspaceId = target.workspaceId;
      final sessionId = target.sessionId;
      ref.watch(
        workspacesProvider.select(
          (workspaces) => workspaces
              .where((ws) => ws.id == workspaceId)
              .firstOrNull
              ?.trustStatus,
        ),
      );
      if (api == null) return const [];
      final path = Uri(
        path: '/api/commands',
        queryParameters: {'workspaceId': ?workspaceId, 'sessionId': ?sessionId},
      );
      final data = await api.getJson(path.toString());
      return [
        for (final entry in data['commands'] as List<dynamic>)
          CommandMenuItem.fromJson(entry as Map<String, dynamic>),
      ];
    });

final _fileMatches = FutureProvider.autoDispose
    .family<List<WorkspaceFileItem>, ({String workspaceId, String query})>((
      ref,
      target,
    ) async {
      final api = ref.watch(runtimeApiProvider);
      if (api == null) return const [];
      await Future<void>.delayed(const Duration(milliseconds: 150));
      if (!ref.mounted) return const [];
      final path = Uri(
        path: '/api/workspaces/${target.workspaceId}/files',
        queryParameters: {'q': target.query},
      );
      final data = await api.getJson(path.toString());
      return (data['entries'] as List<dynamic>)
          .map(
            (entry) =>
                WorkspaceFileItem.fromJson(entry as Map<String, dynamic>),
          )
          .where((file) => !file.isDirectory)
          .take(30)
          .toList(growable: false);
    });

class ComposerSuggestions extends ConsumerStatefulWidget {
  const ComposerSuggestions({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.session,
    required this.workspaceId,
    required this.enabled,
    required this.connected,
    required this.onCommand,
    required this.onFileRef,
    required this.onWorkspace,
    required this.onContinue,
    required this.onUnhandledKey,
    required this.child,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final SessionSummary? session;
  final String? workspaceId;
  final bool enabled;
  final bool connected;
  final ValueChanged<CommandMenuItem> onCommand;
  final bool Function(String) onFileRef;
  final ValueChanged<String> onWorkspace;
  final VoidCallback onContinue;
  final KeyEventResult Function(KeyEvent) onUnhandledKey;
  final Widget child;

  @override
  ConsumerState<ComposerSuggestions> createState() =>
      _ComposerSuggestionsState();
}

class _ComposerSuggestionsState extends ConsumerState<ComposerSuggestions> {
  final _selectedKey = GlobalKey();
  final _scroll = ScrollController();
  TextEditingValue? _dismissed;
  _Trigger? _lastTrigger;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onInputChanged);
    widget.focusNode.addListener(_onInputChanged);
  }

  @override
  void didUpdateWidget(covariant ComposerSuggestions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onInputChanged);
      widget.controller.addListener(_onInputChanged);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_onInputChanged);
      widget.focusNode.addListener(_onInputChanged);
    }
    if (oldWidget.session?.id != widget.session?.id) _dismissed = null;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onInputChanged);
    widget.focusNode.removeListener(_onInputChanged);
    _scroll.dispose();
    super.dispose();
  }

  void _onInputChanged() => setState(() {
    if (_dismissed != widget.controller.value) _dismissed = null;
  });

  @override
  Widget build(BuildContext context) {
    final value = widget.controller.value;
    final trigger =
        widget.enabled && widget.focusNode.hasFocus && _dismissed != value
        ? _suggestionTrigger(value)
        : null;
    if (_lastTrigger != trigger) {
      _lastTrigger = trigger;
      _index = 0;
    }
    final l10n = AppLocalizations.of(context)!;
    final suggestions = trigger == null
        ? const <_Suggestion>[]
        : _suggestions(trigger, l10n);
    final selectable = suggestions
        .where((item) => item.onSelect != null)
        .toList();
    final selected = selectable.isEmpty
        ? null
        : selectable[_index.clamp(0, selectable.length - 1)];
    return Focus(
      canRequestFocus: false,
      onKeyEvent: (_, event) {
        if (!widget.focusNode.hasFocus) return KeyEventResult.ignored;
        final result = trigger == null
            ? KeyEventResult.ignored
            : _handleKey(event, selectable);
        return result == KeyEventResult.ignored
            ? widget.onUnhandledKey(event)
            : result;
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (trigger != null) ...[
            TextFieldTapRegion(
              child: _SuggestionPanel(
                scroll: _scroll,
                selectedKey: _selectedKey,
                selected: selected,
                suggestions: suggestions,
              ),
            ),
            const SizedBox(height: 4),
          ],
          KeyedSubtree(
            key: const ValueKey('composer-input'),
            child: widget.child,
          ),
        ],
      ),
    );
  }

  KeyEventResult _handleKey(KeyEvent event, List<_Suggestion> selectable) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      setState(() => _dismissed = widget.controller.value);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown) {
      if (selectable.isNotEmpty) {
        final step = key == LogicalKeyboardKey.arrowDown ? 1 : -1;
        setState(() {
          final index = _index.clamp(0, selectable.length - 1);
          _index = (index + step) % selectable.length;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final itemContext = _selectedKey.currentContext;
          if (itemContext != null) Scrollable.ensureVisible(itemContext);
        });
      }
      return KeyEventResult.handled;
    }
    if ((key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter ||
            key == LogicalKeyboardKey.tab) &&
        !HardwareKeyboard.instance.isShiftPressed) {
      if (event is KeyDownEvent && selectable.isNotEmpty) {
        selectable[_index.clamp(0, selectable.length - 1)].onSelect?.call();
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  List<_Suggestion> _suggestions(_Trigger trigger, AppLocalizations l10n) {
    if (trigger.isCommand) {
      final catalog = ref.watch(
        _commandCatalog((
          workspaceId: widget.workspaceId,
          sessionId: widget.session?.id,
        )),
      );
      return catalog.when(
        data: (commands) {
          final matches = commands.where(
            (item) => item.command.startsWith(trigger.query),
          );
          return [
            if (matches.isEmpty) _Suggestion(title: l10n.noMatchingCommands),
            for (final item in matches)
              _Suggestion(
                title: item.command,
                argHint: item.argHint,
                details: item.description,
                source: item.source == 'skill'
                    ? l10n.commandSkill
                    : l10n.commandBuiltin,
                onSelect:
                    widget.connected &&
                        item.available &&
                        (item.command != '/name' &&
                                item.command != '/compact' ||
                            !(widget.session?.status.isBusy ?? true))
                    ? () {
                        setState(() => _dismissed = widget.controller.value);
                        widget.onCommand(item);
                      }
                    : null,
              ),
          ];
        },
        loading: () => [_Suggestion(title: l10n.loadingSuggestions)],
        error: (_, _) => [_Suggestion(title: l10n.commandsLoadFailed)],
      );
    }

    final workspaceId = widget.workspaceId;
    if (workspaceId == null) return _workspaceGuide(l10n);
    final files = ref.watch(
      _fileMatches((workspaceId: workspaceId, query: trigger.query)),
    );
    return files.when(
      data: (matches) => [
        if (matches.isEmpty) _Suggestion(title: l10n.noMatchingFiles),
        for (final file in matches)
          _Suggestion(
            title: file.path,
            icon: LucideIcons.file,
            onSelect: () {
              if (widget.onFileRef(file.path)) _removeTrigger(trigger);
            },
          ),
      ],
      loading: () => [_Suggestion(title: l10n.loadingSuggestions)],
      error: (_, _) => [_Suggestion(title: l10n.fileSearchFailed)],
    );
  }

  List<_Suggestion> _workspaceGuide(AppLocalizations l10n) {
    if (widget.session != null) {
      return [
        _Suggestion(title: l10n.fileRefNeedsWorkspace),
        _Suggestion(
          title: l10n.continueInWorkspace,
          icon: LucideIcons.fileInput,
          onSelect: widget.connected && !widget.session!.status.isBusy
              ? widget.onContinue
              : null,
        ),
      ];
    }
    final workspaces = ref.watch(workspacesProvider);
    return [
      _Suggestion(title: l10n.selectWorkspaceForFileRef),
      for (final ws in workspaces.where((ws) => ws.exists))
        _Suggestion(
          title: ws.name,
          icon: LucideIcons.folder,
          onSelect: () => widget.onWorkspace(ws.id),
        ),
    ];
  }

  void _removeTrigger(_Trigger trigger) {
    final value = widget.controller.value;
    if (_suggestionTrigger(value) != trigger) return;
    widget.controller.value = TextEditingValue(
      text: value.text.replaceRange(trigger.start, trigger.end, ''),
      selection: TextSelection.collapsed(offset: trigger.start),
    );
    widget.focusNode.requestFocus();
  }
}

typedef _Trigger = ({bool isCommand, String query, int start, int end});

class _Suggestion {
  const _Suggestion({
    required this.title,
    this.details,
    this.source,
    this.argHint,
    this.icon,
    this.onSelect,
  });

  final String title;
  final String? details;
  final String? source;
  final String? argHint;
  final IconData? icon;
  final VoidCallback? onSelect;
}

_Trigger? _suggestionTrigger(TextEditingValue value) {
  if (!value.composing.isCollapsed || !value.selection.isCollapsed) return null;
  final end = value.selection.extentOffset;
  if (end < 0) return null;
  final text = value.text;
  if (text.startsWith('/') && !RegExp(r'\s').hasMatch(text)) {
    return (isCommand: true, query: text, start: 0, end: text.length);
  }
  final match = RegExp(r'(?:^|\s)@([^\s@]*)$')
      .firstMatch(text.substring(0, end));
  if (match == null) return null;
  final query = match.group(1)!;
  final tokenEnd = text.indexOf(RegExp(r'[\s@]'), end);
  return (
    isCommand: false,
    query: query,
    start: end - query.length - 1,
    end: tokenEnd == -1 ? text.length : tokenEnd,
  );
}

class _SuggestionPanel extends StatelessWidget {
  const _SuggestionPanel({
    required this.scroll,
    required this.selectedKey,
    required this.selected,
    required this.suggestions,
  });

  final ScrollController scroll;
  final GlobalKey selectedKey;
  final _Suggestion? selected;
  final List<_Suggestion> suggestions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: scheme.surfaceContainer,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 224),
        child: SingleChildScrollView(
          controller: scroll,
          child: Column(
            children: [
              for (final item in suggestions)
                ListTile(
                  key: identical(item, selected) ? selectedKey : null,
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  selected: identical(item, selected),
                  selectedTileColor: scheme.secondaryContainer,
                  selectedColor: scheme.onSecondaryContainer,
                  leading: item.icon == null ? null : Icon(item.icon, size: 16),
                  title: Row(
                    children: [
                      Flexible(
                        child: Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (item.argHint case final hint?) ...[
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            hint,
                            style: textTheme.labelSmall,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                  subtitle: item.details == null
                      ? null
                      : Text(
                          item.details!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                  trailing: item.source == null
                      ? null
                      : Text(item.source!, style: textTheme.labelSmall),
                  onTap: item.onSelect,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
