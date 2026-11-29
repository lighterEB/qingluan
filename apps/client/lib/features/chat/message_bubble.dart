import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_composer_drafts.dart';
import 'chat_models.dart';
import 'tool_call_card.dart';

class MessageBubble extends ConsumerWidget {
  const MessageBubble({
    super.key,
    required this.message,
    this.sessionId = '',
    this.canQuote = false,
  });

  final TimelineMessageItem message;
  final String sessionId;
  final bool canQuote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visibleText = message.displayText ?? message.text;
    final onQuote =
        canQuote &&
            visibleText.trim().isNotEmpty &&
            (message.role == 'user' || message.stopReason != null)
        ? () => ref
              .read(composerQuoteRequestProvider.notifier)
              .request(sessionId, visibleText)
        : null;
    if (message.role == 'user') {
      return _UserMessageBubble(message: message, onQuote: onQuote);
    }
    if (message.role == 'compaction') {
      return _CompactionNotice(message: message);
    }
    return _AssistantMessageBlock(message: message, onQuote: onQuote);
  }
}

IconButton _quoteButton(
  AppLocalizations l10n,
  QingluanSurfaceColors surfaces,
  VoidCallback? onPressed,
) => IconButton(
  iconSize: 14,
  padding: EdgeInsets.zero,
  constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
  tooltip: l10n.quoteMessage,
  icon: Icon(LucideIcons.quote, color: surfaces.inkMuted),
  onPressed: onPressed,
);

class _UserMessageBubble extends StatelessWidget {
  const _UserMessageBubble({required this.message, this.onQuote});

  final TimelineMessageItem message;
  final VoidCallback? onQuote;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final displayText = message.displayText ?? message.text;
    return LayoutBuilder(
      builder: (context, constraints) {
        final ratio = constraints.maxWidth < 680 ? 0.86 : 0.78;
        return Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth * ratio),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: surfaces.subtle,
                borderRadius: BorderRadius.circular(QingluanRadius.bubble),
                border: Border.all(color: surfaces.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final attachment in message.attachments)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _TimelineAttachmentDisplay(attachment: attachment),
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
                  if (displayText.isNotEmpty)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (onQuote != null)
                            _quoteButton(l10n, surfaces, onQuote),
                          IconButton(
                            iconSize: 14,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 22,
                              minHeight: 22,
                            ),
                            tooltip: l10n.copy,
                            icon: Icon(
                              LucideIcons.copy,
                              color: surfaces.inkMuted,
                            ),
                            onPressed: () {
                              Clipboard.setData(
                                ClipboardData(text: displayText),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(l10n.copied)),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TimelineAttachmentDisplay extends StatelessWidget {
  const _TimelineAttachmentDisplay({required this.attachment});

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
          ClipRRect(
            borderRadius: BorderRadius.circular(QingluanRadius.md),
            child: Image.memory(
              imageBytes,
              width: 220,
              height: 150,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  _attachmentIcon(surfaces),
            ),
          )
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

class _AssistantMessageBlock extends ConsumerStatefulWidget {
  const _AssistantMessageBlock({required this.message, this.onQuote});

  final TimelineMessageItem message;
  final VoidCallback? onQuote;

  @override
  ConsumerState<_AssistantMessageBlock> createState() =>
      _AssistantMessageBlockState();
}

class _AssistantMessageBlockState
    extends ConsumerState<_AssistantMessageBlock> {
  bool _showThinking = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final allowThinking = ref.watch(
      appearanceProvider.select((a) => a.showThinking),
    );
    final msg = widget.message;
    final hasThinking =
        allowThinking &&
        msg.thinking != null &&
        msg.thinking!.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasThinking) ...[
          InkWell(
            borderRadius: BorderRadius.circular(QingluanRadius.sm),
            hoverColor: surfaces.hover,
            splashColor: surfaces.pressed,
            highlightColor: surfaces.pressed,
            onTap: () => setState(() => _showThinking = !_showThinking),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _showThinking
                        ? LucideIcons.chevronDown
                        : LucideIcons.chevronRight,
                    size: 16,
                    color: surfaces.inkMuted,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    l10n.thinkingContentLabel,
                    style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
                  ),
                ],
              ),
            ),
          ),
          if (_showThinking)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: surfaces.subtle,
                borderRadius: BorderRadius.circular(QingluanRadius.md),
                border: Border.all(color: surfaces.border),
              ),
              child: SelectableText(
                msg.thinking!,
                style: TextStyle(fontSize: 12.5, color: surfaces.inkSecondary),
              ),
            ),
        ],
        if (msg.text.isNotEmpty)
          SelectableText(
            msg.text,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: surfaces.ink),
          ),
        for (final call in msg.toolCalls) ToolCallAccordion(call: call),
        if (msg.errorMessage != null && msg.errorMessage!.isNotEmpty) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: scheme.errorContainer,
              borderRadius: BorderRadius.circular(QingluanRadius.md),
            ),
            child: Text(
              msg.errorMessage!,
              style: TextStyle(fontSize: 12.5, color: scheme.onErrorContainer),
            ),
          ),
        ],
        if (msg.text.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  IconButton(
                    iconSize: 14,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 24,
                      minHeight: 24,
                    ),
                    tooltip: l10n.copy,
                    icon: Icon(LucideIcons.copy, color: surfaces.inkMuted),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: msg.text));
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(l10n.copied)));
                    },
                  ),
                  if (widget.onQuote != null)
                    _quoteButton(l10n, surfaces, widget.onQuote),
                  if (msg.modelId != null) ...[
                    const SizedBox(width: 6),
                    Text(
                      msg.modelId!,
                      style: TextStyle(fontSize: 11, color: surfaces.inkMuted),
                    ),
                  ],
                ],
              ),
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
