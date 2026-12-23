import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/assistant_avatar.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import '../session/session_provider.dart';
import '../settings/assistants_provider.dart';
import '../settings/settings_models.dart';
import '../settings/thinking_slider.dart';
import '../workspace/add_workspace_dialog.dart';
import '../workspace/workspace_models.dart';

export 'composer_status_bars.dart';

String effectiveComposerThinkingLevel(ModelItem model, String requested) {
  return model.thinkingLevels.contains(requested)
      ? requested
      : model.thinkingLevels.firstOrNull ?? 'off';
}

ButtonStyle _composerTriggerStyle(
  BuildContext context, {
  EdgeInsetsGeometry? padding,
}) {
  final surfaces = context.surfaces;
  return TextButton.styleFrom(
    visualDensity: VisualDensity.compact,
    foregroundColor: surfaces.inkSecondary,
    disabledForegroundColor: surfaces.inkDisabled,
    padding: padding ?? const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
  );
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
    final session = this.session;
    final targetWsId = session == null
        ? draft.workspaceId
        : session.workspaceId;
    final wsName = workspaces
        .where((w) => w.id == targetWsId)
        .map((w) => w.name)
        .firstOrNull;
    final label =
        wsName ?? (session == null ? l10n.launchWorkspace : l10n.freeChat);

    final icon = targetWsId == null
        ? LucideIcons.messageSquare
        : LucideIcons.folder;

    if (session != null) {
      final color = context.surfaces.inkMuted;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!compact) ...[
              Icon(icon, size: 14, color: color),
              const SizedBox(width: QingluanSpacing.xs),
            ],
            Flexible(child: _composerLabel(label, color: color)),
          ],
        ),
      );
    }

    return MenuAnchor(
      builder: (context, controller, child) => _composerLabelButton(
        context,
        label: label,
        icon: compact ? null : icon,
        onPressed: enabled
            ? () => controller.isOpen ? controller.close() : controller.open()
            : null,
      ),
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
    final catalog = ref.watch(assistantsProvider);
    final assistants = catalog.assistants
        .where((a) => a.canBePrimary)
        .toList(growable: false);
    final current = catalog.assistantFor(assistantId);
    final label = current?.name ?? l10n.assistantDefaultLabel;
    return MenuAnchor(
      builder: (context, controller, child) {
        void toggle() =>
            controller.isOpen ? controller.close() : controller.open();
        if (compact) {
          return Tooltip(
            message: label,
            child: InkWell(
              onTap: enabled ? toggle : null,
              borderRadius: BorderRadius.circular(999),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Opacity(
                  opacity: enabled ? 1 : 0.45,
                  child: AssistantAvatarCircle(
                    iconKey: current?.icon,
                    size: 20,
                  ),
                ),
              ),
            ),
          );
        }
        return TextButton.icon(
          onPressed: enabled ? toggle : null,
          icon: AssistantAvatarCircle(iconKey: current?.icon, size: 18),
          label: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 100),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          style: _composerTriggerStyle(context),
        );
      },
      menuChildren: [
        for (final assistant in assistants)
          MenuItemButton(
            leadingIcon: AssistantAvatarCircle(
              iconKey: assistant.icon,
              size: 18,
            ),
            trailingIcon: assistant.id == current?.id
                ? const Icon(LucideIcons.check, size: 16)
                : null,
            onPressed: () => onSelected(assistant.id),
            child: Text(assistant.name),
          ),
        if (assistants.isNotEmpty) const Divider(height: 1),
        MenuItemButton(
          leadingIcon: const Icon(LucideIcons.settings2, size: 15),
          onPressed: () => context.go('/settings?section=assistants'),
          child: Text(l10n.manageAssistants),
        ),
      ],
    );
  }
}

class ComposerModelTrigger extends StatefulWidget {
  const ComposerModelTrigger({
    super.key,
    required this.available,
    required this.active,
    required this.unavailableLabel,
    required this.onSelected,
    required this.compact,
    this.followsAssistantDefault = false,
  });

  final List<ModelItem> available;
  final ModelItem? active;
  final String? unavailableLabel;
  final ValueChanged<ModelItem?> onSelected;
  final bool compact;
  final bool followsAssistantDefault;

  @override
  State<ComposerModelTrigger> createState() => _ComposerModelTriggerState();
}

class _ComposerModelTriggerState extends State<ComposerModelTrigger> {
  static const _filterThreshold = 8;
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearFilter() {
    if (_query.isEmpty && _searchController.text.isEmpty) return;
    _searchController.clear();
    setState(() => _query = '');
  }

