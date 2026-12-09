import 'dart:async';

import 'package:flutter/rendering.dart' show ScrollDirection;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'assistant_turn.dart';
import 'chat_event_reducer.dart';
import 'chat_models.dart';
import 'conversation_find.dart';
import 'timeline_find_scroll.dart';
import 'timeline_scroll_state.dart';
import 'timeline_ruler.dart';
import 'timeline_message_list.dart';
import 'timeline_fold.dart';

class MessageTimeline extends ConsumerStatefulWidget {
  const MessageTimeline({
    super.key,
    required this.sessionId,
    required this.chatState,
    required this.connected,
    this.findOpen = false,
    this.findTarget,
    this.matchedIds = const {},
    this.selectedMatchId,
  });

  final String sessionId;
  final SessionChatState chatState;
  final bool connected;
  final bool findOpen;
  final ConversationFindTarget? findTarget;
  final Set<String> matchedIds;
  final String? selectedMatchId;

  @override
  ConsumerState<MessageTimeline> createState() => _MessageTimelineState();
}

class _MessageTimelineState extends ConsumerState<MessageTimeline> {
  final _scrollController = ScrollController();
  final _sliverKey = GlobalKey();
  final _selectedMessageKey = GlobalKey();
  late List<List<TimelineMessageItem>> _rows;
  late List<TimelineTurnAnchor> _anchors;
  final _readingRow = ValueNotifier<({int row, bool scrollable})>((
    row: 0,
    scrollable: false,
  ));
  SessionReadingAnchor? _readingAnchor;
  double? _readingPixels;
  int _findGeneration = 0;
  bool _restoring = true;
  bool _locating = false;
  bool _syncScheduled = false;
  bool _followBottom = true;
  TimelineScrollCommandNotifier? _scrollCommandNotifier;

