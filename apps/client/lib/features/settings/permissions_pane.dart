import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'settings_provider.dart';

/// 权限与安全设置面板。
class PermissionsPane extends ConsumerWidget {
  const PermissionsPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = Theme.of(context).extension<QingluanSurfaceColors>()!;
    final scheme = Theme.of(context).colorScheme;
    final policy = ref.watch(
      settingsBundleProvider.select((b) => b.settings.approvalPolicy),
    );
    final notifier = ref.read(settingsBundleProvider.notifier);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          l10n.settingsPermissions,
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        Material(
          color: surfaces.subtle,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: surfaces.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: RadioGroup<String>(
              groupValue: policy,
              onChanged: (next) {
                if (next != null) {
                  notifier.updateAppSettings(approvalPolicy: next);
                }
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.approvalPolicyLabel,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 10),
                  RadioListTile<String>(
                    contentPadding: EdgeInsets.zero,
                    value: 'high_risk',
                    title: const Text('仅高风险询问'),
                    subtitle: Text(
                      l10n.approvalPolicyHighRisk,
                      style: TextStyle(color: surfaces.inkSecondary),
                    ),
                  ),
                  RadioListTile<String>(
                    contentPadding: EdgeInsets.zero,
                    value: 'always',
                    title: const Text('每次询问'),
                    subtitle: Text(
                      l10n.approvalPolicyAlways,
                      style: TextStyle(color: surfaces.inkSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: surfaces.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.shield_outlined, size: 20, color: scheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.securityBoundaryNote,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: surfaces.inkSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
