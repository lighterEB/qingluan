import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_highlight/languages/all.dart';
import 'package:re_highlight/re_highlight.dart';
import 'package:re_highlight/styles/github-dark.dart';
import 'package:re_highlight/styles/github.dart';

import '../../app/copy_feedback_button.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../inspector/html_artifact.dart';
import 'timeline_fold.dart';

const _previewLines = 24;
// Large source blocks remain readable without synchronously tokenizing them.
const _maxHighlightCharacters = 48000;
final _highlighter = Highlight()..registerLanguages(builtinAllLanguages);

TextSpan highlightCode(
  String code,
  String? language,
  TextStyle style,
  bool dark,
) {
  final name = language?.trim().toLowerCase();
  if (name == null ||
      name.isEmpty ||
      code.length > _maxHighlightCharacters ||
      _highlighter.getLanguage(name) == null) {
    return TextSpan(text: code, style: style);
  }
  final result = _highlighter.highlight(code: code, language: name);
  final renderer = TextSpanRenderer(
    style,
    dark ? githubDarkTheme : githubTheme,
  );
  result.render(renderer);
  return renderer.span ?? TextSpan(text: code, style: style);
}

/// Shared selectable code body for conversation and artifact source views.
class NumberedCodeSource extends StatefulWidget {
  const NumberedCodeSource({
    super.key,
    required this.lines,
    this.language,
    this.wrap = false,
    this.fontSize,
  });
  final bool wrap;
  final double? fontSize;

  final List<String> lines;
  final String? language;

  @override
  State<NumberedCodeSource> createState() => _NumberedCodeSourceState();
}

class _NumberedCodeSourceState extends State<NumberedCodeSource> {
  String? _cachedSource;
  String? _cachedLanguage;
  bool? _cachedDark;
  double? _cachedFontSize;
  Color? _cachedColor;
  TextSpan? _cachedSpan;

  TextSpan _resolveSpan(
    String source,
    String? language,
    TextStyle style,
    bool dark,
  ) {
    if (_cachedSpan != null &&
        _cachedSource == source &&
        _cachedLanguage == language &&
        _cachedDark == dark &&
        _cachedFontSize == style.fontSize &&
        _cachedColor == style.color) {
      return _cachedSpan!;
    }
    final span = highlightCode(source, language, style, dark);
    _cachedSource = source;
    _cachedLanguage = language;
    _cachedDark = dark;
    _cachedFontSize = style.fontSize;
    _cachedColor = style.color;
    _cachedSpan = span;
    return span;
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final theme = Theme.of(context);
    final style = (theme.textTheme.bodySmall ?? const TextStyle()).copyWith(
      color: surfaces.ink,
      fontSize: widget.fontSize,
      fontFamily: QingluanFonts.mono,
      fontFamilyFallback: QingluanFonts.monoFallback,
      height: 1.5,
    );
    final strut = StrutStyle.fromTextStyle(style, forceStrutHeight: true);
    final source = widget.lines.join('\n');
    final span = _resolveSpan(
      source,
      widget.language,
      style,
      theme.brightness == Brightness.dark,
    );
    final body = SelectableText.rich(
      span,
      key: const Key('code_source'),
      style: style,
      strutStyle: strut,
    );
    if (widget.wrap) {
      return Padding(padding: const EdgeInsets.all(12), child: body);
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            List.generate(
              widget.lines.length,
              (index) => '${index + 1}',
            ).join('\n'),
            key: const Key('code_line_numbers'),
            textAlign: TextAlign.right,
            style: style.copyWith(color: surfaces.inkMuted),
            strutStyle: strut,
          ),
          const SizedBox(width: 14),
          body,
        ],
      ),
    );
  }
}

class MessageCodeBlock extends ConsumerStatefulWidget {
  const MessageCodeBlock({
    super.key,
    required this.code,
    this.language,
    this.onOpenHtml,
  });

  final String code;
  final String? language;
  final ValueChanged<String>? onOpenHtml;

  @override
  ConsumerState<MessageCodeBlock> createState() => _MessageCodeBlockState();
}

class _MessageCodeBlockState extends ConsumerState<MessageCodeBlock> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final theme = Theme.of(context);
    final source = widget.code;
    // Markdown adds a terminal newline. Keep it in clipboard data, not as a
    // phantom numbered line at the end of the displayed code.
    final lines =
        (source.endsWith('\n')
                ? source.substring(0, source.length - 1)
                : source)
            .split('\n');
    final foldable = lines.length > _previewLines;
    final visible = foldable && !_expanded
        ? lines.take(_previewLines).toList()
        : lines;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                widget.language ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: surfaces.inkMuted,
                ),
              ),
            ),
            if (isHtmlLanguage(widget.language) && widget.onOpenHtml != null)
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(LucideIcons.panelRightOpen, size: 15),
                label: Text(l10n.artifactOpenPanel),
                onPressed: () => widget.onOpenHtml!(source),
              ),
            CopyFeedbackButton(
              textProvider: () => source,
              tooltip: l10n.copyCode,
              iconSize: 15,
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        Divider(height: 1, color: surfaces.border),
        NumberedCodeSource(
          lines: visible,
          language: widget.language,
          wrap: ref.watch(appearanceProvider.select((p) => p.wrapCode)),
          fontSize: ref.watch(appearanceProvider.select((p) => p.codeFontSize)),
        ),
        if (foldable) ...[
          Divider(height: 1, color: surfaces.border),
          TimelineFoldButton(
            expanded: _expanded,
            label: _expanded
                ? l10n.collapseCode
                : l10n.expandCode(lines.length),
            onToggle: () => setState(() => _expanded = !_expanded),
          ),
        ],
      ],
    );
  }
}
