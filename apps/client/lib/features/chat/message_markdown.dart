import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import 'message_image.dart';

class MessageMarkdown extends StatelessWidget {
  const MessageMarkdown({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = context.surfaces;
    final body = theme.textTheme.bodyMedium!.copyWith(color: surfaces.ink);
    final code = _codeStyle(body);
    return MarkdownBody(
      data: text,
      selectable: true,
      fitContent: false,
      softLineBreak: true,
      extensionSet: md.ExtensionSet.gitHubFlavored,
      builders: {'pre': _CodeBlockBuilder()},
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
          color: surfaces.subtle,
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

TextStyle _codeStyle(TextStyle? body) => (body ?? const TextStyle()).copyWith(
  fontFamily: QingluanFonts.mono,
  fontFamilyFallback: QingluanFonts.monoFallback,
);

class _CodeBlockBuilder extends MarkdownElementBuilder {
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
    return _CodeBlock(code: code, language: language);
  }
}

class _CodeBlock extends StatelessWidget {
  const _CodeBlock({required this.code, this.language});

  final String code;
  final String? language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                language ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.labelSmall?.copyWith(color: surfaces.inkMuted),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              iconSize: 15,
              icon: const Icon(LucideIcons.copy),
              tooltip: l10n.copyCode,
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: code));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(l10n.copied)));
              },
            ),
          ],
        ),
        Divider(height: 1, color: surfaces.border),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(12),
          child: SelectableText(
            code,
            style: _codeStyle(theme.bodySmall)
                .copyWith(color: surfaces.ink, height: 1.5),
          ),
        ),
      ],
    );
  }
}
