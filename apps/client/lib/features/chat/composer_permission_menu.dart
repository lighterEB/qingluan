import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../l10n/generated/app_localizations.dart';

class ComposerPermissionTrigger extends StatelessWidget {
  const ComposerPermissionTrigger({
    super.key,
    required this.selected,
    required this.enabled,
    required this.onSelected,
    this.roleRestrictionNote,
  });

  final String selected;
  final bool enabled;
  final ValueChanged<String> onSelected;
  final String? roleRestrictionNote;

  Future<void> _select(BuildContext context, String policy) async {
    if (policy == selected) return;
    if (policy == 'full_access') {
      final l10n = AppLocalizations.of(context)!;
      final scheme = Theme.of(context).colorScheme;
      final warningText = roleRestrictionNote == null
          ? l10n.approvalPolicyFullAccessWarning
          : '${l10n.approvalPolicyFullAccessWarning}\n\n$roleRestrictionNote';
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => QingluanAlertDialog(
          icon: Icon(LucideIcons.triangleAlert, color: scheme.error),
          title: Text(l10n.approvalPolicyFullAccessTitle),
          content: Text(warningText),
          actions: [
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.approvalPolicyFullAccessEnable),
            ),
          ],
        ),
      );
      if (accepted != true || !context.mounted) return;
    }
    onSelected(policy);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final options = [
      (
        id: 'always',
        icon: LucideIcons.shieldCheck,
        label: l10n.approvalPolicyAlwaysShort,
        detail: l10n.approvalPolicyAlways,
      ),
      (
        id: 'high_risk',
        icon: LucideIcons.circlePlay,
        label: l10n.approvalPolicyHighRiskShort,
        detail: l10n.approvalPolicyHighRisk,
      ),
      (
        id: 'lead_auto',
        icon: LucideIcons.bot,
        label: l10n.approvalPolicyLeadAutoShort,
        detail: l10n.approvalPolicyLeadAuto,
      ),
      (
        id: 'full_access',
        icon: LucideIcons.triangleAlert,
        label: l10n.approvalPolicyFullAccessShort,
        detail: l10n.approvalPolicyFullAccess,
      ),
    ];
    final current = options.firstWhere(
      (option) => option.id == selected,
      orElse: () => options.first,
    );
    final isFullAccess = current.id == 'full_access';
    return Tooltip(
      message: l10n.permissionSelectTooltip,
      child: MenuAnchor(
        builder: (context, controller, child) => TextButton(
          key: const Key('composer_permission_menu'),
          onPressed: enabled
              ? () => controller.isOpen ? controller.close() : controller.open()
              : null,
          style: TextButton.styleFrom(
            foregroundColor: isFullAccess
                ? scheme.onTertiaryContainer
                : scheme.onSurfaceVariant,
            disabledForegroundColor: isFullAccess
                ? scheme.onTertiaryContainer
                : null,
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                current.icon,
                size: 15,
                color: isFullAccess ? scheme.tertiary : null,
              ),
              const SizedBox(width: 5),
              Text(current.label, style: const TextStyle(fontSize: 12)),
              const SizedBox(width: 4),
              const Icon(LucideIcons.chevronDown, size: 12),
            ],
          ),
        ),
        menuChildren: [
          if (roleRestrictionNote case final note?) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 285),
                child: Text(
                  note,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
          ],
          for (final option in options)
            MenuItemButton(
              onPressed: enabled ? () => _select(context, option.id) : null,
              leadingIcon: Icon(option.icon, size: 18),
              trailingIcon: current.id == option.id
                  ? const Icon(LucideIcons.check, size: 17)
                  : null,
              style: option.id == 'full_access'
                  ? MenuItemButton.styleFrom(
                      foregroundColor: scheme.error,
                      iconColor: scheme.error,
                    )
                  : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 285),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        option.label,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        option.detail,
                        style: TextStyle(
                          fontSize: 12,
                          color: option.id == 'full_access'
                              ? scheme.error
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
