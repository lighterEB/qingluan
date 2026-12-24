import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../chat/chat_models.dart';
import '../chat/chat_provider.dart';
import '../chat/tool_call_details.dart';
import '../chat/tool_text_section.dart';
import 'context_breakdown.dart';
import 'inspector_models.dart';

class ContextRecords extends ConsumerStatefulWidget {
  const ContextRecords({
    super.key,
    required this.sessionId,
    required this.item,
    required this.showAll,
    required this.onMore,
  });
  final String sessionId;
  final SessionContextBreakdownItem item;
  final bool showAll;
  final VoidCallback onMore;
  @override
  ConsumerState<ContextRecords> createState() => _RecordsState();
}

class _RecordsState extends ConsumerState<ContextRecords> {
  static const _initial = 8;
  (String?, String?, int, int)? _open;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final s = context.surfaces;
    final item = widget.item;
    final title = contextCategoryStyle(
      item.id,
      l,
      Theme.of(context).colorScheme,
      s,
    ).label;
    final visible = widget.showAll ? item.details : item.details.take(_initial);
    final extra = item.details.length - visible.length;
    final thinking = item.id == 'thinking';
    final allowed =
        !thinking ||
        ref.watch(appearanceProvider.select((a) => a.showThinking));
    final ids = visible.map((p) => p.messageId).whereType<String>().toSet();
    final messages = <String, TimelineMessageItem>{};
    if (allowed && ids.isNotEmpty) {
      final history = ref.watch(
        chatProvider.select(
          (state) => state.forSession(widget.sessionId).messages,
        ),
      );
      for (final message in history) {
        if (ids.contains(message.id)) messages[message.id] = message;
      }
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 3, 10, 6),
      child: DefaultTextStyle.merge(
        style: TextStyle(fontSize: 11.5, color: s.inkSecondary),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (item.id == 'unclassified') Text(l.contextUnattributed),
            if (!allowed) Text(l.contextThinkingHidden),
            for (final (index, part) in visible.indexed)
              _row(part, index, title, messages[part.messageId], l),
            if (extra > 0)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: widget.onMore,
                  child: Text(l.contextMoreParts(extra)),
                ),
              )
            else if (item.count > visible.length)
              Text(l.contextLargestParts(visible.length, item.count)),
          ],
        ),
      ),
    );
  }

  Widget _row(
    ContextPart part,
    int index,
    String title,
    TimelineMessageItem? msg,
    AppLocalizations l,
  ) {
    final key = (part.messageId, part.toolCallId, part.source, index);
    final call = part.toolCallId == null
        ? null
        : msg?.toolCalls.where((c) => c.id == part.toolCallId).firstOrNull;
    final thinking = widget.item.id == 'thinking';
    final text = thinking
        ? msg?.thinking
        : widget.item.id == 'messages'
        ? msg?.displayText ?? msg?.text
        : null;
    final canOpen = call != null || text?.isNotEmpty == true;
    final expanded = canOpen && key == _open;
    final label = part.label.isNotEmpty
        ? part.label
        : part.source == 0
        ? title
        : '$title #${part.source}';
    return Column(
      key: ValueKey(key),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          expanded: canOpen ? expanded : null,
          child: InkWell(
            onTap: canOpen
                ? () => setState(() => _open = expanded ? null : key)
                : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Expanded(
                    child: Tooltip(
                      message: '$label · ${part.tokens} Token',
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if (canOpen)
                    Icon(
                      expanded
                          ? LucideIcons.chevronDown
                          : LucideIcons.chevronRight,
                      size: 12,
                      color: context.surfaces.inkMuted,
                    ),
                  const SizedBox(width: 8),
                  Text(
                    formatCompactTokens(part.tokens),
                    style: TextStyle(color: context.surfaces.inkMuted),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (expanded)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: call != null
                ? ToolCallDetails(call: call, preview: toolCallPreview(call, l))
                : ToolTextSection(
                    label: thinking
                        ? title
                        : msg?.role == 'user'
                        ? l.contextUser
                        : l.contextAssistant,
                    text: text!,
                    copyTooltip: l.copy,
                  ),
          ),
      ],
    );
  }
}
