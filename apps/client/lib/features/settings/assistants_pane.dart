import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'assistant_editor_dialog.dart';
import 'assistant_models.dart';
import 'assistants_provider.dart';

/// 助手管理面板：列表、创建、编辑、复制与删除。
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
          Text(l10n.assistantEmpty, style: TextStyle(color: surfaces.inkMuted))
        else
          for (final assistant in state.assistants)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _AssistantCard(
                assistant: assistant,
                onEdit: () => _openEditor(context, ref, assistant),
                onDuplicate: () => ref
                    .read(assistantsProvider.notifier)
                    .duplicate(assistant.id),
                onDelete:
                    assistant.isBuiltin ||
                        sessions.any(
                          (session) =>
                              session.assistantId == assistant.id &&
                              session.status.isBusy,
                        )
                    ? null
                    : () => _confirmDelete(context, ref, assistant),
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
    final scheme = Theme.of(context).colorScheme;
    final modelLabel = assistant.modelId == null
        ? l10n.assistantFollowAppDefault
        : '${assistant.modelProvider ?? ''} / ${assistant.modelId}';
    return Material(
      color: surfaces.subtle,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        side: BorderSide(color: surfaces.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: scheme.primaryContainer,
              child: Icon(
                LucideIcons.bot,
                size: 18,
                color: scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        assistant.name,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      if (assistant.isBuiltin) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: surfaces.selected,
                            borderRadius: BorderRadius.circular(
                              QingluanRadius.sm,
                            ),
                          ),
                          child: Text(
                            l10n.assistantBuiltinBadge,
                            style: TextStyle(
                              fontSize: 11,
                              color: surfaces.inkSecondary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (assistant.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      assistant.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: surfaces.inkSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    '$modelLabel · ${assistant.skillIds == null ? l10n.assistantAllSkills : '${assistant.skillIds!.length} ${l10n.assistantSkills}'}',
                    style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: l10n.assistantEdit,
              onPressed: onEdit,
              icon: const Icon(LucideIcons.pencil, size: 16),
            ),
            IconButton(
              tooltip: l10n.assistantDuplicate,
              onPressed: onDuplicate,
              icon: const Icon(LucideIcons.copy, size: 16),
            ),
            IconButton(
              tooltip: l10n.delete,
              onPressed: onDelete,
              icon: const Icon(LucideIcons.trash2, size: 16),
            ),
          ],
        ),
      ),
    );
  }
}
