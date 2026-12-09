import 'package:material_ui/material_ui.dart';

// Only render common SGR foreground colors and bold. This is a log viewer,
// not a terminal: other ANSI controls never alter the UI or launch actions.
final _ansi = RegExp(
  r'\x1b\[[0-?]*[ -/]*(?:[@-~]|$)|\x1b\][^\x07\x1b]*(?:\x07|\x1b\\|$)|\x1b(?:[@-_]|$)',
);

String plainTerminalOutput(String text) => text.replaceAll(_ansi, '');

const _light = [
  Color(0xff24292f),
  Color(0xffb42318),
  Color(0xff176b37),
  Color(0xff805500),
  Color(0xff165dba),
  Color(0xff8250df),
  Color(0xff087f8c),
  Color(0xff57606a),
];
const _dark = [
  Color(0xff8b949e),
  Color(0xffff7b72),
  Color(0xff7ee787),
  Color(0xffe3b341),
  Color(0xff79c0ff),
  Color(0xffd2a8ff),
  Color(0xff56d4dd),
  Color(0xffe6edf3),
];

TextSpan terminalOutputSpan(String text, TextStyle base, bool dark) {
  final spans = <TextSpan>[];
  final colors = dark ? _dark : _light;
  var style = base;
  var offset = 0;
  for (final match in _ansi.allMatches(text)) {
    if (match.start > offset) {
      spans.add(
        TextSpan(text: text.substring(offset, match.start), style: style),
      );
    }
    final escape = match.group(0)!;
    if (escape.startsWith('\x1b[') && escape.endsWith('m')) {
      final arguments = escape.substring(2, escape.length - 1);
      final codes = arguments.isEmpty
          ? [0]
          : arguments.split(';').map(int.tryParse).toList();
      for (var i = 0; i < codes.length; i++) {
        final code = codes[i];
        if (code == null) continue;
        if (code == 38 || code == 48) {
          // Skip unsupported indexed/true-color components as a unit.
          final mode = i + 1 < codes.length ? codes[i + 1] : null;
          i += mode == 5
              ? 2
              : mode == 2
              ? 4
              : 1;
        } else if (code == 0) {
          style = base;
        } else if (code == 1 || code == 22) {
          style = style.copyWith(
            fontWeight: code == 1 ? FontWeight.bold : FontWeight.normal,
          );
        } else if (code == 39) {
          style = style.copyWith(color: base.color);
        } else if (code >= 30 && code <= 37) {
          style = style.copyWith(color: colors[code - 30]);
        } else if (code >= 90 && code <= 97) {
          style = style.copyWith(color: colors[code - 90]);
        }
      }
    }
    offset = match.end;
  }
  if (offset < text.length) {
    spans.add(TextSpan(text: text.substring(offset), style: style));
  }
  return TextSpan(style: base, children: spans);
}
