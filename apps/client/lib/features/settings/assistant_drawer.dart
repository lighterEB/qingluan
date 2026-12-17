import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/assistant_avatar.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../app/v4_surface.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import 'assistant_models.dart';
import 'assistants_provider.dart';

/// 助手页右侧常驻详情抽屉：实时调整主/子角色开关、查看工具权限与系统指令。
class AssistantDetailDrawer extends ConsumerStatefulWidget {
  const AssistantDetailDrawer({
    super.key,
    required this.assistant,
    required this.canDelete,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final AssistantItem assistant;
  final bool canDelete;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback? onDelete;

  @override
  ConsumerState<AssistantDetailDrawer> createState() =>
      _AssistantDetailDrawerState();
}

class _AssistantDetailDrawerState extends ConsumerState<AssistantDetailDrawer> {
  bool _updating = false;

  Future<void> _toggleFlags({bool? canBePrimary, bool? canBeDelegated}) async {
    if (_updating) return;
    setState(() => _updating = true);
    try {
      await ref
          .read(assistantsProvider.notifier)
          .update(
            widget.assistant.id,
            canBePrimary: canBePrimary,
            canBeDelegated: canBeDelegated,
          );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  Widget _buildHeader(
    AppLocalizations l10n,
    QingluanSurfaceColors surfaces,
    AssistantItem a,
  ) {
    return Row(
      children: [
        AssistantAvatarCircle(iconKey: a.icon, size: 42),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      a.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: surfaces.ink,
                      ),
                    ),
                  ),
                  if (a.isBuiltin) ...[
                    const SizedBox(width: 6),
                    V4Pill(text: l10n.assistantBuiltinBadge),
                  ],
                ],
              ),
              if (a.description.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  a.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final connected = ref.watch(runtimeApiProvider) != null;
    final a = widget.assistant;
    final modelText = a.modelProvider != null && a.modelId != null
        ? '${a.modelProvider} / ${a.modelId}'
        : l10n.assistantFollowAppDefault;
    final toolText = a.allowedTools == null || a.allowedTools!.isEmpty
        ? l10n.assistantDefaultToolsAll
        : a.allowedTools!.join(' / ');
    final skillText = a.skillIds == null
        ? l10n.assistantAllSkills
        : l10n.assistantSelectedSkillsCount(a.skillIds!.length);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(l10n, surfaces, a),
        const SizedBox(height: 14),
        V4FlatList(
          children: [
            V4FlatRow(
              title: Text(l10n.assistantCanBePrimary),
              subtitle: Text(l10n.assistantCanBePrimaryDesc),
              trailing: Switch(
                value: a.canBePrimary,
                onChanged: _updating || !connected
                    ? null
                    : (v) => _toggleFlags(canBePrimary: v),
              ),
            ),
            V4FlatRow(
              title: Text(l10n.assistantCanBeDelegated),
              subtitle: Text(l10n.assistantCanBeDelegatedDesc),
              trailing: Switch(
                value: a.canBeDelegated,
                onChanged: _updating || !connected
                    ? null
                    : (v) => _toggleFlags(canBeDelegated: v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        V4FlatList(
          children: [
            V4FlatRow(
              title: Text(l10n.assistantDefaultModel),
              subtitle: Text(modelText),
            ),
            V4FlatRow(
              title: Text(l10n.assistantToolBoundaryLabel),
              subtitle: Text(toolText),
            ),
            V4FlatRow(
              title: Text(l10n.assistantSkillsAndConcurrencyLabel),
              subtitle: Text(
                '$skillText · ${l10n.assistantMaxConcurrencyLabel(a.maxConcurrency)}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        V4FieldGroup(
          label: l10n.assistantRolePromptLabel,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: surfaces.subtle,
              borderRadius: BorderRadius.circular(QingluanRadius.sm),
              border: Border.all(color: surfaces.border),
            ),
            child: Text(
              a.systemPrompt.trim().isEmpty
                  ? l10n.assistantRolePromptEmpty
                  : a.systemPrompt.trim(),
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                color: a.systemPrompt.trim().isEmpty
                    ? surfaces.inkMuted
                    : surfaces.inkSecondary,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: connected ? widget.onEdit : null,
              icon: const Icon(LucideIcons.pencil, size: 14),
              label: Text(l10n.assistantEditConfig),
            ),
            OutlinedButton.icon(
              onPressed: connected ? widget.onDuplicate : null,
              icon: const Icon(LucideIcons.copy, size: 14),
              label: Text(l10n.assistantDuplicate),
            ),
            if (widget.canDelete)
              OutlinedButton.icon(
                onPressed: connected ? widget.onDelete : null,
                icon: Icon(
                  LucideIcons.trash2,
                  size: 14,
                  color: Theme.of(context).colorScheme.error,
                ),
                label: Text(
                  l10n.delete,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
