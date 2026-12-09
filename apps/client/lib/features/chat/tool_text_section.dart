import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import 'message_code_block.dart';
import 'terminal_output.dart';
import 'timeline_fold.dart';

const _previewLines = 12;
const _previewCharacters = 2000;

int toolTextPreviewEnd(String text) {
  var end = math.min(text.length, _previewCharacters);
  var start = 0;
  for (var line = 0; line < _previewLines; line++) {
    final next = text.indexOf('\n', start);
    if (next == -1 || next >= end) break;
    if (line == _previewLines - 1) end = next;
    start = next + 1;
  }
  // Do not cut a UTF-16 surrogate pair in the preview.
  if (end > 0 &&
      end < text.length &&
      text.codeUnitAt(end - 1) >= 0xd800 &&
      text.codeUnitAt(end - 1) <= 0xdbff) {
    end--;
  }
  return end;
}

class ToolTextSection extends StatefulWidget {
  const ToolTextSection({
    super.key,
    required this.label,
    required this.text,
    required this.copyTooltip,
    this.language,
    this.ansi = false,
    this.textColor,
  });

  final String label;
  final String text;
  final String copyTooltip;
  final String? language;
  final bool ansi;
  final Color? textColor;

  @override
  State<ToolTextSection> createState() => _ToolTextSectionState();
}

class _ToolTextSectionState extends State<ToolTextSection> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final theme = Theme.of(context);
    final end = toolTextPreviewEnd(widget.text);
    final foldable = end < widget.text.length;
    final visible = _expanded ? widget.text : widget.text.substring(0, end);
    final style = TextStyle(
      color: widget.textColor ?? surfaces.ink,
      fontSize: 12,
      height: 1.45,
      fontFamily: QingluanFonts.mono,
      fontFamilyFallback: QingluanFonts.monoFallback,
    );
    final dark = theme.brightness == Brightness.dark;
    final span = widget.ansi
        ? terminalOutputSpan(visible, style, dark)
        : highlightCode(visible, widget.language, style, dark);
    return Container(
      decoration: BoxDecoration(
        color: surfaces.codeBg,
        borderRadius: BorderRadius.circular(QingluanRadius.sm),
        border: Border.all(color: surfaces.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 10, right: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.label,
                    style: TextStyle(
                      fontSize: 11,
                      color: surfaces.inkSecondary,
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: widget.copyTooltip,
                  iconSize: 14,
                  icon: const Icon(LucideIcons.copy),
                  onPressed: () async {
                    final text = widget.ansi
                        ? plainTerminalOutput(widget.text)
                        : widget.text;
                    await Clipboard.setData(ClipboardData(text: text));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(l10n.copied)));
                  },
                ),
              ],
            ),
          ),
          Divider(height: 1, color: surfaces.border),
          Padding(
            padding: const EdgeInsets.all(10),
            child: SelectableText.rich(span, style: style),
          ),
          if (foldable) ...[
            Divider(height: 1, color: surfaces.border),
            TimelineFoldButton(
              expanded: _expanded,
              label: _expanded ? l10n.toolCollapseText : l10n.toolExpandText,
              onToggle: () => setState(() => _expanded = !_expanded),
            ),
          ],
        ],
      ),
    );
  }
}
