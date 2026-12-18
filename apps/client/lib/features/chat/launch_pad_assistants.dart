import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/assistant_avatar.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../settings/assistant_models.dart';

/// 发射台输入框上方的助手快捷切换胶囊条。
class LaunchPadAssistantStrip extends StatelessWidget {
  const LaunchPadAssistantStrip({
    super.key,
    required this.assistants,
    required this.selectedId,
    required this.onSelect,
  });

  final List<AssistantItem> assistants;
  final String? selectedId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    if (assistants.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final active =
        assistants
            .where((a) => selectedId == null ? a.isBuiltin : a.id == selectedId)
            .firstOrNull ??
        assistants.first;
    final others = assistants.where((a) => a.id != active.id).take(6);

    return Align(
      alignment: Alignment.center,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: surfaces.subtle,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: surfaces.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(4, 3, 10, 3),
                decoration: BoxDecoration(
                  color: surfaces.sheet,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: scheme.primary.withAlpha(80)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AssistantAvatarCircle(iconKey: active.icon, size: 22),
                    const SizedBox(width: 6),
                    Text(
                      active.name,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: surfaces.ink,
                      ),
                    ),
                  ],
                ),
              ),
              for (final item in others) ...[
                const SizedBox(width: 4),
                Tooltip(
                  message: item.name,
                  child: InkWell(
                    onTap: () => onSelect(item.id),
                    borderRadius: BorderRadius.circular(999),
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: AssistantAvatarCircle(
                        iconKey: item.icon,
                        size: 24,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 4),
              IconButton(
                tooltip: l10n.manageAssistants,
                iconSize: 15,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                icon: Icon(LucideIcons.plus, color: surfaces.inkMuted),
                onPressed: () => context.go('/settings?section=assistants'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 发射台下方的助手卡片矩阵（仅展示真实已有助手）。
class LaunchPadAssistantGrid extends StatelessWidget {
  const LaunchPadAssistantGrid({
    super.key,
    required this.assistants,
    required this.selectedId,
    required this.onSelect,
  });

  final List<AssistantItem> assistants;
  final String? selectedId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    if (assistants.length <= 1) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final activeId = assistants
        .where((a) => selectedId == null ? a.isBuiltin : a.id == selectedId)
        .firstOrNull
        ?.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.settingsAssistants,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: surfaces.inkSecondary,
                ),
              ),
            ),
            TextButton(
              onPressed: () => context.go('/settings?section=assistants'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                foregroundColor: surfaces.inkMuted,
              ),
              child: Text(
                l10n.manageAssistants,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 600 ? 4 : 2;
            const spacing = 10.0;
            final cardWidth =
                (constraints.maxWidth - spacing * (cols - 1)) / cols;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final item in assistants.take(8))
                  SizedBox(
                    width: cardWidth,
                    child: _LaunchAssistantCard(
                      assistant: item,
                      selected: item.id == activeId,
                      onTap: () => onSelect(item.id),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _LaunchAssistantCard extends StatelessWidget {
  const _LaunchAssistantCard({
    required this.assistant,
    required this.selected,
    required this.onTap,
  });

  final AssistantItem assistant;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final desc = assistant.description.trim();
    final roleBadge = assistant.isReadOnlyTools
        ? '仅只读工具'
        : assistant.hasRestrictedTools
        ? '限定工具'
        : assistant.canBeDelegated
        ? '可委派协作'
        : (assistant.isBuiltin ? '默认' : '独立执行');
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: scheme.primary.withValues(alpha: 0.14),
                  spreadRadius: 2,
                ),
              ]
            : null,
      ),
      child: Material(
        color: surfaces.sheet,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(QingluanRadius.xl),
          side: BorderSide(
            color: selected ? scheme.primary : surfaces.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: surfaces.hover,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                children: [
                  AssistantAvatarBanner(iconKey: assistant.icon, height: 54),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: surfaces.sheet.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: surfaces.borderSubtle),
                      ),
                      child: Text(
                        roleBadge,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          color: surfaces.inkSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      assistant.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.8,
                        fontWeight: FontWeight.w600,
                        color: surfaces.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    SizedBox(
                      height: 30,
                      child: Text(
                        desc.isEmpty ? '通用对话与任务协作' : desc,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.2,
                          height: 1.32,
                          color: surfaces.inkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
