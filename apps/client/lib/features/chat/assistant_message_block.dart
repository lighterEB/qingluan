import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../inspector/html_artifact.dart';
import '../inspector/inspector_provider.dart';
import '../settings/settings_models.dart';
import 'chat_models.dart';
import 'message_bubble.dart';
import 'message_timestamp.dart';
import 'streaming_markdown.dart';
import 'timeline_notices.dart';
import 'tool_call_card.dart';

class AssistantMessageBlock extends ConsumerStatefulWidget {
  const AssistantMessageBlock({
    super.key,
    required this.message,
    required this.executionExpanded,
    required this.showMeta,
    required this.streaming,
    this.onQuote,
  });

  final TimelineMessageItem message;
  final VoidCallback? onQuote;
  final bool executionExpanded;
  final bool showMeta;
  final bool streaming;

  @override
  ConsumerState<AssistantMessageBlock> createState() =>
      _AssistantMessageBlockState();
}

class _AssistantMessageBlockState extends ConsumerState<AssistantMessageBlock> {
  bool _hovered = false;
  bool _focused = false;

  String? _buildMetaTooltip(
    AppLocalizations l10n,
    TimelineMessageItem msg,
    ({String label, String tooltip})? stamp,
  ) {
    final lines = <String>[
      if (msg.thinkingLevel != null &&
          msg.thinkingLevel!.isNotEmpty &&
          msg.thinkingLevel != 'off')
        l10n.messageMetaThinking(thinkingLevelLabel(l10n, msg.thinkingLevel!)),
      if (msg.durationMs != null)
        l10n.messageMetaDuration(formatDurationMs(msg.durationMs!)),
      if (msg.usage case final usage?) ...[
        l10n.messageMetaUsage(usage.totalTokens, usage.input, usage.output),
        if (usage.cacheRead > 0 || usage.cacheWrite > 0)
          l10n.messageMetaCache(usage.cacheRead, usage.cacheWrite),
        if (usage.reasoning != null && usage.reasoning! > 0)
          l10n.messageMetaReasoning(usage.reasoning!),
      ],
      if (stamp != null) stamp.tooltip,
    ];
    return lines.isEmpty ? null : lines.join('\n');
  }

  Widget _buildThinking(
    AppLocalizations l10n,
    QingluanSurfaceColors surfaces,
    String thinking,
    bool reduced,
  ) => AnimatedSize(
    duration: reduced ? Duration.zero : QingluanMotion.standard,
    curve: QingluanMotion.easing,
    alignment: Alignment.topLeft,
    child: widget.executionExpanded
        ? Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: surfaces.subtle.withValues(alpha: 0.7),
              borderRadius: const BorderRadius.horizontal(
                right: Radius.circular(QingluanRadius.sm),
              ),
              border: Border(
                left: BorderSide(color: surfaces.borderStrong, width: 2),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.thinkingContentLabel,
                  style: TextStyle(fontSize: 11, color: surfaces.inkMuted),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  thinking,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: surfaces.inkSecondary,
                  ),
                ),
              ],
            ),
          )
        : const SizedBox.shrink(),
  );

  Widget _buildFooter(
    AppLocalizations l10n,
    QingluanSurfaceColors surfaces,
    TimelineMessageItem msg,
  ) {
    final stamp = widget.showMeta
        ? formatMessageTimestamp(msg.timestamp)
        : null;
    final metaText = widget.showMeta
        ? [
            ?msg.assistantName,
            ?msg.modelId,
            if (msg.durationMs != null) formatDurationMs(msg.durationMs!),
            if (stamp != null) stamp.label,
          ].join(' · ')
        : '';
    final metaTooltip = widget.showMeta
        ? _buildMetaTooltip(l10n, msg, stamp)
        : null;
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          children: [
            buildMessageCopyButton(l10n, surfaces, msg.text),
            if (widget.onQuote case final onQuote?)
              buildMessageQuoteButton(l10n, surfaces, onQuote),
            if (metaText.isNotEmpty) ...[
              const SizedBox(width: 6),
              Flexible(
                child: Tooltip(
                  message: metaTooltip ?? '',
                  child: Text(
                    metaText,
                    key: const Key('assistant_meta_line'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: surfaces.inkMuted),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final allowThinking = ref.watch(
      appearanceProvider.select((a) => a.showThinking),
    );
    final reduced = MediaQuery.disableAnimationsOf(context);
    final msg = widget.message;
    final hasThinking =
        allowThinking &&
        msg.thinking != null &&
        msg.thinking!.trim().isNotEmpty;
    final active = _hovered || _focused;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Focus(
        canRequestFocus: false,
        onFocusChange: (value) => setState(() => _focused = value),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasThinking)
              _buildThinking(l10n, surfaces, msg.thinking!, reduced),
            if (msg.text.isNotEmpty)
              StreamingMarkdown(
                text: msg.text,
                animate:
                    widget.streaming &&
                    msg.stopReason == null &&
                    !msg.hasError &&
                    !reduced,
                onOpenHtml: (source) => ref
                    .read(inspectorProvider.notifier)
                    .openArtifact(
                      HtmlArtifact(
                        title: l10n.artifactHtmlTitle,
                        source: source,
                      ),
                    ),
              ),
            for (final attachment in msg.attachments)
              TimelineAttachmentDisplay(attachment: attachment),
            for (final call in msg.toolCalls)
              if (widget.executionExpanded || !call.isSuccessful)
                ToolCallAccordion(key: ValueKey(call.id), call: call),
            if (msg.isAborted || msg.hasError) ...[
              const SizedBox(height: 6),
              MessageOutcomeBanner(message: msg),
            ],
            if (msg.text.isNotEmpty &&
                ((widget.showMeta && msg.stopReason != null) || active))
              _buildFooter(l10n, surfaces, msg),
          ],
        ),
      ),
    );
  }
}
