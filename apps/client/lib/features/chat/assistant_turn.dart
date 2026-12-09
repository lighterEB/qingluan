import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import '../session/session_status_style.dart';
import 'chat_models.dart';
import 'timeline_fold.dart';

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
  });

  final List<TimelineMessageItem> messages;
  final Widget Function(TimelineMessageItem message, bool expanded)
  buildMessage;
  final SessionRunStatus? status;

  @override
  ConsumerState<AssistantTurn> createState() => _AssistantTurnState();
}

class _AssistantTurnState extends ConsumerState<AssistantTurn> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final showThinking = ref.watch(
      appearanceProvider.select((appearance) => appearance.showThinking),
    );
    final calls = [for (final message in widget.messages) ...message.toolCalls];
    final hasThinking =
        showThinking &&
        widget.messages.any(
          (message) => message.thinking?.trim().isNotEmpty ?? false,
        );
    final hasDetails = hasThinking || calls.isNotEmpty;
    final successful = calls.where((call) => call.isSuccessful).length;
    final failed = calls.where((call) => call.status == 'failed').length;
    final status = widget.status;
    final statusStyle = status == null
        ? null
        : sessionStatusStyle(context, status);
    final summary = [
      l10n.executionProcessLabel,
      if (calls.isNotEmpty) l10n.executionToolCount(calls.length),
      if (successful > 0) l10n.executionToolSuccessCount(successful),
      if (failed > 0) l10n.executionToolFailureCount(failed),
    ].join(' · ');
    final visibleMessages = widget.messages.where(
      (message) =>
          message.role != 'assistant' ||
          message.text.isNotEmpty ||
          message.attachments.isNotEmpty ||
          message.isAborted ||
          message.hasError ||
          (_expanded &&
              (message.toolCalls.isNotEmpty ||
                  (showThinking &&
                      (message.thinking?.trim().isNotEmpty ?? false)))) ||
          message.toolCalls.any((call) => !call.isSuccessful),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasDetails || status?.isBusy == true)
          InkWell(
            key: const Key('assistant_turn_toggle'),
            borderRadius: BorderRadius.circular(QingluanRadius.sm),
            hoverColor: surfaces.hover,
            onTap: hasDetails
                ? () => toggleTimelineFold(
                    context,
                    () => setState(() => _expanded = !_expanded),
                  )
                : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  if (hasDetails) ...[
                    Icon(
                      _expanded
                          ? LucideIcons.chevronDown
                          : LucideIcons.chevronRight,
                      size: 16,
                      color: surfaces.inkMuted,
                    ),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(
                      hasDetails ? summary : '',
                      style: TextStyle(
                        fontSize: 12,
                        color: surfaces.inkSecondary,
                      ),
                    ),
                  ),
                  if (statusStyle != null && status != SessionRunStatus.idle)
                    Text(
                      statusStyle.label,
                      style: TextStyle(fontSize: 12, color: statusStyle.color),
                    ),
                ],
              ),
            ),
          ),
        for (final message in visibleMessages)
          Padding(
            key: ValueKey(message.id),
            padding: const EdgeInsets.only(top: 4),
            child: widget.buildMessage(message, _expanded),
          ),
      ],
    );
  }
}
