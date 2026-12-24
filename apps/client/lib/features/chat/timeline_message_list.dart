import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:super_sliver_list_fork/super_sliver_list_fork.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import '../session/session_provider.dart';
import 'approval_request_card.dart';
import 'assistant_turn.dart';
import 'chat_event_reducer.dart';
import 'chat_models.dart';
import 'message_bubble.dart';
import 'timeline_notices.dart';
import 'turn_activity_bar.dart';

class TimelineMessageList extends ConsumerWidget {
  const TimelineMessageList({
    super.key,
    required this.sessionId,
    required this.chatState,
    required this.connected,
    required this.rows,
    required this.controller,
    required this.listController,
    required this.sliverKey,
    required this.selectedMessageKey,
    required this.matchedIds,
    required this.selectedMatchId,
    required this.inset,
    this.hideScrollbar = false,
  });

  final String sessionId;
  final SessionChatState chatState;
  final bool connected;
  final List<List<TimelineMessageItem>> rows;
  final ScrollController controller;
  final ListController listController;
  final GlobalKey sliverKey;
  final GlobalKey selectedMessageKey;
  final Set<String> matchedIds;
  final String? selectedMatchId;
  final double inset;
  final bool hideScrollbar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final compact = ref.watch(
      appearanceProvider.select((appearance) => appearance.compactMode),
    );
    final session = ref.watch(
      sessionsProvider.select((state) => state.selectedSession),
    );
    final activeSession = session?.id == sessionId ? session : null;
    final approvals = chatState.pendingApprovals;
    final activityRow = activeSession?.status.isBusy == true
        ? _activeAssistantRow()
        : -1;
    final notices = _buildNotices(l10n, surfaces, activeSession, activityRow);
    final itemCount = rows.length + approvals.length + notices.length;
    if (chatState.loading && itemCount == 0) {
      return Center(
        key: const Key('timeline_loading_indicator'),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
            Text(
              l10n.loadingConversation,
              style: TextStyle(fontSize: 12.5, color: surfaces.inkMuted),
            ),
          ],
        ),
      );
    }

    final scrollView = CustomScrollView(
      key: const Key('message_timeline_scroll'),
      controller: controller,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(inset, 20, inset, 12),
          sliver: SuperSliverList.separated(
            key: sliverKey,
            listController: listController,
            initialScrollPosition: InitialScrollPosition.end,
            itemCount: itemCount,
            separatorBuilder: (_, _) => SizedBox(height: compact ? 16 : 18),
            itemBuilder: (context, index) => _buildItem(
              context,
              index,
              activeSession,
              approvals,
              notices,
              activityRow,
            ),
          ),
        ),
      ],
    );
    final behavior = ScrollConfiguration.of(context);
    return ScrollConfiguration(
      behavior: hideScrollbar ? behavior.copyWith(scrollbars: false) : behavior,
      child: scrollView,
    );
  }

  int _activeAssistantRow() {
    for (var index = rows.length - 1; index >= 0; index--) {
      final tail = rows[index].last;
      if (tail.role == 'compaction') continue;
      if (tail.role != 'assistant' || tail.isAborted || tail.hasError) {
        return -1;
      }
      return tail.stopReason == null || tail.stopReason == 'toolUse'
          ? index
          : -1;
    }
    return -1;
  }

  List<Widget> _buildNotices(
    AppLocalizations l10n,
    QingluanSurfaceColors surfaces,
    SessionSummary? activeSession,
    int activityRow,
  ) {
    final showActivity =
        activeSession?.status.isBusy == true &&
        chatState.pendingApprovals.isEmpty;
    return [
      if (showActivity && activityRow < 0)
        TurnActivityBar(status: activeSession?.status, chatState: chatState),
      if (activeSession?.status.isBusy != true &&
          chatState.retryAttempt != null)
        Row(
          key: const Key('timeline_retry_notice'),
          children: [
            Icon(LucideIcons.rotateCw, size: 13, color: surfaces.inkMuted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                l10n.retryAttemptNotice(
                  chatState.retryAttempt!.attempt,
                  chatState.retryAttempt!.maxAttempts,
                ),
                style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
              ),
            ),
          ],
        ),
      if (activeSession?.status.isBusy != true && chatState.compacting)
        CompactionStatusLine(text: l10n.compactingContextNotice),
      if (activeSession != null &&
          (chatState.contextOverflow || chatState.compactionError != null))
        ContextRecoveryCard(
          session: activeSession,
          connected: connected,
          compacting: chatState.compacting,
          compactionError: chatState.compactionError,
          contextOverflow: chatState.contextOverflow,
        ),
    ];
  }

  Widget _buildItem(
    BuildContext context,
    int index,
    SessionSummary? activeSession,
    List<PendingApprovalItem> approvals,
    List<Widget> notices,
    int activityRow,
  ) {
    Widget constrain(Widget child, {Key? key}) => Center(
      key: key,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: conversationContentMaxWidth,
        ),
        child: child,
      ),
    );
    if (index < rows.length) {
      final row = rows[index];
      final canQuote =
          activeSession != null &&
          !activeSession.archived &&
          !activeSession.workspaceMissing;
      Widget buildMessage(
        TimelineMessageItem message,
        bool expanded, {
        bool showMeta = true,
      }) => _buildSearchHighlight(
        context,
        message,
        MessageBubble(
          message: message,
          sessionId: sessionId,
          canQuote: canQuote,
          streaming:
              connected &&
              activeSession?.status == SessionRunStatus.running &&
              identical(message, rows.last.last),
          executionExpanded: expanded,
          showMeta: showMeta,
          searchMatched: matchedIds.contains(message.id),
          searchSelected: message.id == selectedMatchId,
        ),
      );
      final active = index == activityRow && approvals.isEmpty;
      return constrain(
        row.first.role == 'assistant'
            ? AssistantTurn(
                messages: row,
                buildMessage: buildMessage,
                status: active ? activeSession?.status : null,
                chatState: active ? chatState : null,
              )
            : buildMessage(row.first, false),
        key: ValueKey((sessionId, row.first.id)),
      );
    }
    final approvalIndex = index - rows.length;
    if (approvalIndex < approvals.length) {
      return constrain(
        ApprovalRequestCard(
          approval: approvals[approvalIndex],
          session: activeSession,
          enabled: connected,
        ),
      );
    }
    return constrain(notices[approvalIndex - approvals.length]);
  }

  Widget _buildSearchHighlight(
    BuildContext context,
    TimelineMessageItem message,
    Widget child,
  ) {
    final matched = matchedIds.contains(message.id);
    final selected = message.id == selectedMatchId;
    if (message.role == 'user') {
      return KeyedSubtree(
        key: ValueKey('timeline-message-${message.id}'),
        child: KeyedSubtree(
          key: selected ? selectedMessageKey : null,
          child: child,
        ),
      );
    }
    return DecoratedBox(
      key: ValueKey('timeline-message-${message.id}'),
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: !matched
                ? Colors.transparent
                : selected
                ? Theme.of(context).colorScheme.primary
                : context.surfaces.borderStrong,
            width: selected ? 3 : 1.5,
          ),
        ),
      ),
      child: Padding(
        key: selected ? selectedMessageKey : null,
        padding: EdgeInsets.only(left: matched ? 8 : 0),
        child: child,
      ),
    );
  }
}
