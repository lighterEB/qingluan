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
  });

  final SessionSummary? session;
  final bool enabled;
  final DraftState draft;
  final List<WorkspaceItem> workspaces;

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

    if (session != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              session!.isFreeChat
                  ? LucideIcons.messageSquare
                  : LucideIcons.folder,
              size: 14,
              color: context.surfaces.inkMuted,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(fontSize: 12, color: context.surfaces.inkMuted),
            ),
          ],
        ),
      );
    }

    return MenuAnchor(
      builder: (context, controller, child) => TextButton.icon(
        onPressed: enabled
            ? () => controller.isOpen ? controller.close() : controller.open()
            : null,
        icon: Icon(
          targetWsId == null ? LucideIcons.messageSquare : LucideIcons.folder,
          size: 14,
        ),
        label: Text(label, style: const TextStyle(fontSize: 12)),
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        ),
      ),
      menuChildren: [
        MenuItemButton(
          onPressed: () =>
              ref.read(sessionsProvider.notifier).updateDraftWorkspace(null),
          child: Text(l10n.freeChat),
        ),
        for (final ws in workspaces.where((w) => w.exists))
          MenuItemButton(
            onPressed: () =>
                ref.read(sessionsProvider.notifier).updateDraftWorkspace(ws.id),
            child: Text(ws.name),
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
  });

  final String? assistantId;
  final bool enabled;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final assistants = ref.watch(assistantsProvider).assistants;
    final current = assistants
        .where((item) => item.id == assistantId)
        .firstOrNull;
    return MenuAnchor(
      builder: (context, controller, child) => TextButton.icon(
        onPressed: enabled
            ? () => controller.isOpen ? controller.close() : controller.open()
            : null,
        icon: const Icon(LucideIcons.bot, size: 14),
        label: Text(
          current?.name ?? l10n.assistantDefaultLabel,
          style: const TextStyle(fontSize: 12),
        ),
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        ),
      ),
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

class ComposerPermissionTrigger extends StatelessWidget {
  const ComposerPermissionTrigger({
    super.key,
    required this.selected,
    required this.enabled,
    required this.onSelected,
  });

  final String selected;
  final bool enabled;
  final ValueChanged<String> onSelected;

  static const _policies = ['always', 'high_risk', 'disabled'];

  String _label(AppLocalizations l10n, String policy) => switch (policy) {
    'high_risk' => l10n.approvalPolicyHighRiskShort,
    'disabled' => l10n.approvalPolicyDisabledShort,
    _ => l10n.approvalPolicyAlwaysShort,
  };

  IconData _icon(String policy) => switch (policy) {
    'high_risk' => LucideIcons.shield,
    'disabled' => LucideIcons.ban,
    _ => LucideIcons.shieldCheck,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Tooltip(
      message: l10n.permissionSelectTooltip,
      child: MenuAnchor(
        builder: (context, controller, child) => TextButton.icon(
          onPressed: enabled
              ? () => controller.isOpen ? controller.close() : controller.open()
              : null,
          icon: Icon(_icon(selected), size: 14),
          label: Text(
            _label(l10n, selected),
            style: const TextStyle(fontSize: 12),
          ),
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          ),
        ),
        menuChildren: [
          for (final policy in _policies)
            MenuItemButton(
              onPressed: enabled ? () => onSelected(policy) : null,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_icon(policy), size: 18),
                  const SizedBox(width: 10),
                  Text(_label(l10n, policy)),
                  const SizedBox(width: 16),
                  if (selected == policy)
                    const Icon(LucideIcons.check, size: 18)
                  else
                    const SizedBox(width: 18),
                ],
              ),
            ),
        ],
      ),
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
  final ValueChanged<ModelItem> onSelected;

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
        label: Text(label, style: const TextStyle(fontSize: 12)),
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        ),
      ),
      menuChildren: [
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
  });

  final ModelItem activeModel;
  final bool enabled;
  final String currentLevel;
  final ValueChanged<String> onSelected;

  String _levelLabel(AppLocalizations l10n, String level) => switch (level) {
    'off' => l10n.thinkingOff,
    'minimal' => l10n.thinkingMinimal,
    'low' => l10n.thinkingLow,
    'medium' => l10n.thinkingMedium,
    'high' => l10n.thinkingHigh,
    'xhigh' => l10n.thinkingXHigh,
    _ => level,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final effective = effectiveComposerThinkingLevel(activeModel, currentLevel);

    return MenuAnchor(
      builder: (context, controller, child) => TextButton.icon(
        onPressed: enabled
            ? () => controller.isOpen ? controller.close() : controller.open()
            : null,
        icon: const Icon(LucideIcons.brain, size: 14),
        label: Text(
          _levelLabel(l10n, effective),
          style: const TextStyle(fontSize: 12),
        ),
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        ),
      ),
      menuChildren: [
        for (final level in activeModel.thinkingLevels)
          MenuItemButton(
            onPressed: () => onSelected(level),
            child: Text(_levelLabel(l10n, level)),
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
