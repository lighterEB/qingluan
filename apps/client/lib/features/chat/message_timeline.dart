import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'approval_request_card.dart';
import 'chat_event_reducer.dart';
import 'chat_models.dart';
import 'message_bubble.dart';
import 'timeline_notices.dart';
import 'timeline_scroll_state.dart';

class MessageTimeline extends ConsumerStatefulWidget {
  const MessageTimeline({
    super.key,
    required this.sessionId,
    required this.chatState,
    required this.connected,
  });

  final String sessionId;
  final SessionChatState chatState;
  final bool connected;

  @override
  ConsumerState<MessageTimeline> createState() => _MessageTimelineState();
}

class _MessageTimelineState extends ConsumerState<MessageTimeline> {
  final _scrollController = ScrollController();
  bool _followBottom = true;
  TimelineScrollCommandNotifier? _scrollCommandNotifier;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notifier = ref.read(timelineScrollCommandProvider.notifier);
      _scrollCommandNotifier = notifier;
      notifier.register(_handleBackToBottom);
      _restoreOffset();
    });
  }

  @override
  void didUpdateWidget(covariant MessageTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldLast = oldWidget.chatState.messages.lastOrNull;
    final newLast = widget.chatState.messages.lastOrNull;
    if (oldWidget.sessionId != widget.sessionId) {
      _followBottom = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _restoreOffset());
    } else if (_followBottom &&
        (oldWidget.chatState.messages.length !=
                widget.chatState.messages.length ||
            oldLast?.text != newLast?.text ||
            oldLast?.stopReason != newLast?.stopReason ||
            oldLast?.errorMessage != newLast?.errorMessage ||
            _toolCallsChanged(oldLast?.toolCalls, newLast?.toolCalls) ||
            oldWidget.chatState.pendingApprovals.length !=
                widget.chatState.pendingApprovals.length ||
            oldWidget.chatState.retryNotice != widget.chatState.retryNotice ||
            oldWidget.chatState.compactionError !=
                widget.chatState.compactionError ||
            oldWidget.chatState.contextOverflow !=
                widget.chatState.contextOverflow ||
            oldWidget.chatState.compacting != widget.chatState.compacting)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    }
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
    super.dispose();
  }

  void _handleBackToBottom(String sessionId) {
    if (sessionId != widget.sessionId) return;
    _followBottom = true;
    ref.read(timelineAwayFromBottomProvider.notifier).setAwayFromBottom(false);
    _scrollToBottom();
  }

  void _restoreOffset() {
    if (!_scrollController.hasClients) return;
    final saved = ref.read(sessionsProvider).scrollOffsets[widget.sessionId];
    if (saved != null && saved <= _scrollController.position.maxScrollExtent) {
      _scrollController.jumpTo(saved);
    } else {
      _scrollToBottom();
    }
    _onScroll();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final distanceFromBottom = pos.maxScrollExtent - pos.pixels;
    final atBottom = distanceFromBottom <= 36;
    ref
        .read(sessionsProvider.notifier)
        .saveScrollOffset(widget.sessionId, pos.pixels);
    final awayFromBottom = !atBottom && pos.maxScrollExtent > 120;
    _followBottom = atBottom;
    if (ref.read(timelineAwayFromBottomProvider) != awayFromBottom) {
      // 同步给工作台，用于输入区上方的渐变淡出层
      ref
          .read(timelineAwayFromBottomProvider.notifier)
          .setAwayFromBottom(awayFromBottom);
    }
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
  }

  bool _onMetricsChanged(ScrollMetricsNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_followBottom) {
        _scrollToBottom();
      } else {
        _onScroll();
      }
    });
    binding.ensureVisualUpdate();
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final session = ref.watch(sessionsProvider).selectedSession;
    final messages = widget.chatState.messages;
    final approvals = widget.chatState.pendingApprovals;
    final notices = <Widget>[
      if (widget.chatState.retryNotice != null)
        Text(
          widget.chatState.retryNotice!,
          style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
        ),
      if (widget.chatState.compacting)
        CompactionStatusLine(text: l10n.compactingContextNotice),
      if (session != null &&
          (widget.chatState.contextOverflow ||
              widget.chatState.compactionError != null))
        ContextRecoveryCard(
          session: session,
          connected: widget.connected,
          compacting: widget.chatState.compacting,
          compactionError: widget.chatState.compactionError,
          contextOverflow: widget.chatState.contextOverflow,
        ),
    ];
    final itemCount = messages.length + approvals.length + notices.length;
    final inset = conversationContentInset(MediaQuery.sizeOf(context).width);

    return NotificationListener<ScrollMetricsNotification>(
      onNotification: _onMetricsChanged,
      child: ListView.separated(
        controller: _scrollController,
        padding: EdgeInsets.fromLTRB(inset, 20, inset, 12),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: 18),
        itemBuilder: (context, index) {
          if (index < messages.length) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: conversationContentMaxWidth,
                ),
                child: MessageBubble(
                  message: messages[index],
                  sessionId: widget.sessionId,
                  canQuote:
                      session?.id == widget.sessionId &&
                      !(session?.archived ?? true) &&
                      !(session?.workspaceMissing ?? true),
                ),
              ),
            );
          }
          final approvalIndex = index - messages.length;
          if (approvalIndex < approvals.length) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: conversationContentMaxWidth,
                ),
                child: ApprovalRequestCard(
                  approval: approvals[approvalIndex],
                  session: session?.id == widget.sessionId ? session : null,
                  enabled: widget.connected,
                ),
              ),
            );
          }
          final noticeIndex = approvalIndex - approvals.length;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: conversationContentMaxWidth,
              ),
              child: notices[noticeIndex],
            ),
          );
        },
      ),
    );
  }
}
