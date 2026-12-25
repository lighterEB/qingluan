import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import 'message_code_block.dart';
import 'message_image.dart';

class MessageMarkdown extends StatelessWidget {
  const MessageMarkdown({
    super.key,
    required this.text,
    this.onOpenHtml,
    this.animateNewBlocks = false,
  });

  final String text;
  final ValueChanged<String>? onOpenHtml;
  final bool animateNewBlocks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = context.surfaces;
    final body = theme.textTheme.bodyMedium!.copyWith(color: surfaces.ink);
    final code = _codeStyle(body);
    return _MessageMarkdownBody(
      animateNewBlocks:
          animateNewBlocks && !MediaQuery.disableAnimationsOf(context),
      data: text,
      selectable: true,
      // 插件默认菜单依赖 flutter/material.dart 的本地化，与应用的 material_ui 不通用。
      contextMenuBuilder: (context, state) =>
          AdaptiveTextSelectionToolbar.editableText(editableTextState: state),
      fitContent: false,
      softLineBreak: true,
      extensionSet: md.ExtensionSet.gitHubFlavored,
      builders: {'pre': _CodeBlockBuilder(onOpenHtml)},
      checkboxBuilder: (checked) => Icon(
        checked ? LucideIcons.squareCheck : LucideIcons.square,
        size: (body.fontSize ?? 14) + 1,
        color: checked ? theme.colorScheme.primary : surfaces.inkMuted,
      ),
      imageBuilder: (uri, _, alt) {
        final label = alt ?? '';
        return _isWebUri(uri)
            ? ExternalMessageImage(key: ValueKey(uri), uri: uri, alt: label)
            : Text(
                label.isEmpty
                    ? AppLocalizations.of(context)!.imageUnavailable
                    : label,
                style: body.copyWith(color: surfaces.inkSecondary),
              );
      },
      onTapLink: (_, href, _) => _openLink(context, href),
      // 显式指定全部文本与列表样式：应用使用独立 material_ui Theme，
      // flutter_markdown_plus 默认回退会读取 flutter/material.dart 的浅色默认主题。
      styleSheet: MarkdownStyleSheet(
        p: body,
        h1: theme.textTheme.headlineSmall?.copyWith(color: surfaces.ink),
        h2: theme.textTheme.titleLarge?.copyWith(color: surfaces.ink),
        h3: theme.textTheme.titleMedium?.copyWith(color: surfaces.ink),
        h4: theme.textTheme.titleSmall?.copyWith(color: surfaces.ink),
        h5: theme.textTheme.bodyLarge?.copyWith(
          color: surfaces.ink,
          fontWeight: FontWeight.w600,
        ),
        h6: body.copyWith(
          color: surfaces.inkSecondary,
          fontWeight: FontWeight.w600,
        ),
        em: body.copyWith(fontStyle: FontStyle.italic),
        strong: body.copyWith(fontWeight: FontWeight.w600),
        del: body.copyWith(
          decoration: TextDecoration.lineThrough,
          color: surfaces.inkMuted,
        ),
        img: body.copyWith(color: surfaces.inkSecondary),
        checkbox: body.copyWith(color: theme.colorScheme.primary),
        listIndent: 22,
        listBullet: body.copyWith(color: surfaces.inkSecondary),
        listBulletPadding: const EdgeInsets.only(right: 6),
        a: body.copyWith(
          color: theme.colorScheme.primary,
          decoration: TextDecoration.underline,
        ),
        code: code.copyWith(
          fontSize: body.fontSize != null ? body.fontSize! * 0.92 : null,
          backgroundColor: surfaces.subtle,
        ),
        blockSpacing: 12,
        blockquote: body.copyWith(color: surfaces.inkSecondary),
        blockquotePadding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        blockquoteDecoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: surfaces.borderStrong, width: 2),
          ),
        ),
        codeblockPadding: EdgeInsets.zero,
        codeblockDecoration: BoxDecoration(
          color: surfaces.codeBg,
          border: Border.all(color: surfaces.border),
          borderRadius: BorderRadius.circular(QingluanRadius.md),
        ),
        tableColumnWidth: const IntrinsicColumnWidth(),
        tableHead: body.copyWith(fontWeight: FontWeight.w600),
        tableBody: body,
        tableBorder: TableBorder.all(color: surfaces.border),
        tableCellsPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 6,
        ),
        horizontalRuleDecoration: BoxDecoration(
          border: Border(top: BorderSide(color: surfaces.border)),
        ),
      ),
    );
  }

  static bool _isWebUri(Uri uri) =>
      (uri.scheme == 'https' || uri.scheme == 'http') &&
      uri.host.isNotEmpty &&
      uri.userInfo.isEmpty;

  Future<void> _openLink(BuildContext context, String? href) async {
    final uri = href == null ? null : Uri.tryParse(href);
    if (uri == null || !_isWebUri(uri)) return;
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (opened || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)!.openLinkFailed)),
    );
  }
}

