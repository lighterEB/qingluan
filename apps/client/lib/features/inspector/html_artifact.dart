import 'dart:convert';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

const maxHtmlPreviewBytes = 256 * 1024;

bool isHtmlLanguage(String? language) =>
    const {'html', 'htm'}.contains(language?.trim().toLowerCase());

bool isHtmlPath(String path) {
  final lower = path.toLowerCase();
  return lower.endsWith('.html') || lower.endsWith('.htm');
}

class HtmlArtifact {
  const HtmlArtifact({
    required this.title,
    required this.source,
    this.workspaceId,
    this.path,
    this.truncated = false,
  });

  final String title;
  final String source;
  final String? workspaceId;
  final String? path;
  final bool truncated;

  bool get canPreview =>
      !truncated &&
      source.length <= maxHtmlPreviewBytes &&
      utf8.encode(source).length <= maxHtmlPreviewBytes;
}

/// A deliberately static, offline document. The native preview receives only
/// supported display elements and inline styles; the browser also receives
/// the document's inline stylesheet under a restrictive response CSP.
class StaticHtmlDocument {
  const StaticHtmlDocument._(this.body, this.stylesheets);

  final String body;
  final List<String> stylesheets;

  factory StaticHtmlDocument.parse(String source) {
    if (source.length > maxHtmlPreviewBytes ||
        utf8.encode(source).length > maxHtmlPreviewBytes) {
      throw const FormatException('HTML exceeds preview size');
    }
    final document = html.parse(source);
    final output = dom.Element.tag('div');
    var nodes = 0;
    void append(dom.Node node, dom.Node parent, int depth) {
      if (++nodes > 5000 || depth > 48) {
        throw const FormatException('HTML exceeds preview complexity');
      }
      if (node is dom.Text) {
        parent.append(dom.Text(node.data));
        return;
      }
      if (node is! dom.Element ||
          node.namespaceUri != 'http://www.w3.org/1999/xhtml') {
        return;
      }
      final tag = node.localName;
      if (_blockedTags.contains(tag)) return;
      if (tag == 'img') {
        final alt = node.attributes['alt'];
        if (alt != null && alt.isNotEmpty) parent.append(dom.Text(alt));
        return;
      }
      final safeTag = tag == 'a' ? 'span' : tag;
      dom.Node target = parent;
      if (_displayTags.contains(safeTag)) {
        final element = dom.Element.tag(safeTag);
        for (final attr in const ['class', 'id', 'title']) {
          final value = node.attributes[attr];
          if (value != null) element.attributes[attr] = value;
        }
        for (final attr in const ['colspan', 'rowspan', 'start']) {
          final value = int.tryParse(node.attributes[attr] ?? '');
          if (value != null && value >= 1 && value <= 100) {
            element.attributes[attr] = value.toString();
          }
        }
        final style = _safeInlineStyle(node.attributes['style'] ?? '');
        if (style.isNotEmpty) element.attributes['style'] = style;
        parent.append(element);
        target = element;
      }
      for (final child in node.nodes) {
        append(child, target, depth + 1);
      }
    }

    for (final child in document.body?.nodes ?? const <dom.Node>[]) {
      append(child, output, 0);
    }
    final stylesheets = [
      for (final element in document.querySelectorAll('style'))
        if (element.namespaceUri == 'http://www.w3.org/1999/xhtml' &&
            !element.text.toLowerCase().contains('</style'))
          element.text,
    ];
    return StaticHtmlDocument._(output.innerHtml, stylesheets);
  }

  String get browserHtml =>
      '<!doctype html><html><head>'
      '<meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">'
      '<title>HTML preview</title>'
      '<style>body { margin: 16px; font-family: system-ui, sans-serif; } '
      'pre { overflow: auto; } table { border-collapse: collapse; }</style>'
      '${stylesheets.map((css) => '<style>$css</style>').join()}'
      '</head><body>$body</body></html>';
}

const _blockedTags = {
  'script',
  'style',
  'head',
  'meta',
  'link',
  'base',
  'iframe',
  'frame',
  'frameset',
  'object',
  'embed',
  'applet',
  'template',
  'noscript',
  'form',
  'input',
  'button',
  'select',
  'textarea',
  'audio',
  'video',
  'source',
  'track',
  'canvas',
};

const _displayTags = {
  'article',
  'aside',
  'section',
  'header',
  'footer',
  'main',
  'nav',
  'div',
  'span',
  'p',
  'br',
  'hr',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'strong',
  'b',
  'em',
  'i',
  'u',
  's',
  'del',
  'small',
  'sub',
  'sup',
  'mark',
  'blockquote',
  'pre',
  'code',
  'kbd',
  'samp',
  'var',
  'ul',
  'ol',
  'li',
  'dl',
  'dt',
  'dd',
  'table',
  'caption',
  'thead',
  'tbody',
  'tfoot',
  'tr',
  'th',
  'td',
  'figure',
  'figcaption',
};

const _styleProperties = {
  'color',
  'background-color',
  'font-family',
  'font-size',
  'font-weight',
  'font-style',
  'text-align',
  'text-decoration',
  'line-height',
  'white-space',
  'vertical-align',
  'border',
  'border-color',
  'border-style',
  'border-width',
  'border-radius',
  'padding',
  'padding-top',
  'padding-right',
  'padding-bottom',
  'padding-left',
  'margin',
  'margin-top',
  'margin-right',
  'margin-bottom',
  'margin-left',
  'display',
  'width',
  'height',
  'max-width',
  'min-width',
  'max-height',
};

String _safeInlineStyle(String input) {
  final safe = <String>[];
  for (final declaration in input.split(';')) {
    final colon = declaration.indexOf(':');
    if (colon < 1) continue;
    final name = declaration.substring(0, colon).trim().toLowerCase();
    final value = declaration.substring(colon + 1).trim();
    // Only simple declarations; no URL, escapes, CSS functions other than
    // literal RGB/HSL colors, or remote font/resource resolution.
    if (!_styleProperties.contains(name) || value.length > 100) continue;
    if (!RegExp(r'^[a-zA-Z0-9#.,%() +\-]+$').hasMatch(value)) continue;
    if (value.contains('(') &&
        !RegExp(
          r'^(rgb|rgba|hsl|hsla)\([0-9.,% +\-]+\)$',
          caseSensitive: false,
        ).hasMatch(value)) {
      continue;
    }
    if (RegExp(r'\d+(?:\.\d+)?')
            .allMatches(value)
            .any((match) => (double.tryParse(match.group(0)!) ?? 0) > 4096) &&
        !RegExp(r'^#[0-9a-fA-F]{3,8}$').hasMatch(value)) {
      continue;
    }
    safe.add('$name: $value');
  }
  return safe.join('; ');
}
