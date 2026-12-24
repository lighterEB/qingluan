import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import 'chat_event_reducer.dart';
import 'chat_models.dart';
import 'timeline_fold.dart';
import 'turn_activity_bar.dart';

/// Presentation-only rows. Preserve the original message identities and order.
List<List<TimelineMessageItem>> groupTimelineMessages(
  List<TimelineMessageItem> messages,
) {
  final rows = <List<TimelineMessageItem>>[];
  var index = 0;
  while (index < messages.length) {
    if (messages[index].role != 'assistant') {
      rows.add([messages[index++]]);
      continue;
    }
    final start = index++;
    var end = index;
    // A compaction between assistant messages is part of the same exchange.
    // Trailing compactions remain independent notices.
    while (index < messages.length &&
        (messages[index].role == 'assistant' ||
            messages[index].role == 'compaction')) {
      if (messages[index++].role == 'assistant') end = index;
    }
    rows.add(messages.sublist(start, end));
    index = end;
  }
  return rows;
}

class AssistantTurn extends ConsumerStatefulWidget {
  const AssistantTurn({
    super.key,
    required this.messages,
    required this.buildMessage,
    this.status,
    this.chatState,
  });

  final List<TimelineMessageItem> messages;
  final SessionRunStatus? status;
  final SessionChatState? chatState;
  final Widget Function(
    TimelineMessageItem message,
    bool expanded, {
    bool showMeta,
  })
  buildMessage;

  @override
  ConsumerState<AssistantTurn> createState() => _AssistantTurnState();
}

class _AssistantTurnState extends ConsumerState<AssistantTurn> {
  bool? _expandedOverride;

  String _summary(AppLocalizations l, List<ToolCallItem> calls) {
    final counts = <String, int>{};
    for (final call in calls) {
      final category = switch (call.name) {
        'bash' || 'powershell' => 'shell',
        'read' => 'read',
        'edit' || 'write' => 'edit',
        'grep' || 'find' || 'ls' => 'search',
        'web_search' || 'websearch' => 'web',
        _ => 'other',
      };
      counts[category] = (counts[category] ?? 0) + 1;
    }
    return counts.entries
        .map(
          (e) => switch (e.key) {
            'shell' => l.summaryShell(e.value),
            'read' => l.summaryRead(e.value),
            'edit' => l.summaryEdit(e.value),
            'search' => l.summarySearch(e.value),
            'web' => l.summaryWeb(e.value),
            _ => l.summaryOther(e.value),
          },
        )
        .join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final showThinking = ref.watch(
      appearanceProvider.select((appearance) => appearance.showThinking),
    );
    final calls = [for (final message in widget.messages) ...message.toolCalls];
    final fold = ref.watch(
      appearanceProvider.select((value) => value.foldTools),
    );
    final hasThinking =
        showThinking &&
        widget.messages.any((m) => m.thinking?.trim().isNotEmpty ?? false);
    final hasDetails = calls.isNotEmpty || hasThinking;
    final showNodes = hasDetails && (_expandedOverride ?? !fold);
    final summary = calls.isNotEmpty
        ? _summary(l10n, calls)
        : l10n.thinkingContentLabel;
    final visibleMessages = widget.messages.indexed
        .where((entry) {
          final (index, msg) = entry;
          if (msg.role != 'assistant' ||
              !msg.hasError ||
              msg.text.isNotEmpty ||
              msg.attachments.isNotEmpty ||
              msg.toolCalls.isNotEmpty ||
              (msg.thinking?.isNotEmpty ?? false) ||
              index + 1 == widget.messages.length) {
            return true;
          }
          final next = widget.messages[index + 1];
          return next.role != 'assistant' ||
              (next.hasError && next.errorMessage != msg.errorMessage);
        })
        .map((entry) => entry.$2)
        .where(
          (message) =>
              message.role != 'assistant' ||
              message.text.isNotEmpty ||
              message.attachments.isNotEmpty ||
              message.isAborted ||
              message.hasError ||
              (showNodes &&
                  (message.toolCalls.isNotEmpty ||
                      (showThinking &&
                          (message.thinking?.trim().isNotEmpty ?? false)))),
        )
        .toList(growable: false);
    String? lastTextMessageId;
    for (final message in visibleMessages.reversed) {
      if (message.role == 'assistant' && message.text.isNotEmpty) {
        lastTextMessageId = message.id;
        break;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasDetails || widget.status != null)
          TurnActivityBar(
            status: widget.status,
            chatState: widget.chatState,
            messages: widget.messages,
            summary: summary,
            expanded: showNodes,
            onToggle: hasDetails
                ? () => toggleTimelineFold(
                    context,
                    () => setState(() => _expandedOverride = !showNodes),
                  )
                : null,
          ),
        for (final message in visibleMessages)
          Padding(
            key: ValueKey(message.id),
            padding: const EdgeInsets.only(top: 4),
            child: widget.buildMessage(
              message,
              showNodes,
              showMeta: message.id == lastTextMessageId,
            ),
          ),
      ],
    );
  }
}
