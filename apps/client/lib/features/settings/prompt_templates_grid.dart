import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../app/v4_surface.dart';
import '../../l10n/generated/app_localizations.dart';
import 'prompt_template_dialog.dart';
import 'prompts_provider.dart';

/// 提示词模板 2 列卡片网格。
class PromptTemplatesGrid extends ConsumerWidget {
  const PromptTemplatesGrid({super.key, required this.templates});

  final List<PromptTemplateItem> templates;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    if (templates.isEmpty) {
      return V4SurfaceCard(
        child: Text(
          l10n.promptsTemplateEmpty,
          style: TextStyle(color: surfaces.inkMuted),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 520 ? 2 : 1;
        const gap = 12.0;
        final width = (constraints.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final item in templates)
              SizedBox(
                width: width,
                child: V4SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                V4Pill(
                                  text: item.argumentHint != null
                                      ? '${item.command} ${item.argumentHint}'
                                      : item.command,
                                  tone: V4PillTone.accent,
                                  mono: true,
                                ),
                                V4Pill(
                                  text: item.scope == 'workspace'
                                      ? l10n.promptsScopeWorkspace
                                      : l10n.promptsScopeUser,
                                ),
                              ],
                            ),
                          ),
                          if (item.editable) ...[
                            IconButton(
                              tooltip: l10n.promptsTemplateEdit,
                              icon: const Icon(LucideIcons.pencil, size: 14),
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                minWidth: 26,
                                minHeight: 26,
                              ),
                              padding: EdgeInsets.zero,
                              onPressed: () => showDialog<void>(
                                context: context,
                                builder: (_) =>
                                    PromptTemplateDialog(template: item),
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.delete,
                              icon: const Icon(LucideIcons.trash2, size: 14),
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                minWidth: 26,
                                minHeight: 26,
                              ),
                              padding: EdgeInsets.zero,
                              onPressed: () => ref
                                  .read(promptsProvider.notifier)
                                  .deleteTemplate(item.name),
                            ),
                          ],
                        ],
                      ),
                      if (item.description.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          item.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: surfaces.ink,
                          ),
                        ),
                      ],
                      if (item.content.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: surfaces.codeBg,
                            borderRadius: BorderRadius.circular(
                              QingluanRadius.sm,
                            ),
                            border: Border.all(color: surfaces.borderSubtle),
                          ),
                          child: Text(
                            item.content.trim(),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.2,
                              fontFamily: QingluanFonts.mono,
                              fontFamilyFallback: QingluanFonts.monoFallback,
                              color: surfaces.inkSecondary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