class _MessageMarkdownBody extends MarkdownBody {
  const _MessageMarkdownBody({
    required super.data,
    required super.styleSheet,
    required super.builders,
    super.selectable,
    super.fitContent,
    super.softLineBreak,
    super.contextMenuBuilder,
    super.extensionSet,
    super.checkboxBuilder,
    super.imageBuilder,
    super.onTapLink,
    required this.animateNewBlocks,
  });

  final bool animateNewBlocks;

  @override
  Widget build(BuildContext context, List<Widget>? children) =>
      _MessageBlocks(text: data, blocks: children!, animate: animateNewBlocks);
}

class _MessageBlocks extends StatefulWidget {
  const _MessageBlocks({
    required this.text,
    required this.blocks,
    required this.animate,
  });

  final String text;
  final List<Widget> blocks;
  final bool animate;

  @override
  State<_MessageBlocks> createState() => _MessageBlocksState();
}

class _MessageBlocksState extends State<_MessageBlocks> {
  final _animatedBlocks = <int>{};

  @override
  void didUpdateWidget(_MessageBlocks oldWidget) {
    super.didUpdateWidget(oldWidget);
    final blockCount = widget.blocks.length;
    _animatedBlocks.removeWhere((index) => index >= blockCount);
    if (!widget.animate ||
        widget.text == oldWidget.text ||
        !widget.text.startsWith(oldWidget.text)) {
      return;
    }
    for (var index = oldWidget.blocks.length; index < blockCount; index++) {
      // 插件把段间距作为独立的 SizedBox 返回，不为它创建动效。
      if (widget.blocks[index] is! SizedBox) _animatedBlocks.add(index);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, block) in widget.blocks.indexed)
        if (_animatedBlocks.contains(index))
          TweenAnimationBuilder<double>(
            duration: widget.animate ? QingluanMotion.standard : Duration.zero,
            curve: QingluanMotion.easing,
            tween: Tween(begin: 0, end: 1),
            child: block,
            builder: (context, progress, child) {
              final remaining = widget.animate ? 1 - progress : 0.0;
              return Transform.translate(
                offset: Offset(0, -4 * remaining),
                child: Opacity(opacity: 1 - 0.35 * remaining, child: child),
              );
            },
          )
        else
          block,
    ],
  );
}

TextStyle _codeStyle(TextStyle? body) => (body ?? const TextStyle()).copyWith(
  fontFamily: QingluanFonts.mono,
  fontFamilyFallback: QingluanFonts.monoFallback,
);

class _CodeBlockBuilder extends MarkdownElementBuilder {
  _CodeBlockBuilder(this.onOpenHtml);

  final ValueChanged<String>? onOpenHtml;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final code = element.textContent;
    final child = element.children?.firstOrNull;
    final syntax = child is md.Element ? child.attributes['class'] : null;
    final language = syntax != null && syntax.startsWith('language-')
        ? syntax.substring(9)
        : null;
    return MessageCodeBlock(
      code: code,
      language: language,
      onOpenHtml: onOpenHtml,
    );
  }
}
