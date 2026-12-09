import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:super_sliver_list_fork/super_sliver_list_fork.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'approval_request_card.dart';
import 'assistant_turn.dart';
import 'chat_event_reducer.dart';
import 'chat_models.dart';
import 'message_bubble.dart';
import 'timeline_notices.dart';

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
    required this.findOpen,
    required this.matchedIds,
    required this.selectedMatchId,
    required this.inset,
  });

  final String sessionId;
  final SessionChatState chatState;
  final bool connected;
  final List<List<TimelineMessageItem>> rows;
  final ScrollController controller;
  final ListController listController;
  final GlobalKey sliverKey;
  final GlobalKey selectedMessageKey;
  final bool findOpen;
  final Set<String> matchedIds;
  final String? selectedMatchId;
  final double inset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final session = ref.watch(
      sessionsProvider.select((state) => state.selectedSession),
    );
    final approvals = chatState.pendingApprovals;
    final notices = <Widget>[
      if (chatState.retryNotice != null)
        Text(
          chatState.retryNotice!,
          style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
        ),
      if (chatState.compacting)
        CompactionStatusLine(text: l10n.compactingContextNotice),
      if (session != null &&
          (chatState.contextOverflow || chatState.compactionError != null))
        ContextRecoveryCard(
          session: session,
          connected: connected,
          compacting: chatState.compacting,
          compactionError: chatState.compactionError,
          contextOverflow: chatState.contextOverflow,
        ),
    ];
    final itemCount = rows.length + approvals.length + notices.length;

    return CustomScrollView(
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
            separatorBuilder: (_, _) => const SizedBox(height: 18),
            itemBuilder: (context, index) {
              if (index < rows.length) {
                final row = rows[index];
                final canQuote =
                    session?.id == sessionId &&
                    !(session?.archived ?? true) &&
                    !(session?.workspaceMissing ?? true);
                Widget buildMessage(
                  TimelineMessageItem message,
                  bool expanded,
                ) => _buildSearchHighlight(
                  context,
                  message,
                  MessageBubble(
                    message: message,
                    sessionId: sessionId,
                    canQuote: canQuote,
                    executionExpanded: expanded,
                  ),
                );
                return Center(
                  key: ValueKey((sessionId, row.first.id)),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: conversationContentMaxWidth,
                    ),
                    child: row.first.role == 'assistant'
                        ? AssistantTurn(
                            messages: row,
                            buildMessage: buildMessage,
                            status:
                                index == rows.length - 1 &&
                                    session?.id == sessionId
                                ? session?.status
                                : null,
                          )
                        : buildMessage(row.first, false),
                  ),
                );
              }
              final approvalIndex = index - rows.length;
              if (approvalIndex < approvals.length) {
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: conversationContentMaxWidth,
                    ),
                    child: ApprovalRequestCard(
                      approval: approvals[approvalIndex],
                      session: session?.id == sessionId ? session : null,
                      enabled: connected,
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
        ),
      ],
    );
  }

  Widget _buildSearchHighlight(
    BuildContext context,
    TimelineMessageItem message,
    Widget child,
  ) {
    final matched = matchedIds.contains(message.id);
    final selected = message.id == selectedMatchId;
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
        padding: EdgeInsets.only(left: findOpen ? 7 : 0),
        child: child,
      ),
    );
  }
}
