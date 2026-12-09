import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import 'chat_event_reducer.dart';
import 'composer.dart';
import 'conversation_find.dart';
import 'message_timeline.dart';
import 'timeline_scroll_state.dart';

class ConversationStage extends ConsumerStatefulWidget {
  const ConversationStage({
    super.key,
    required this.session,
    required this.chatState,
    required this.connected,
    this.inspectorOverlay,
  });

  final SessionSummary session;
  final SessionChatState chatState;
  final bool connected;
  final Widget? inspectorOverlay;

  @override
  ConsumerState<ConversationStage> createState() => ConversationStageState();
}

class ConversationStageState extends ConsumerState<ConversationStage> {
  final _findController = TextEditingController();
  final _findFocus = FocusNode();
  FocusNode? _previousFocus;
  bool _findOpen = false;
  List<ConversationMatch> _matches = const [];
  int _selected = 0;
  int _request = 0;
  ConversationFindTarget? _target;

  void openFind() {
    if (_findOpen) {
      _focusFind();
      return;
    }
    _previousFocus = FocusManager.instance.primaryFocus;
    setState(() => _findOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _findOpen) _focusFind();
    });
  }

  void _focusFind() {
    _findFocus.requestFocus();
    _findController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _findController.text.length,
    );
  }

  void _resetFind() {
    _findOpen = false;
    _findController.clear();
    _matches = const [];
    _selected = 0;
    _target = null;
  }

  void _closeFind() {
    setState(_resetFind);
    final previous = _previousFocus;
    _previousFocus = null;
    if (previous != null &&
        previous.context?.mounted == true &&
        previous.canRequestFocus) {
      previous.requestFocus();
    }
  }

  void _search(String query) {
    setState(() {
      _matches = findConversationMessages(widget.chatState.messages, query);
      _selected = 0;
      _selectTarget();
    });
  }

  void _navigate(int step) {
    if (_matches.isEmpty) return;
    setState(() {
      _selected = (_selected + step) % _matches.length;
      _selectTarget();
    });
    _findFocus.requestFocus();
  }

  void _selectTarget() {
    _target = _matches.isEmpty
        ? null
        : (messageId: _matches[_selected].messageId, request: ++_request);
  }

  @override
  void didUpdateWidget(covariant ConversationStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.id != widget.session.id) {
      _resetFind();
      _previousFocus = null;
    } else if (_findOpen &&
        !identical(oldWidget.chatState.messages, widget.chatState.messages)) {
      final selectedId = _matches.isEmpty
          ? null
          : _matches[_selected].messageId;
      _matches = findConversationMessages(
        widget.chatState.messages,
        _findController.text,
      );
      final index = _matches.indexWhere(
        (match) => match.messageId == selectedId,
      );
      _selected = index < 0 ? 0 : index;
      if (index < 0) _selectTarget();
    }
  }

  @override
  void dispose() {
    _findController.dispose();
    _findFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final chatState = widget.chatState;
    final connected = widget.connected;
    final inspectorOverlay = widget.inspectorOverlay;
    final surfaces = context.surfaces;
    final sheet = surfaces.sheet;
    final l10n = AppLocalizations.of(context)!;
    final away = ref.watch(timelineAwayFromBottomProvider);
    final newContent = ref.watch(timelineNewContentProvider);
    final inset = conversationContentInset(MediaQuery.sizeOf(context).width);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_findOpen)
          ConversationFindBar(
            controller: _findController,
            focusNode: _findFocus,
            matches: _matches,
            selectedIndex: _selected,
            loading: chatState.loading,
            onChanged: _search,
            onNavigate: _navigate,
            onClose: _closeFind,
          ),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: MessageTimeline(
                  key: ValueKey(session.id),
                  sessionId: session.id,
                  chatState: chatState,
                  connected: connected,
                  findOpen: _findOpen,
                  findTarget: _target,
                  matchedIds: _matches.map((match) => match.messageId).toSet(),
                  selectedMatchId: _matches.isEmpty
                      ? null
                      : _matches[_selected].messageId,
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    key: const Key('timeline_fade_gradient'),
                    opacity: away ? 1 : 0,
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : QingluanMotion.standard,
                    child: Container(
                      height: 56,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [sheet.withValues(alpha: 0), sheet],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (away)
                Positioned(
                  bottom: 6,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: newContent
                        ? OutlinedButton.icon(
                            key: const Key('timeline_new_content'),
                            onPressed: () => ref
                                .read(timelineScrollCommandProvider.notifier)
                                .trigger(session.id),
                            icon: const Icon(LucideIcons.arrowDown, size: 16),
                            label: Text(l10n.timelineNewContent),
                          )
                        : IconButton.outlined(
                            key: const Key('timeline_back_to_bottom'),
                            tooltip: l10n.scrollToBottom,
                            style: IconButton.styleFrom(
                              minimumSize: const Size.square(34),
                              maximumSize: const Size.square(34),
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.standard,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              backgroundColor: surfaces.subtle,
                              foregroundColor: surfaces.inkSecondary,
                              side: BorderSide(color: surfaces.borderStrong),
                            ),
                            onPressed: () => ref
                                .read(timelineScrollCommandProvider.notifier)
                                .trigger(session.id),
                            icon: const Icon(LucideIcons.arrowDown, size: 16),
                          ),
                  ),
                ),
              ?inspectorOverlay,
            ],
          ),
        ),
        ColoredBox(
          color: sheet,
          child: Padding(
            key: const Key('conversation_composer_dock'),
            padding: EdgeInsets.fromLTRB(inset, 4, inset, 16),
            child: Align(
              heightFactor: 1,
              child: ChatComposer(selectedSession: session),
            ),
          ),
        ),
      ],
    );
  }
}