  @override
  void initState() {
    super.initState();
    _updateRows();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notifier = ref.read(timelineScrollCommandProvider.notifier);
      _scrollCommandNotifier = notifier;
      notifier.register(_handleBackToBottom);
      ref.read(timelineNewContentProvider.notifier).setNewContent(false);
      unawaited(_restoreOffset());
    });
  }

  void _updateRows() {
    _rows = groupTimelineMessages(widget.chatState.messages);
    _anchors = timelineTurnAnchors(
      _rows,
      widget.matchedIds,
      widget.chatState.pendingApprovals
          .map((approval) => approval.toolCallId)
          .toSet(),
    );
  }

  @override
  void didUpdateWidget(covariant MessageTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.chatState.messages, widget.chatState.messages) ||
        oldWidget.matchedIds != widget.matchedIds ||
        oldWidget.chatState.pendingApprovals !=
            widget.chatState.pendingApprovals) {
      _updateRows();
    }
    if (oldWidget.sessionId != widget.sessionId) {
      _findGeneration++;
      _restoring = true;
      _locating = false;
      _readingAnchor = null;
      _readingPixels = null;
      _followBottom = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(timelineNewContentProvider.notifier).setNewContent(false);
        unawaited(_restoreOffset());
      });
    } else if (_restoring) {
      if (!_locating && (_rows.isNotEmpty || !widget.chatState.loading)) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => unawaited(_restoreOffset()),
        );
      }
    } else if (_contentChanged(oldWidget.chatState, widget.chatState)) {
      final sessionId = widget.sessionId;
      final follow = _followBottom && !widget.findOpen;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || widget.sessionId != sessionId) return;
        if (follow && _followBottom && !widget.findOpen) {
          _scrollToBottom();
        } else if (!_followBottom) {
          ref.read(timelineNewContentProvider.notifier).setNewContent(true);
        }
      });
    }
    if (widget.findOpen && !oldWidget.findOpen) _followBottom = false;
    if (widget.findTarget != oldWidget.findTarget) {
      final target = widget.findTarget;
      if (target != null) {
        unawaited(_navigate(target.messageId, match: true));
      } else {
        _findGeneration++;
        _locating = false;
        _scheduleSync();
      }
    }
    if (!widget.findOpen && oldWidget.findOpen) _scheduleSync();
  }

  bool _contentChanged(SessionChatState previous, SessionChatState next) {
    final oldLast = previous.messages.lastOrNull;
    final newLast = next.messages.lastOrNull;
    return previous.messages.length != next.messages.length ||
        oldLast?.text != newLast?.text ||
        oldLast?.thinking != newLast?.thinking ||
        oldLast?.stopReason != newLast?.stopReason ||
        oldLast?.errorMessage != newLast?.errorMessage ||
        _toolCallsChanged(oldLast?.toolCalls, newLast?.toolCalls) ||
        previous.pendingApprovals.length != next.pendingApprovals.length ||
        previous.retryNotice != next.retryNotice ||
        previous.compactionError != next.compactionError ||
        previous.contextOverflow != next.contextOverflow ||
        previous.compacting != next.compacting;
  }

  int _rowIndex(String id) =>
      _rows.indexWhere((row) => row.any((message) => message.id == id));

  Future<void> _navigate(
    String id, {
    bool match = false,
    double rowOffset = 0,
    bool restoring = false,
  }) async {
    final generation = ++_findGeneration;
    _locating = true;
    _followBottom = false;
    bool current() => mounted && generation == _findGeneration;
    final found = await revealTimelineItem(
      sliverKey: _sliverKey,
      controller: _scrollController,
      targetIndex: () => _rowIndex(id),
      isCurrent: current,
      topPadding: 20,
      itemCount: _rows.length,
      rowOffset: rowOffset,
    );
    if (found && match && current()) {
      await WidgetsBinding.instance.endOfFrame;
      final targetContext = _selectedMessageKey.currentContext;
      if (current() && targetContext != null && targetContext.mounted) {
        await Scrollable.ensureVisible(targetContext);
      }
    }
    if (!mounted || !current()) return;
    _locating = false;
    _restoring = false;
    if (!found && !restoring) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.findLocateFailed)),
      );
    }
    _scheduleSync();
  }

  bool _toolCallsChanged(
    List<ToolCallItem>? previous,
    List<ToolCallItem>? next,
  ) {
    if (previous == null || next == null) return previous != next;
    if (previous.length != next.length) return true;
    for (var index = 0; index < previous.length; index++) {
      final oldCall = previous[index];
      final newCall = next[index];
      if (oldCall.id != newCall.id ||
          oldCall.status != newCall.status ||
          oldCall.output != newCall.output ||
          oldCall.isError != newCall.isError ||
          oldCall.truncated != newCall.truncated) {
        return true;
      }
    }
    return false;
  }

  @override
  void dispose() {
    _scrollCommandNotifier?.unregister(_handleBackToBottom);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _readingRow.dispose();
    super.dispose();
  }

  void _handleBackToBottom(String sessionId) {
    if (sessionId != widget.sessionId) return;
    _findGeneration++;
    _locating = false;
    _restoring = false;
    _followBottom = !widget.findOpen;
    ref.read(timelineNewContentProvider.notifier).setNewContent(false);
    ref.read(timelineAwayFromBottomProvider.notifier).setAwayFromBottom(false);
    _scrollToBottom();
    _scheduleSync();
  }

  Future<void> _restoreOffset() async {
    if (!mounted || !_restoring || _locating || !_scrollController.hasClients) {
      return;
    }
    final state = ref.read(sessionsProvider);
    final anchor = state.readingAnchors[widget.sessionId];
    final saved = state.scrollOffsets[widget.sessionId];
    if (_rows.isEmpty && widget.chatState.loading) return;
    if (anchor != null && _rowIndex(anchor.messageId) >= 0) {
      await _navigate(
        anchor.messageId,
        rowOffset: anchor.offset,
        restoring: true,
      );
      return;
    }
    _restoring = false;
    if (saved != null && _scrollController.position.maxScrollExtent >= saved) {
      _scrollController.jumpTo(saved);
    } else {
      _scrollToBottom();
    }
    _scheduleSync();
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _restoring || _locating) return;
    final pos = _scrollController.position;
    _followBottom = !widget.findOpen && pos.maxScrollExtent - pos.pixels <= 36;
    _scheduleSync();
  }

  void _scheduleSync() {
    if (_syncScheduled || !mounted) return;
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (!mounted ||
          _restoring ||
          _locating ||
          !_scrollController.hasClients) {
        return;
      }
      _syncReadingPosition();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _syncReadingPosition() {
    final pos = _scrollController.position;
    final atBottom = pos.maxScrollExtent - pos.pixels <= 36;
    final visible = timelineReadingRow(_sliverKey, pos, _rows.length);
    final row = atBottom ? _rows.length - 1 : visible?.row ?? _rows.length - 1;
    _readingAnchor = visible == null
        ? null
        : (
            messageId: _rows[visible.row].first.id,
            offset: pos.pixels - visible.top,
          );
    _readingPixels = pos.pixels;
    _readingRow.value = (row: row, scrollable: pos.maxScrollExtent > 120);
    _followBottom = !widget.findOpen && atBottom;
    final away = !atBottom && pos.maxScrollExtent > 120;
    ref
        .read(sessionsProvider.notifier)
        .saveScrollOffset(
          widget.sessionId,
          pos.pixels,
          anchor: _readingAnchor,
          followLatest: atBottom,
        );
    if (ref.read(timelineAwayFromBottomProvider) != away) {
      ref.read(timelineAwayFromBottomProvider.notifier).setAwayFromBottom(away);
    }
    if (atBottom) {
      ref.read(timelineNewContentProvider.notifier).setNewContent(false);
    }
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
  }

  void _preserveReadingAnchor() {
    final anchor = _readingAnchor;
    if (anchor == null || !_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.isScrollingNotifier.value || pos.pixels != _readingPixels) return;
    final row = laidOutTimelineRow(_sliverKey, _rowIndex(anchor.messageId));
    if (row == null || row.height <= 0) return;
    final offset = (row.top + anchor.offset.clamp(-20, row.height - 1)).clamp(
      pos.minScrollExtent,
      pos.maxScrollExtent,
    );
    if ((offset - pos.pixels).abs() > 1) pos.jumpTo(offset);
  }

  bool _onMetricsChanged(ScrollMetricsNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _restoring || _locating) return;
      if (_followBottom) {
        _scrollToBottom();
      } else {
        _preserveReadingAnchor();
      }
      _scheduleSync();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
    return false;
  }

  bool _onUserScroll(UserScrollNotification notification) {
    if (notification.depth == 0 &&
        notification.direction != ScrollDirection.idle &&
        _locating) {
      _findGeneration++;
      _locating = false;
      _restoring = false;
      _followBottom = false;
      _scheduleSync();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final inset = conversationContentInset(MediaQuery.sizeOf(context).width);
    final timeline = NotificationListener<ScrollMetricsNotification>(
      onNotification: _onMetricsChanged,
      child: TimelineMessageList(
        sessionId: widget.sessionId,
        chatState: widget.chatState,
        connected: widget.connected,
        rows: _rows,
        controller: _scrollController,
        sliverKey: _sliverKey,
        selectedMessageKey: _selectedMessageKey,
        findOpen: widget.findOpen,
        matchedIds: widget.matchedIds,
        selectedMatchId: widget.selectedMatchId,
        inset: inset,
      ),
    );
    return Stack(
      children: [
        Positioned.fill(
          child: NotificationListener<TimelineFoldNotification>(
            onNotification: (_) {
              _followBottom = false;
              return true;
            },
            child: NotificationListener<UserScrollNotification>(
              onNotification: _onUserScroll,
              child: timeline,
            ),
          ),
        ),
        if (_anchors.length >= 3)
          Positioned(
            right: 0,
            top: 12,
            bottom: 12,
            width: inset,
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxHeight < 144) return const SizedBox.shrink();
                return ValueListenableBuilder(
                  valueListenable: _readingRow,
                  builder: (context, position, _) => position.scrollable
                      ? TimelineRuler(
                          anchors: _anchors,
                          active: activeTimelineTurn(_anchors, position.row),
                          onNavigate: (anchor) =>
                              unawaited(_navigate(anchor.id)),
                        )
                      : const SizedBox.shrink(),
                );
              },
            ),
          ),
      ],
    );
  }
}
