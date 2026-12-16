import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/assistant_avatar.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'assistant_editor_dialog.dart';
import 'assistant_models.dart';
import 'assistants_provider.dart';

/// 助手管理面板：卡片网格展示、新建、编辑、复制与删除。
class AssistantsPane extends ConsumerWidget {
  const AssistantsPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final state = ref.watch(assistantsProvider);
    final sessions = ref.watch(sessionsProvider).sessions;

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.settingsAssistants,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => _openEditor(context, ref, null),
                    icon: const Icon(LucideIcons.plus, size: 16),
                    label: Text(l10n.assistantNew),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (state.loading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state.assistants.isEmpty)
                Text(
                  l10n.assistantEmpty,
                  style: TextStyle(color: surfaces.inkMuted),
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 780
                        ? 3
                        : constraints.maxWidth >= 480
                        ? 2
                        : 1;
                    const spacing = 12.0;
                    final width =
                        (constraints.maxWidth - spacing * (cols - 1)) / cols;
                    return Wrap(
                      spacing: spacing,
                      runSpacing: spacing,
                      children: [
                        for (final assistant in state.assistants)
                          SizedBox(
                            width: width,
                            child: _AssistantCard(
                              assistant: assistant,
                              onEdit: () =>
                                  _openEditor(context, ref, assistant),
                              onDuplicate: () => ref
                                  .read(assistantsProvider.notifier)
                                  .duplicate(assistant.id),
                              onDelete:
                                  assistant.isBuiltin ||
                                      sessions.any(
                                        (session) =>
                                            session.assistantId ==
                                                assistant.id &&
                                            session.status.isBusy,
                                      )
                                  ? null
                                  : () =>
                                        _confirmDelete(context, ref, assistant),
                            ),
                          ),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    AssistantItem assistant,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => QingluanAlertDialog(
        title: Text(l10n.assistantDeleteTitle),
        content: Text(l10n.assistantDeleteDesc),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(assistantsProvider.notifier).delete(assistant.id);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Future<void> _openEditor(
    BuildContext context,
    WidgetRef ref,
    AssistantItem? assistant,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AssistantEditorDialog(assistant: assistant),
    );
  }
}

class _AssistantCard extends StatelessWidget {
  const _AssistantCard({
    required this.assistant,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final AssistantItem assistant;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final modelLabel = assistant.modelId == null
        ? l10n.assistantFollowAppDefault
        : '${assistant.modelProvider ?? ''} / ${assistant.modelId}';
    final skillLabel = assistant.skillIds == null
        ? l10n.assistantAllSkills
        : '${assistant.skillIds!.length} ${l10n.assistantSkills}';

    return Material(
      color: surfaces.sheet,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        side: BorderSide(color: surfaces.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AssistantAvatarBanner(
            iconKey: assistant.icon,
            height: 70,
            badge: assistant.isBuiltin
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: surfaces.sheet.withAlpha(220),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      l10n.assistantBuiltinBadge,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: surfaces.inkSecondary,
                      ),
                    ),
                  )
                : null,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  assistant.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 34,
                  child: Text(
                    assistant.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: surfaces.inkSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$modelLabel · $skillLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: surfaces.inkMuted),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    IconButton(
                      tooltip: l10n.assistantEdit,
                      onPressed: onEdit,
                      icon: const Icon(LucideIcons.pencil, size: 15),
                    ),
                    IconButton(
                      tooltip: l10n.assistantDuplicate,
                      onPressed: onDuplicate,
                      icon: const Icon(LucideIcons.copy, size: 15),
                    ),
                    IconButton(
                      tooltip: l10n.delete,
                      onPressed: onDelete,
                      icon: const Icon(LucideIcons.trash2, size: 15),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
