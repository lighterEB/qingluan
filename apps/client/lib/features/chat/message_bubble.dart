import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/copy_feedback_button.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_composer_drafts.dart';
import 'assistant_message_block.dart';
import 'chat_models.dart';
import 'message_image.dart';
import 'message_timestamp.dart';

class MessageBubble extends ConsumerWidget {
  const MessageBubble({
    super.key,
    required this.message,
    this.sessionId = '',
    this.canQuote = false,
    this.streaming = false,
    this.executionExpanded = false,
    this.showMeta = true,
    this.searchMatched = false,
    this.searchSelected = false,
  });

  final TimelineMessageItem message;
  final String sessionId;
  final bool canQuote;
  final bool streaming;
  final bool executionExpanded;
  final bool showMeta;
  final bool searchMatched;
  final bool searchSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visibleText = message.displayText ?? message.text;
    final canQuoteAssistant =
        showMeta &&
        message.stopReason != null &&
        message.stopReason != 'toolUse';
    final onQuote =
        canQuote &&
            visibleText.trim().isNotEmpty &&
            (message.role == 'user' || canQuoteAssistant)
        ? () => ref
              .read(composerQuoteRequestProvider.notifier)
              .request(sessionId, visibleText)
        : null;
    if (message.role == 'user') {
      return _UserMessageBubble(
        message: message,
        showTime: ref.watch(appearanceProvider.select((p) => p.showTime)),
        onQuote: onQuote,
        searchMatched: searchMatched,
        searchSelected: searchSelected,
      );
    }
    if (message.role == 'compaction') {
      return _CompactionNotice(message: message);
    }
    return AssistantMessageBlock(
      key: ValueKey((sessionId, message.id)),
      message: message,
      streaming: streaming && !searchMatched,
      onQuote: onQuote,
      executionExpanded: executionExpanded,
      showMeta: showMeta,
    );
  }
}

final _messageActionStyle = IconButton.styleFrom(
  minimumSize: const Size.square(24),
  maximumSize: const Size.square(24),
  padding: EdgeInsets.zero,
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  visualDensity: VisualDensity.standard,
);

Widget buildMessageQuoteButton(
  AppLocalizations l10n,
  QingluanSurfaceColors surfaces,
  VoidCallback onPressed,
) => ActionFeedbackIconButton(
  icon: LucideIcons.quote,
  tooltip: l10n.quoteMessage,
  doneTooltip: l10n.quoted,
  iconSize: 13.5,
  color: surfaces.inkMuted,
  style: _messageActionStyle,
  duration: const Duration(milliseconds: 1000),
  onTrigger: () {
    onPressed();
    return true;
  },
);

Widget buildMessageCopyButton(
  AppLocalizations l10n,
  QingluanSurfaceColors surfaces,
  String text,
) => CopyFeedbackButton(
  textProvider: () => text,
  tooltip: l10n.copy,
  iconSize: 13.5,
  color: surfaces.inkMuted,
  style: _messageActionStyle,
);

Widget _timestampText(
  ({String label, String tooltip}) stamp,
  QingluanSurfaceColors surfaces,
) => Tooltip(
  message: stamp.tooltip,
  child: Text(
    stamp.label,
    key: const Key('message_timestamp'),
    style: TextStyle(fontSize: 11, color: surfaces.inkMuted),
  ),
);

class _UserMessageBubble extends StatelessWidget {
  final bool showTime;
  const _UserMessageBubble({
    required this.message,
    required this.showTime,
    this.onQuote,
    this.searchMatched = false,
    this.searchSelected = false,
  });

  final TimelineMessageItem message;
  final VoidCallback? onQuote;
  final bool searchMatched;
  final bool searchSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final displayText = message.displayText ?? message.text;
    final stamp = showTime ? formatMessageTimestamp(message.timestamp) : null;
    final border = searchSelected
        ? Border.all(color: scheme.primary, width: 1.8)
        : searchMatched
        ? Border.all(color: surfaces.borderStrong, width: 1.5)
        : Border.all(color: surfaces.border);
    final showFooter = displayText.isNotEmpty || stamp != null;
    return LayoutBuilder(
      builder: (context, constraints) {
        final ratio = constraints.maxWidth < 680 ? 0.86 : 0.78;
        return Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth * ratio),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  key: const Key('user_message_bubble'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: surfaces.subtle,
                    borderRadius: BorderRadius.circular(QingluanRadius.bubble),
                    border: border,
                  ),
                  child: IntrinsicWidth(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final attachment in message.attachments)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: TimelineAttachmentDisplay(
                              attachment: attachment,
                            ),
                          ),
                        for (final fileRef in message.fileRefs)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: _FileReferenceLabel(path: fileRef),
                          ),
                        if (displayText.isNotEmpty)
                          SelectableText(
                            displayText,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: surfaces.ink),
                          ),
                      ],
                    ),
                  ),
                ),
                if (showFooter)
                  Padding(
                    padding: const EdgeInsets.only(top: 3, right: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (stamp != null) _timestampText(stamp, surfaces),
                        if (stamp != null && displayText.isNotEmpty)
                          const SizedBox(width: 4),
                        if (displayText.isNotEmpty)
                          buildMessageCopyButton(l10n, surfaces, displayText),
                        if (onQuote case final quote?)
                          buildMessageQuoteButton(l10n, surfaces, quote),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class TimelineAttachmentDisplay extends StatelessWidget {
  const TimelineAttachmentDisplay({super.key, required this.attachment});

  final TimelineAttachmentItem attachment;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final imageBytes = attachment.imageBytes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (imageBytes != null)
          MessageImage(image: MemoryImage(imageBytes), label: attachment.name)
        else
          _attachmentIcon(surfaces),
        const SizedBox(height: 4),
        Text(
          attachment.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: surfaces.inkMuted),
        ),
      ],
    );
  }

  Widget _attachmentIcon(QingluanSurfaceColors surfaces) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: surfaces.sheet,
        borderRadius: BorderRadius.circular(QingluanRadius.md),
        border: Border.all(color: surfaces.border),
      ),
      child: Icon(
        attachment.kind == 'image' ? LucideIcons.image : LucideIcons.fileText,
        size: 16,
        color: surfaces.inkMuted,
      ),
    );
  }
}

class _FileReferenceLabel extends StatelessWidget {
  const _FileReferenceLabel({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(LucideIcons.file, size: 14, color: surfaces.inkMuted),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            path,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: surfaces.inkMuted),
          ),
        ),
      ],
    );
  }
}

class _CompactionNotice extends StatelessWidget {
  const _CompactionNotice({required this.message});

  final TimelineMessageItem message;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: surfaces.subtle,
        borderRadius: BorderRadius.circular(QingluanRadius.md),
        border: Border.all(color: surfaces.border),
      ),
      child: Text(
        l10n.compactedContextNotice(message.text),
        style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
      ),
    );
  }
}
