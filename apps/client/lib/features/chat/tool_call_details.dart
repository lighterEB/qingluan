import 'dart:convert';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'chat_models.dart';
import 'tool_text_section.dart';
import 'timeline_fold.dart';

typedef ToolCallPreview = ({
  IconData icon,
  String summary,
  String? label,
  String? primary,
  String? note,
  bool shell,
});

ToolCallPreview toolCallPreview(ToolCallItem call, AppLocalizations l10n) {
  final input = call.input;
  String? value(String key) {
    final raw = input[key];
    return raw is String && raw.isNotEmpty ? raw : null;
  }

  final path = value('path');
  final pattern = value('pattern');
  final command = value('command');
  final shell = call.name == 'bash' || call.name == 'powershell';
  final search = call.name == 'grep' || call.name == 'find';
  final file = const {'read', 'write', 'edit'}.contains(call.name);
  final listing = call.name == 'ls';
  final primary = shell
      ? command
      : search
      ? pattern
      : file || listing
      ? path
      : null;
  final label = shell
      ? l10n.toolCommandLabel
      : search
      ? l10n.toolSearchPattern
      : file
      ? l10n.toolFilePath
      : listing
      ? l10n.toolSearchPath
      : null;
  final offset = input['offset'];
  final limit = input['limit'];
  final edits = input['edits'];
  final note = [
    if (search && path != null) '${l10n.toolSearchPath}: $path',
    if (search && value('glob') != null) 'glob: ${value('glob')}',
    if (call.name == 'read' && offset is int) l10n.toolReadOffset(offset),
    if (call.name == 'read' && limit is int) l10n.toolReadLimit(limit),
    if (call.name == 'edit' && edits is List)
      l10n.toolEditRequests(edits.length),
  ].join(' · ');
  final icon = switch (call.name) {
    'bash' || 'powershell' => LucideIcons.terminal,
    'read' => LucideIcons.fileText,
    'edit' || 'write' => LucideIcons.filePen,
    'grep' || 'find' => LucideIcons.search,
    'ls' => LucideIcons.folder,
    _ => LucideIcons.wrench,
  };
  return (
    icon: icon,
    summary: [?primary, if (note.isNotEmpty) note].join(' · '),
    label: label,
    primary: primary,
    note: note.isEmpty ? null : note,
    shell: shell,
  );
}

class ToolCallDetails extends StatefulWidget {
  const ToolCallDetails({super.key, required this.call, required this.preview});

  final ToolCallItem call;
  final ToolCallPreview preview;

  @override
  State<ToolCallDetails> createState() => _ToolCallDetailsState();
}

class _ToolCallDetailsState extends State<ToolCallDetails> {
  bool _showParams = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final call = widget.call;
    final preview = widget.preview;
    final structured = preview.primary != null;
    final output = call.output;
    final outputColor = call.status == 'failed' && !preview.shell
        ? Theme.of(context).colorScheme.error
        : surfaces.ink;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (structured)
          ToolTextSection(
            key: const ValueKey('tool_primary'),
            label: preview.label!,
            text: preview.primary!,
            copyTooltip: preview.shell ? l10n.approvalCopyCommand : l10n.copy,
          ),
        if (preview.note != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: SelectableText(
              preview.note!,
              style: TextStyle(fontSize: 12, color: surfaces.inkSecondary),
            ),
          ),
        if (structured)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  foregroundColor: surfaces.inkSecondary,
                ),
                onPressed: () => toggleTimelineFold(
                  context,
                  () => setState(() => _showParams = !_showParams),
                ),
                icon: Icon(
                  _showParams
                      ? LucideIcons.chevronDown
                      : LucideIcons.chevronRight,
                  size: 13,
                ),
                label: Text(
                  _showParams
                      ? l10n.approvalHideFullParams
                      : l10n.approvalShowFullParams,
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
            ),
          ),
        if (!structured || _showParams) ...[
          if (structured) const SizedBox(height: 4),
          ToolTextSection(
            key: const ValueKey('tool_parameters'),
            label: l10n.toolInputLabel,
            text: const JsonEncoder.withIndent('  ').convert(call.input),
            copyTooltip: l10n.approvalCopyParams,
            language: 'json',
          ),
        ],
        if (output != null && output.isNotEmpty) ...[
          const SizedBox(height: 6),
          ToolTextSection(
            key: const ValueKey('tool_output'),
            label: l10n.toolOutputLabel,
            text: output,
            copyTooltip: l10n.toolCopyOutput,
            ansi: preview.shell,
            textColor: outputColor,
          ),
        ],
        if (call.truncated)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              l10n.toolOutputTruncated,
              style: TextStyle(fontSize: 11.5, color: surfaces.inkMuted),
            ),
          ),
      ],
    );
  }
}
