import 'dart:convert';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import 'chat_models.dart';

/// 展示工具审批的真实参数、Shell 命令复制、完整 JSON 切换、工作目录及权限边界说明。
class ApprovalParamView extends StatefulWidget {
  const ApprovalParamView({
    super.key,
    required this.approval,
    required this.workingDir,
    required this.effectivePolicy,
    required this.onCopy,
  });

  final PendingApprovalItem approval;
  final String? workingDir;
  final String effectivePolicy;
  final ValueChanged<String> onCopy;

  @override
  State<ApprovalParamView> createState() => _ApprovalParamViewState();
}

class _ApprovalParamViewState extends State<ApprovalParamView> {
  bool _showFullParams = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final item = widget.approval;
    final shellCommand = _extractShellCommand(item);
    final filePath = _extractFilePath(item);
    final hasStructured = shellCommand != null || filePath != null;
    final formattedJson = const JsonEncoder.withIndent('  ')
        .convert(item.input);
    final policyText = widget.effectivePolicy == 'high_risk'
        ? l10n.approvalPolicyNoteHighRisk
        : l10n.approvalPolicyNoteAlways;
    final noteStyle = TextStyle(
      fontSize: 11.5,
      height: 1.45,
      color: surfaces.inkSecondary,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (shellCommand != null)
          _CodePreviewBox(
            content: shellCommand,
            copyTooltip: l10n.approvalCopyCommand,
            onCopy: () => widget.onCopy(shellCommand),
          )
        else if (filePath != null)
          _FilePreviewBox(
            item: item,
            path: filePath,
            onCopyPath: () => widget.onCopy(filePath),
          )
        else
          _CodePreviewBox(
            content: formattedJson,
            copyTooltip: l10n.approvalCopyParams,
            onCopy: () => widget.onCopy(formattedJson),
            maxHeight: 180,
          ),
        if (hasStructured) ...[
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('approval_toggle_full_params'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                foregroundColor: surfaces.inkSecondary,
              ),
              onPressed: () =>
                  setState(() => _showFullParams = !_showFullParams),
              icon: Icon(
                _showFullParams
                    ? LucideIcons.chevronDown
                    : LucideIcons.chevronRight,
                size: 14,
              ),
              label: Text(
                _showFullParams
                    ? l10n.approvalHideFullParams
                    : l10n.approvalShowFullParams,
                style: const TextStyle(fontSize: 11.5),
              ),
            ),
          ),
          if (_showFullParams) ...[
            const SizedBox(height: 6),
            _CodePreviewBox(
              content: formattedJson,
              copyTooltip: l10n.approvalCopyParams,
              onCopy: () => widget.onCopy(formattedJson),
              maxHeight: 180,
              fontSize: 11.5,
            ),
          ],
        ],
        const SizedBox(height: 8),
        if (!hasStructured && item.summary.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(item.summary, style: noteStyle),
          ),
        if (widget.workingDir != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Tooltip(
              message: widget.workingDir!,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${l10n.approvalWorkingDirectory}：', style: noteStyle),
                  Expanded(
                    child: SelectableText(
                      widget.workingDir!,
                      style: noteStyle.copyWith(
                        fontFamily: QingluanFonts.mono,
                        fontFamilyFallback: QingluanFonts.monoFallback,
                        color: surfaces.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Text(
          '$policyText${l10n.approvalPermissionBoundary}',
          style: noteStyle.copyWith(color: surfaces.inkMuted),
        ),
      ],
    );
  }

  static String? _extractShellCommand(PendingApprovalItem item) {
    if (item.toolName != 'bash' && item.toolName != 'powershell') return null;
    final raw = item.input['command'];
    return raw is String && raw.isNotEmpty ? raw : null;
  }

  static String? _extractFilePath(PendingApprovalItem item) {
    if (item.toolName != 'read' &&
        item.toolName != 'write' &&
        item.toolName != 'edit') {
      return null;
    }
    final raw = item.input['path'];
    return raw is String && raw.isNotEmpty ? raw : null;
  }
}

IconButton _compactCopyButton({
  required String tooltip,
  required Color color,
  required VoidCallback onPressed,
}) => IconButton(
  iconSize: 14,
  tooltip: tooltip,
  style: IconButton.styleFrom(
    minimumSize: const Size.square(26),
    maximumSize: const Size.square(26),
    padding: EdgeInsets.zero,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    visualDensity: VisualDensity.standard,
    foregroundColor: color,
  ),
  icon: const Icon(LucideIcons.copy),
  onPressed: onPressed,
);

class _CodePreviewBox extends StatelessWidget {
  const _CodePreviewBox({
    required this.content,
    required this.copyTooltip,
    required this.onCopy,
    this.maxHeight = 140,
    this.fontSize = 12,
  });

  final String content;
  final String copyTooltip;
  final VoidCallback onCopy;
  final double maxHeight;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Container(
      decoration: BoxDecoration(
        color: surfaces.codeBg,
        borderRadius: BorderRadius.circular(QingluanRadius.sm),
        border: Border.all(color: surfaces.border),
      ),
      padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: SingleChildScrollView(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: SelectableText(
                      content,
                      style: TextStyle(
                        fontSize: fontSize,
                        height: 1.45,
                        fontFamily: QingluanFonts.mono,
                        fontFamilyFallback: QingluanFonts.monoFallback,
                        color: surfaces.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          _compactCopyButton(
            tooltip: copyTooltip,
            color: surfaces.inkMuted,
            onPressed: onCopy,
          ),
        ],
      ),
    );
  }
}

class _FilePreviewBox extends StatelessWidget {
  const _FilePreviewBox({
    required this.item,
    required this.path,
    required this.onCopyPath,
  });

  final PendingApprovalItem item;
  final String path;
  final VoidCallback onCopyPath;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final content = item.input['content'];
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
            padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
            child: Row(
              children: [
                Text(
                  '${l10n.approvalPathLabel}：',
                  style: TextStyle(fontSize: 11.5, color: surfaces.inkMuted),
                ),
                Expanded(
                  child: SelectableText(
                    path,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      fontFamily: QingluanFonts.mono,
                      fontFamilyFallback: QingluanFonts.monoFallback,
                      color: surfaces.ink,
                    ),
                  ),
                ),
                _compactCopyButton(
                  tooltip: l10n.copy,
                  color: surfaces.inkMuted,
                  onPressed: onCopyPath,
                ),
              ],
            ),
          ),
          if (item.toolName == 'write' &&
              content is String &&
              content.isNotEmpty) ...[
            Divider(height: 1, color: surfaces.border),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 110),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(10),
                child: SelectableText(
                  content,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.45,
                    fontFamily: QingluanFonts.mono,
                    fontFamilyFallback: QingluanFonts.monoFallback,
                    color: surfaces.inkSecondary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
