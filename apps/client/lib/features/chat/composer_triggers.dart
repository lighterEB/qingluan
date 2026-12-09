import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import '../session/session_provider.dart';
import '../settings/assistants_provider.dart';
import '../settings/settings_models.dart';
import '../workspace/add_workspace_dialog.dart';
import '../workspace/workspace_models.dart';

String effectiveComposerThinkingLevel(ModelItem model, String requested) {
  return model.thinkingLevels.contains(requested) ? requested : 'off';
}

class ComposerWorkspaceTrigger extends ConsumerWidget {
  const ComposerWorkspaceTrigger({
    super.key,
    required this.session,
    required this.enabled,
    required this.draft,
    required this.workspaces,
    this.compact = false,
  });

  final SessionSummary? session;
  final bool enabled;
  final DraftState draft;
  final List<WorkspaceItem> workspaces;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final targetWsId = session != null
        ? session!.workspaceId
        : draft.workspaceId;
    final wsName = workspaces
        .where((w) => w.id == targetWsId)
        .map((w) => w.name)
        .firstOrNull;
    final label = wsName ?? l10n.freeChat;

    final icon = targetWsId == null
        ? LucideIcons.messageSquare
        : LucideIcons.folder;

    if (session != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: context.surfaces.inkMuted),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: context.surfaces.inkMuted,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return MenuAnchor(
      builder: (context, controller, child) {
        void toggle() =>
            controller.isOpen ? controller.close() : controller.open();
        if (compact) {
          return TextButton(
            onPressed: enabled ? toggle : null,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          );
        }
        return TextButton.icon(
          onPressed: enabled ? toggle : null,
          icon: Icon(icon, size: 14),
          label: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12),
          ),
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          ),
        );
      },
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icon(LucideIcons.messageSquare, size: 16),
          trailingIcon: targetWsId == null
              ? const Icon(LucideIcons.check, size: 16)
              : null,
          onPressed: () =>
              ref.read(sessionsProvider.notifier).updateDraftWorkspace(null),
          child: Text(l10n.freeChat),
        ),
        for (final ws in workspaces.where((w) => w.exists))
          MenuItemButton(
            leadingIcon: const Icon(LucideIcons.folder, size: 16),
            trailingIcon: targetWsId == ws.id
                ? const Icon(LucideIcons.check, size: 16)
                : null,
            onPressed: () =>
                ref.read(sessionsProvider.notifier).updateDraftWorkspace(ws.id),
            child: Text(ws.name),
          ),
        MenuItemButton(
          leadingIcon: const Icon(LucideIcons.plus, size: 16),
          onPressed: () async {
            final workspace = await showAddWorkspaceDialog(context, ref);
            if (context.mounted && workspace != null) {
              ref
                  .read(sessionsProvider.notifier)
                  .updateDraftWorkspace(workspace.id);
            }
          },
          child: Text(l10n.addWorkspace),
        ),
      ],
    );
  }
}

class ComposerAssistantTrigger extends ConsumerWidget {
  const ComposerAssistantTrigger({
    super.key,
    required this.assistantId,
    required this.enabled,
    required this.onSelected,
    this.compact = false,
  });

  final String? assistantId;
  final bool enabled;
  final ValueChanged<String?> onSelected;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final assistants = ref.watch(assistantsProvider).assistants;
    final current = ref.watch(assistantsProvider).assistantFor(assistantId);
    final label = current?.name ?? l10n.assistantDefaultLabel;
    return MenuAnchor(
      builder: (context, controller, child) {
        void toggle() =>
            controller.isOpen ? controller.close() : controller.open();
        if (compact) {
          return _ComposerCompactIconButton(
            tooltip: label,
            icon: LucideIcons.bot,
            onPressed: enabled ? toggle : null,
          );
        }
        return TextButton.icon(
          onPressed: enabled ? toggle : null,
          icon: const Icon(LucideIcons.bot, size: 14),
          label: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 100),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          ),
        );
      },
      menuChildren: [
        for (final assistant in assistants)
          MenuItemButton(
            onPressed: () => onSelected(assistant.id),
            child: Text(assistant.name),
          ),
      ],
    );
  }
}

class ComposerModelTrigger extends StatelessWidget {
  const ComposerModelTrigger({
    super.key,
    required this.available,
    required this.active,
    required this.unavailableLabel,
    required this.onSelected,
  });

