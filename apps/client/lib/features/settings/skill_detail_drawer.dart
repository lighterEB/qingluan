import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../app/v4_surface.dart';
import '../../l10n/generated/app_localizations.dart';
import 'resource_models.dart';

class SkillDetailDrawer extends StatelessWidget {
  const SkillDetailDrawer({
    super.key,
    required this.skill,
    required this.body,
    required this.loading,
    required this.errorMessage,
    required this.editable,
    required this.onRetry,
    required this.onEdit,
    required this.onDelete,
  });

  final ResourceItem skill;
  final String body;
  final bool loading;
  final String? errorMessage;
  final bool editable;
  final VoidCallback onRetry;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    skill.name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: surfaces.ink,
                    ),
                  ),
                  Text(
                    skill.path,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontFamily: QingluanFonts.mono,
                      fontFamilyFallback: QingluanFonts.monoFallback,
                      color: surfaces.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            ActionChip(
              label: Text(
                '/skill:${skill.name}',
                style: TextStyle(
                  fontSize: 11,
                  fontFamily: QingluanFonts.mono,
                  fontFamilyFallback: QingluanFonts.monoFallback,
                ),
              ),
              visualDensity: VisualDensity.compact,
              onPressed: () {
                Clipboard.setData(ClipboardData(text: '/skill:${skill.name}'));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('已复制 /skill:${skill.name}')),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 14),
        V4FieldGroup(
          label: 'SKILL.md 指令内容',
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 160),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: surfaces.codeBg,
              borderRadius: BorderRadius.circular(QingluanRadius.sm),
              border: Border.all(
                color: errorMessage != null ? scheme.error : surfaces.border,
              ),
            ),
            child: _buildBodyContent(surfaces, scheme),
          ),
        ),
        if (editable) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: onEdit,
                icon: const Icon(LucideIcons.pencil, size: 14),
                label: Text(l10n.skillEdit),
              ),
              OutlinedButton.icon(
                onPressed: onDelete,
                icon: Icon(LucideIcons.trash2, size: 14, color: scheme.error),
                label: Text(l10n.delete, style: TextStyle(color: scheme.error)),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildBodyContent(QingluanSurfaceColors surfaces, ColorScheme scheme) {
    if (loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    if (errorMessage != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            errorMessage!,
            style: TextStyle(fontSize: 12, color: scheme.error),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(LucideIcons.refreshCw, size: 14),
            label: const Text('重新加载'),
          ),
        ],
      );
    }
    if (body.trim().isEmpty) {
      return Text(
        '正文为空',
        style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
      );
    }
    return SelectableText(
      body.trim(),
      style: TextStyle(
        fontSize: 11.8,
        height: 1.55,
        fontFamily: QingluanFonts.mono,
        fontFamilyFallback: QingluanFonts.monoFallback,
        color: surfaces.inkSecondary,
      ),
    );
  }
}