  bool _isSelectedModel(ModelItem model) {
    final active = widget.active;
    return !widget.followsAssistantDefault &&
        active != null &&
        active.providerId == model.providerId &&
        active.modelId == model.modelId;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final active = widget.active;
    final unavailableLabel = widget.unavailableLabel;
    final label =
        active?.name ??
        (unavailableLabel == null
            ? l10n.selectModel
            : '$unavailableLabel · ${l10n.unavailableModelSuffix}');
    final normalized = _query.trim().toLowerCase();
    final filtered = normalized.isEmpty
        ? widget.available
        : widget.available
              .where(
                (m) =>
                    m.name.toLowerCase().contains(normalized) ||
                    m.modelId.toLowerCase().contains(normalized) ||
                    m.providerId.toLowerCase().contains(normalized),
              )
              .toList(growable: false);
    return MenuAnchor(
      onClose: _clearFilter,
      style: const MenuStyle(
        maximumSize: WidgetStatePropertyAll(Size(360, 320)),
      ),
      builder: (context, controller, child) => _composerLabelButton(
        context,
        label: label,
        icon: widget.compact ? null : LucideIcons.cpu,
        onPressed: widget.available.isEmpty
            ? null
            : () => controller.isOpen ? controller.close() : controller.open(),
      ),
      menuChildren: [
        if (widget.available.length > _filterThreshold)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
            child: TextField(
              key: const Key('composer_model_search'),
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              style: const TextStyle(fontSize: 12),
              decoration: InputDecoration(
                isDense: true,
                hintText: l10n.searchModels,
                prefixIcon: Icon(
                  LucideIcons.search,
                  size: 14,
                  color: surfaces.inkMuted,
                ),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 28,
                  minHeight: 28,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
              ),
            ),
          ),
        if (normalized.isEmpty)
          MenuItemButton(
            trailingIcon: widget.followsAssistantDefault
                ? const Icon(LucideIcons.check, size: 16)
                : null,
            onPressed: () {
              _clearFilter();
              widget.onSelected(null);
            },
            child: Text(l10n.followAssistantDefault),
          ),
        if (normalized.isEmpty)
          MenuItemButton(
            leadingIcon: const Icon(LucideIcons.settings2, size: 16),
            onPressed: () => context.go(
              Uri(
                path: '/settings',
                queryParameters: {'section': 'models', 'model': ?active?.key},
              ).toString(),
            ),
            child: Text(l10n.settingsManageModels),
          ),
        if (normalized.isEmpty && unavailableLabel != null)
          MenuItemButton(
            onPressed: null,
            child: Text('$unavailableLabel · ${l10n.unavailableModelSuffix}'),
          ),
        if (filtered.isEmpty)
          MenuItemButton(onPressed: null, child: Text(l10n.noMatchingModels)),
        for (final m in filtered)
          MenuItemButton(
            trailingIcon: _isSelectedModel(m)
                ? const Icon(LucideIcons.check, size: 16)
                : null,
            onPressed: () {
              _clearFilter();
              widget.onSelected(m);
            },
            child: Text('${m.name} (${m.providerId})'),
          ),
      ],
    );
  }
}

Widget _composerLabelButton(
  BuildContext context, {
  required String label,
  required IconData? icon,
  required VoidCallback? onPressed,
}) => TextButton.icon(
  onPressed: onPressed,
  icon: icon == null ? null : Icon(icon, size: 14),
  label: _composerLabel(label),
  style: _composerTriggerStyle(
    context,
    padding: EdgeInsets.symmetric(
      horizontal: icon == null ? 6 : 8,
      vertical: 4,
    ),
  ),
);

Widget _composerLabel(String label, {Color? color}) => Tooltip(
  message: label,
  excludeFromSemantics: true,
  child: Text(
    label,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(fontSize: 12, color: color),
  ),
);

class ComposerThinkingTrigger extends StatelessWidget {
  const ComposerThinkingTrigger({
    super.key,
    required this.activeModel,
    required this.enabled,
    required this.currentLevel,
    required this.onSelected,
    this.compact = false,
    this.followsAssistantDefault = false,
  });

  final ModelItem activeModel;
  final bool enabled;
  final String currentLevel;
  final ValueChanged<String?> onSelected;
  final bool compact;
  final bool followsAssistantDefault;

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
          style: _composerTriggerStyle(context),
        );
      },
      menuChildren: [
        MenuItemButton(
          trailingIcon: followsAssistantDefault
              ? const Icon(LucideIcons.check, size: 16)
              : null,
          onPressed: () => onSelected(null),
          child: Text(l10n.followAssistantDefault),
        ),
        SizedBox(
          width: 260,
          child: Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ThinkingSlider(
              levels: activeModel.thinkingLevels,
              value: effective,
              onSelected: enabled ? onSelected : null,
            ),
          ),
        ),
      ],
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
    final surfaces = context.surfaces;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 16),
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        foregroundColor: surfaces.inkSecondary,
        disabledForegroundColor: surfaces.inkDisabled,
      ),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
    );
  }
}