  final List<ModelItem> available;
  final ModelItem? active;
  final String? unavailableLabel;
  final ValueChanged<ModelItem?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final label =
        active?.name ??
        (unavailableLabel == null
            ? l10n.selectModel
            : '$unavailableLabel · ${l10n.unavailableModelSuffix}');
    return MenuAnchor(
      builder: (context, controller, child) => TextButton.icon(
        onPressed: available.isEmpty
            ? null
            : () => controller.isOpen ? controller.close() : controller.open(),
        icon: const Icon(LucideIcons.cpu, size: 14),
        label: Tooltip(
          message: label,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12),
          ),
        ),
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        ),
      ),
      menuChildren: [
        MenuItemButton(
          onPressed: () => onSelected(null),
          child: Text(l10n.followAssistantDefault),
        ),
        if (unavailableLabel != null)
          MenuItemButton(
            onPressed: null,
            child: Text('$unavailableLabel · ${l10n.unavailableModelSuffix}'),
          ),
        for (final m in available)
          MenuItemButton(
            onPressed: () => onSelected(m),
            child: Text('${m.name} (${m.providerId})'),
          ),
      ],
    );
  }
}

class ComposerThinkingTrigger extends StatelessWidget {
  const ComposerThinkingTrigger({
    super.key,
    required this.activeModel,
    required this.enabled,
    required this.currentLevel,
    required this.onSelected,
    this.compact = false,
  });

  final ModelItem activeModel;
  final bool enabled;
  final String currentLevel;
  final ValueChanged<String?> onSelected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final effective = effectiveComposerThinkingLevel(activeModel, currentLevel);

    final label = thinkingLevelLabel(l10n, effective);
    return MenuAnchor(
      builder: (context, controller, child) {
        void toggle() =>
            controller.isOpen ? controller.close() : controller.open();
        if (compact) {
          return _ComposerCompactIconButton(
            tooltip: label,
            icon: LucideIcons.brain,
            onPressed: enabled ? toggle : null,
          );
        }
        return TextButton.icon(
          onPressed: enabled ? toggle : null,
          icon: const Icon(LucideIcons.brain, size: 14),
          label: Text(label, style: const TextStyle(fontSize: 12)),
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          ),
        );
      },
      menuChildren: [
        MenuItemButton(
          onPressed: () => onSelected(null),
          child: Text(l10n.followAssistantDefault),
        ),
        for (final level in activeModel.thinkingLevels)
          MenuItemButton(
            onPressed: () => onSelected(level),
            child: Text(thinkingLevelLabel(l10n, level)),
          ),
      ],
    );
  }
}

class ComposerNoModelNotice extends StatelessWidget {
  const ComposerNoModelNotice({super.key, this.unavailableSelection = false});

  final bool unavailableSelection;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: surfaces.subtle,
        borderRadius: BorderRadius.circular(QingluanRadius.md),
        border: Border.all(color: surfaces.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              unavailableSelection
                  ? l10n.modelUnavailableNotice
                  : l10n.noModelNotice,
              style: TextStyle(fontSize: 12, color: surfaces.inkSecondary),
            ),
          ),
          TextButton(
            onPressed: () => context.go(
              unavailableSelection
                  ? '/settings?section=models'
                  : '/settings?section=providers',
            ),
            child: Text(
              unavailableSelection
                  ? l10n.settingsModels
                  : l10n.configureProviders,
            ),
          ),
        ],
      ),
    );
  }
}

class ComposerArchivedReadOnlyBar extends StatelessWidget {
  const ComposerArchivedReadOnlyBar({super.key, required this.onRestore});

  final VoidCallback? onRestore;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: surfaces.sheet,
          borderRadius: BorderRadius.circular(QingluanRadius.xl),
          border: Border.all(color: surfaces.borderStrong),
        ),
        child: Row(
          children: [
            Text(
              l10n.archivedReadOnlyNotice,
              style: TextStyle(color: surfaces.inkSecondary),
            ),
            const Spacer(),
            OutlinedButton(onPressed: onRestore, child: Text(l10n.restoreChat)),
          ],
        ),
      ),
    );
  }
}

class _ComposerCompactIconButton extends StatelessWidget {
  const _ComposerCompactIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 16),
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
    );
  }
}
