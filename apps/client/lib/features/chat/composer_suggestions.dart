import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../inspector/inspector_models.dart';
import '../session/session_models.dart';
import '../session/session_provider.dart';
import '../settings/assistants_provider.dart';
import '../workspace/workspace_provider.dart';
import 'chat_models.dart';
import 'composer_suggestion_panel.dart';

typedef _CommandContext = ({
  String? workspaceId,
  String? sessionId,
  String? assistantId,
});

final _commandCatalog = FutureProvider.autoDispose
    .family<List<CommandMenuItem>, _CommandContext>((ref, target) async {
      final api = ref.watch(runtimeApiProvider);
      final workspaceId = target.workspaceId;
      final sessionId = target.sessionId;
      ref.watch(
        assistantsProvider.select(
          (state) => state.assistantFor(target.assistantId),
        ),
      );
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
        queryParameters: {
          'workspaceId': ?workspaceId,
          'sessionId': ?sessionId,
          if (sessionId == null) 'assistantId': ?target.assistantId,
        },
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
  final _layerLink = LayerLink();
  final _overlayController = OverlayPortalController();
  TextEditingValue? _dismissed;
  _Trigger? _lastTrigger;
  double _targetWidth = 0;
  int _index = 0;
  bool _wantOverlay = false;
  List<ComposerSuggestionItem> _currentSuggestions = const [];
  ComposerSuggestionItem? _currentSelected;

  _Trigger? _computeTrigger() {
    final value = widget.controller.value;
    return widget.enabled && widget.focusNode.hasFocus && _dismissed != value
        ? _suggestionTrigger(value)
        : null;
  }

  void _syncOverlayNow() {
    final shouldShow = _computeTrigger() != null;
    _wantOverlay = shouldShow;
    if (shouldShow && !_overlayController.isShowing) {
      _overlayController.show();
    } else if (!shouldShow && _overlayController.isShowing) {
      _overlayController.hide();
    }
  }

  void _scheduleOverlaySync() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_wantOverlay && !_overlayController.isShowing) {
        _overlayController.show();
      } else if (!_wantOverlay && _overlayController.isShowing) {
        _overlayController.hide();
      }
    });
  }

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
    _syncOverlayNow();
  });

  @override
  Widget build(BuildContext context) {
    final trigger = _computeTrigger();
    if (_lastTrigger != trigger) {
      _lastTrigger = trigger;
      _index = 0;
    }
    final l10n = AppLocalizations.of(context)!;
    final suggestions = trigger == null
        ? const <ComposerSuggestionItem>[]
        : _suggestions(trigger, l10n);
    final selectable = suggestions
        .where((item) => item.onSelect != null)
        .toList();
    final selected = selectable.isEmpty
        ? null
        : selectable[_index.clamp(0, selectable.length - 1)];
    _currentSuggestions = suggestions;
    _currentSelected = selected;
    final shouldShow = trigger != null;
    if (_wantOverlay != shouldShow ||
        shouldShow != _overlayController.isShowing) {
      _wantOverlay = shouldShow;
      _scheduleOverlaySync();
    }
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          _targetWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 0;
          return OverlayPortal(
            controller: _overlayController,
            overlayChildBuilder: (overlayContext) {
              if (!_wantOverlay || _currentSuggestions.isEmpty) {
                return const SizedBox.shrink();
              }
              return CompositedTransformFollower(
                link: _layerLink,
                showWhenUnlinked: false,
                targetAnchor: Alignment.topLeft,
                followerAnchor: Alignment.bottomLeft,
                offset: const Offset(0, -6),
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: SizedBox(
                    width: _targetWidth > 0 ? _targetWidth : null,
                    child: TextFieldTapRegion(
                      child: ComposerSuggestionPanel(
                        scroll: _scroll,
                        selectedKey: _selectedKey,
                        selected: _currentSelected,
                        suggestions: _currentSuggestions,
                      ),
                    ),
                  ),
                ),
              );
            },
            child: CompositedTransformTarget(
              link: _layerLink,
              child: KeyedSubtree(
                key: const ValueKey('composer-input'),
                child: widget.child,
              ),
            ),
          );
        },
      ),
    );
  }

  KeyEventResult _handleKey(
    KeyEvent event,
    List<ComposerSuggestionItem> selectable,
  ) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      setState(() {
        _dismissed = widget.controller.value;
        _syncOverlayNow();
      });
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

  List<ComposerSuggestionItem> _suggestions(
    _Trigger trigger,
    AppLocalizations l10n,
  ) {
    if (trigger.isCommand) {
      final catalog = ref.watch(
        _commandCatalog((
          workspaceId: widget.workspaceId,
          sessionId: widget.session?.id,
          assistantId: widget.session == null
              ? ref.watch(sessionsProvider.select((s) => s.draft.assistantId))
              : widget.session?.assistantId,
        )),
      );
      return catalog.when(
        data: (commands) {
          final matches = commands.where(
            (item) => item.command.startsWith(trigger.query),
          );
          return [
            if (matches.isEmpty)
              ComposerSuggestionItem(title: l10n.noMatchingCommands),
            for (final item in matches)
              ComposerSuggestionItem(
                title: item.command,
                argHint: item.argHint,
                details: item.description,
                source: switch (item.source) {
                  'skill' => l10n.commandSkill,
                  'prompt' => l10n.commandPrompt,
                  _ => l10n.commandBuiltin,
                },
                onSelect:
                    widget.connected &&
                        item.available &&
                        (item.command != '/name' &&
                                item.command != '/compact' ||
                            !(widget.session?.status.isBusy ?? true))
                    ? () {
                        setState(() {
                          _dismissed = widget.controller.value;
                          _syncOverlayNow();
                        });
                        widget.onCommand(item);
                      }
                    : null,
              ),
          ];
        },
        loading: () => [ComposerSuggestionItem(title: l10n.loadingSuggestions)],
        error: (_, _) => [
          ComposerSuggestionItem(title: l10n.commandsLoadFailed),
        ],
      );
    }

    final workspaceId = widget.workspaceId;
    if (workspaceId == null) return _workspaceGuide(l10n);
    final files = ref.watch(
      _fileMatches((workspaceId: workspaceId, query: trigger.query)),
    );
    return files.when(
      data: (matches) => [
        if (matches.isEmpty)
          ComposerSuggestionItem(title: l10n.noMatchingFiles),
        for (final file in matches)
          ComposerSuggestionItem(
            title: file.path,
            icon: LucideIcons.file,
            onSelect: () {
              if (widget.onFileRef(file.path)) _removeTrigger(trigger);
            },
          ),
      ],
      loading: () => [ComposerSuggestionItem(title: l10n.loadingSuggestions)],
      error: (_, _) => [ComposerSuggestionItem(title: l10n.fileSearchFailed)],
    );
  }

  List<ComposerSuggestionItem> _workspaceGuide(AppLocalizations l10n) {
    if (widget.session != null) {
      return [
        ComposerSuggestionItem(title: l10n.fileRefNeedsWorkspace),
        ComposerSuggestionItem(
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
      ComposerSuggestionItem(title: l10n.selectWorkspaceForFileRef),
      for (final ws in workspaces.where((ws) => ws.exists))
        ComposerSuggestionItem(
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
