import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import 'chat_models.dart';

typedef ConversationFindTarget = ({String messageId, int request});

class ConversationMatch {
  const ConversationMatch({
    required this.messageId,
    required this.before,
    required this.keyword,
    required this.after,
  });

  final String messageId;
  final String before;
  final String keyword;
  final String after;
}

/// One result per message, using the actual displayed user text or assistant
/// Markdown source. Hidden reasoning, tool parameters and attachments are excluded.
List<ConversationMatch> findConversationMessages(
  List<TimelineMessageItem> messages,
  String query,
) {
  final keyword = query.trim();
  if (keyword.isEmpty) return const [];
  final pattern = RegExp(
    RegExp.escape(keyword),
    caseSensitive: false,
    unicode: true,
  );
  String excerpt(String value) => value.replaceAll(RegExp(r'\s+'), ' ');
  final result = <ConversationMatch>[];
  for (final message in messages) {
    if (message.role != 'user' && message.role != 'assistant') continue;
    final text = message.role == 'user'
        ? message.displayText ?? message.text
        : message.text;
    final match = pattern.firstMatch(text);
    if (match == null) continue;
    var start = math.max(0, match.start - 24);
    var end = math.min(text.length, match.end + 64);
    // Do not split a supplementary Unicode character at the excerpt boundary.
    if (start > 0 &&
        text.codeUnitAt(start) >= 0xdc00 &&
        text.codeUnitAt(start) <= 0xdfff) {
      start--;
    }
    if (end < text.length &&
        text.codeUnitAt(end) >= 0xdc00 &&
        text.codeUnitAt(end) <= 0xdfff) {
      end++;
    }
    result.add(
      ConversationMatch(
        messageId: message.id,
        before:
            '${start > 0 ? '…' : ''}${excerpt(text.substring(start, match.start))}',
        keyword: excerpt(match.group(0)!),
        after:
            '${excerpt(text.substring(match.end, end))}${end < text.length ? '…' : ''}',
      ),
    );
  }
  return result;
}

class ConversationFindBar extends StatelessWidget {
  const ConversationFindBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.matches,
    required this.selectedIndex,
    required this.loading,
    required this.onChanged,
    required this.onNavigate,
    required this.onClose,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final List<ConversationMatch> matches;
  final int selectedIndex;
  final bool loading;
  final ValueChanged<String> onChanged;
  final ValueChanged<int> onNavigate;
  final VoidCallback onClose;

  KeyEventResult _handleKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (!controller.value.composing.isCollapsed) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      onClose();
      return KeyEventResult.handled;
    }
    if ((key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter) &&
        !HardwareKeyboard.instance.isControlPressed &&
        !HardwareKeyboard.instance.isMetaPressed &&
        !HardwareKeyboard.instance.isAltPressed) {
      onNavigate(HardwareKeyboard.instance.isShiftPressed ? -1 : 1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final hasMatches = matches.isNotEmpty;
    final label = loading
        ? l10n.findLoading
        : controller.text.trim().isEmpty
        ? ''
        : !hasMatches
        ? l10n.paletteNoResults
        : l10n.findMatchCount(selectedIndex + 1, matches.length);
    final selected = hasMatches ? matches[selectedIndex] : null;
    return Focus(
      canRequestFocus: false,
      onKeyEvent: _handleKey,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: surfaces.sheet,
          border: Border(bottom: BorderSide(color: surfaces.border)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
          child: Align(
            alignment: Alignment.center,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: conversationContentMaxWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('conversation_find_input'),
                          controller: controller,
                          focusNode: focusNode,
                          style: const TextStyle(fontSize: 13),
                          onChanged: onChanged,
                          decoration: InputDecoration(
                            isDense: true,
                            prefixIcon: const Icon(
                              LucideIcons.search,
                              size: 16,
                            ),
                            hintText: l10n.findPlaceholder,
                          ),
                        ),
                      ),
                      if (label.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 11,
                              color: surfaces.inkSecondary,
                            ),
                          ),
                        ),
                      IconButton(
                        tooltip: l10n.findPrevious,
                        icon: const Icon(LucideIcons.chevronUp, size: 17),
                        onPressed: hasMatches ? () => onNavigate(-1) : null,
                      ),
                      IconButton(
                        tooltip: l10n.findNext,
                        icon: const Icon(LucideIcons.chevronDown, size: 17),
                        onPressed: hasMatches ? () => onNavigate(1) : null,
                      ),
                      IconButton(
                        tooltip: l10n.findClose,
                        icon: const Icon(LucideIcons.x, size: 16),
                        onPressed: onClose,
                      ),
                    ],
                  ),
                  if (selected != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 5, 4, 2),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: selected.before),
                            TextSpan(
                              text: selected.keyword,
                              style: TextStyle(
                                backgroundColor: Theme.of(context)
                                    .colorScheme
                                    .primaryContainer,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onPrimaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextSpan(text: selected.after),
                          ],
                        ),
                        key: const Key('conversation_find_excerpt'),
                        style: TextStyle(
                          fontSize: 12,
                          color: surfaces.inkSecondary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
