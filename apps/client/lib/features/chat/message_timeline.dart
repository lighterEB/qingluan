import 'dart:async';

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:super_sliver_list_fork/super_sliver_list_fork.dart';

import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_scroll_store.dart';
import 'assistant_turn.dart';
import 'chat_event_reducer.dart';
import 'chat_models.dart';
import 'conversation_find.dart';
import 'timeline_find_scroll.dart';
import 'timeline_message_list.dart';
import 'timeline_ruler.dart';
import 'timeline_scroll_state.dart';
import 'timeline_smooth_scroll.dart';
import 'timeline_viewport.dart';

class MessageTimeline extends ConsumerStatefulWidget {
  const MessageTimeline({
    super.key,
    required this.sessionId,
    required this.chatState,
    required this.connected,
    this.inset,
    this.findOpen = false,
    this.findTarget,
    this.matchedIds = const {},
    this.selectedMatchId,
  });

  final String sessionId;
  final SessionChatState chatState;
  final bool connected;
  final double? inset;
  final bool findOpen;
  final ConversationFindTarget? findTarget;
  final Set<String> matchedIds;
  final String? selectedMatchId;

  @override
  ConsumerState<MessageTimeline> createState() => _MessageTimelineState();
}

class _MessageTimelineState extends ConsumerState<MessageTimeline> {
  late final _scrollController = LinearWheelScrollController(
    keepScrollOffset: false,
    onWheelDelta: _onWheelDelta,
  );
  final _listController = ListController();
  bool _jumpingToEnd = false;
  final _sliverKey = GlobalKey();
  final _selectedMessageKey = GlobalKey();
  late List<List<TimelineMessageItem>> _rows;
  late List<TimelineTurnAnchor> _anchors;
  final _readingRow = ValueNotifier<int>(0);
  final _scrollable = ValueNotifier<bool>(false);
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
        !setEquals(oldWidget.matchedIds, widget.matchedIds) ||
        oldWidget.chatState.pendingApprovals !=
            widget.chatState.pendingApprovals) {
      _updateRows();
    }
    if (oldWidget.sessionId != widget.sessionId) {
      _findGeneration++;
      _scrollController.cancelWheel();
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
    } else if (timelineContentChanged(oldWidget.chatState, widget.chatState)) {
      final sessionId = widget.sessionId;
      if (!ref.read(appearanceProvider).followLatest) _followBottom = false;
      final follow = _followBottom && !widget.findOpen;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || widget.sessionId != sessionId) return;
        if (follow && _followBottom && !widget.findOpen) {
          _followToLatest();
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
        _listController.cancelPositioning();
        _locating = false;
        _scheduleSync();
      }
    }
    if (!widget.findOpen && oldWidget.findOpen) {
      _followBottom =
          !_locating &&
          _scrollController.hasClients &&
          _scrollController.position.extentAfter == 0;
      _scheduleSync();
    }
  }

  int _rowIndex(String id) =>
      _rows.indexWhere((row) => row.any((message) => message.id == id));

  Future<void> _navigate(
    String id, {
    bool match = false,
    double rowOffset = 0,
    bool restoring = false,
    bool smooth = false,
  }) async {
    final generation = ++_findGeneration;
    _scrollController.cancelWheel();
    _listController.cancelPositioning();
    _locating = true;
    _followBottom = false;
    bool current() => mounted && generation == _findGeneration;
    final disableAnimations = mounted
        ? MediaQuery.disableAnimationsOf(context)
        : true;
    final found = await revealTimelineItem(
      sliverKey: _sliverKey,
      controller: _scrollController,
      listController: _listController,
      targetIndex: () => _rowIndex(id),
      isCurrent: current,
      topPadding: 20,
      rowOffset: rowOffset,
      smooth: smooth && !disableAnimations,
      selectedMessageKey: match ? _selectedMessageKey : null,
    );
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

  @override
  void dispose() {
    _scrollCommandNotifier?.unregister(_handleBackToBottom);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _listController.dispose();
    _readingRow.dispose();
    _scrollable.dispose();
    super.dispose();
  }

  void _handleBackToBottom(String sessionId) {
    if (sessionId != widget.sessionId) return;
    _findGeneration++;
    _scrollController.cancelWheel();
    _listController.cancelPositioning();
    _locating = false;
    _restoring = false;
    _followBottom = !widget.findOpen;
    ref.read(timelineNewContentProvider.notifier).setNewContent(false);
    ref.read(timelineAwayFromBottomProvider.notifier).setAwayFromBottom(false);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    _scrollToBottom(smooth: !disableAnimations);
    _scheduleSync();
  }

  Future<void> _restoreOffset() async {
    if (!mounted || !_restoring || _locating || !_scrollController.hasClients) {
      return;
    }
    final store = ref.read(sessionScrollStoreProvider);
    final anchor = store.anchorFor(widget.sessionId);
    final saved = store.offsetFor(widget.sessionId);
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
      _followBottom = false;
      _scrollController.jumpTo(saved);
    } else {
      _scrollToBottom();
    }
    _scheduleSync();
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _restoring || _locating) return;
    final pos = _scrollController.position;
    if (!_jumpingToEnd && !_scrollController.isFollowingEnd) {
      _followBottom =
          !widget.findOpen &&
          pos.userScrollDirection != ScrollDirection.forward &&
          pos.extentAfter == 0;
    }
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
    // Layout changes can move the end, but must not change whether we follow it.
    if (_followBottom && pos.extentAfter > 0) _followToLatest();
    final following = _followBottom && _scrollController.isFollowingEnd;
    final atBottom = pos.extentAfter == 0 || following;
    final visible = timelineReadingRow(_sliverKey, pos, _rows.length);
    final row = atBottom ? _rows.length - 1 : visible?.row ?? _rows.length - 1;
    _readingAnchor = visible == null
        ? null
        : (
            messageId: _rows[visible.row].first.id,
            offset: pos.pixels - visible.top,
          );
    _readingPixels = pos.pixels;
    _readingRow.value = row;
    _scrollable.value = pos.maxScrollExtent > 120;
    final away = !atBottom && pos.maxScrollExtent > 120;
    ref
        .read(sessionScrollStoreProvider)
        .save(
          widget.sessionId,
          pos.pixels,
          anchor: _readingAnchor,
          followLatest: _followBottom,
        );
    if (ref.read(timelineAwayFromBottomProvider) != away) {
      ref.read(timelineAwayFromBottomProvider.notifier).setAwayFromBottom(away);
    }
    if (atBottom) {
      ref.read(timelineNewContentProvider.notifier).setNewContent(false);
    }
  }

  void _followToLatest() {
    if (!_scrollController.hasClients || _locating) return;
    final position = _scrollController.position;
    if (position.extentAfter <= 0) return;
    final count = _listController.isAttached
        ? _listController.numberOfItems
        : 0;
    final tailLaidOut =
        count == 0 || laidOutTimelineRow(_sliverKey, (count - 1) ~/ 2) != null;
    if (!tailLaidOut) {
      _scrollToBottom();
      return;
    }
    _scrollController.followToEnd();
  }

  void _scrollToBottom({bool smooth = false}) {
    if (!_scrollController.hasClients || _locating) return;
    final position = _scrollController.position;
    final count = _listController.isAttached
        ? _listController.numberOfItems
        : 0;
    // SuperSliverList.separated interleaves separators, so raw index count - 1
    // maps to logical item index (count - 1) ~/ 2 (the final row).
    final tailLaidOut =
        count == 0 || laidOutTimelineRow(_sliverKey, (count - 1) ~/ 2) != null;
    if (!tailLaidOut) {
      _jumpingToEnd = true;
      try {
        _listController.jumpToItem(
          index: count - 1,
          scrollController: _scrollController,
          alignment: 1,
        );
      } finally {
        _jumpingToEnd = false;
      }
      return;
    }
    if (smooth) {
      final generation = ++_findGeneration;
      _jumpingToEnd = true;
      unawaited(
        animateOrJumpTimeline(
          _scrollController,
          position.maxScrollExtent,
          disableAnimations: false,
        ).whenComplete(() {
          if (mounted && generation == _findGeneration) {
            _jumpingToEnd = false;
            _scheduleSync();
          }
        }),
      );
      return;
    }
    if (position.pixels != position.maxScrollExtent) {
      _jumpingToEnd = true;
      try {
        position.jumpTo(position.maxScrollExtent);
      } finally {
        _jumpingToEnd = false;
      }
    }
  }

  bool _onMetricsChanged(ScrollMetricsNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _restoring || _locating) return;
      if (_followBottom) {
        _followToLatest();
      } else {
        preserveTimelineReadingAnchor(
          _sliverKey,
          _scrollController,
          _rowIndex,
          _readingAnchor,
          _readingPixels,
        );
      }
      _scheduleSync();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
    return false;
  }

  bool _onUserScroll(UserScrollNotification notification) {
    if (notification.depth == 0 &&
        notification.direction != ScrollDirection.idle) {
      _scrollController.cancelWheel();
      _cancelNavigationForUserInput();
      if (notification.direction == ScrollDirection.forward) {
        _followBottom = false;
        _scrollController.cancelFollow();
      }
    }
    return false;
  }

  void _onWheelDelta(double delta) {
    _cancelNavigationForUserInput();
    if (delta < 0) {
      _followBottom = false;
      _scrollController.cancelFollow();
    }
  }

  void _cancelNavigationForUserInput() {
    _listController.cancelPositioning();
    _jumpingToEnd = false;
    if (_locating) {
      _findGeneration++;
      _locating = false;
      _restoring = false;
      _followBottom = false;
      _scheduleSync();
    }
  }

  @override
  Widget build(BuildContext context) => TimelineViewport(
    inset: widget.inset,
    anchors: _anchors,
    scrollable: _scrollable,
    readingRow: _readingRow,
    onMetricsChanged: _onMetricsChanged,
    onUserScroll: _onUserScroll,
    onFold: (_) {
      _followBottom = false;
      return true;
    },
    onNavigate: (anchor) => unawaited(_navigate(anchor.id, smooth: true)),
    listBuilder: (inset, hideScrollbar) => TimelineMessageList(
      sessionId: widget.sessionId,
      chatState: widget.chatState,
      connected: widget.connected,
      rows: _rows,
      controller: _scrollController,
      sliverKey: _sliverKey,
      listController: _listController,
      selectedMessageKey: _selectedMessageKey,
      matchedIds: widget.matchedIds,
      selectedMatchId: widget.selectedMatchId,
      inset: inset,
      hideScrollbar: hideScrollbar,
    ),
  );
}
