import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../workspace/workspace_models.dart';
import '../workspace/workspace_provider.dart';
import 'settings_provider.dart';

/// 权限与安全设置面板。
class PermissionsPane extends ConsumerWidget {
  const PermissionsPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = Theme.of(context).extension<QingluanSurfaceColors>()!;
    final scheme = Theme.of(context).colorScheme;
    final settings = ref.watch(
      settingsBundleProvider.select((b) => b.settings),
    );
    final notifier = ref.read(settingsBundleProvider.notifier);
    final workspaces = ref.watch(workspacesProvider);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          l10n.settingsPermissions,
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        _ApprovalPolicyCard(
          surfaces: surfaces,
          policy: settings.approvalPolicy,
          onChanged: (next) => notifier.updateAppSettings(approvalPolicy: next),
        ),
        const SizedBox(height: 16),
        _ResourcePolicyCard(
          surfaces: surfaces,
          policy: settings.projectResourcePolicy,
          onChanged: (next) =>
              notifier.updateAppSettings(projectResourcePolicy: next),
        ),
        const SizedBox(height: 16),
        _WorkspaceTrustCard(surfaces: surfaces, workspaces: workspaces),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(QingluanRadius.xl),
            border: Border.all(color: surfaces.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(LucideIcons.shield, size: 20, color: scheme.primary),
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

class _ApprovalPolicyCard extends StatelessWidget {
  const _ApprovalPolicyCard({
    required this.surfaces,
    required this.policy,
    required this.onChanged,
  });

  final QingluanSurfaceColors surfaces;
  final String policy;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Material(
      color: surfaces.subtle,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        side: BorderSide(color: surfaces.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: RadioGroup<String>(
          groupValue: policy,
          onChanged: (next) {
            if (next != null) onChanged(next);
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
                value: 'always',
                title: Text(l10n.approvalPolicyAlwaysShort),
                subtitle: Text(
                  l10n.approvalPolicyAlways,
                  style: TextStyle(color: surfaces.inkSecondary),
                ),
              ),
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                value: 'high_risk',
                title: Text(l10n.approvalPolicyHighRiskShort),
                subtitle: Text(
                  l10n.approvalPolicyHighRisk,
                  style: TextStyle(color: surfaces.inkSecondary),
                ),
              ),
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                value: 'disabled',
                title: Text(l10n.approvalPolicyDisabledShort),
                subtitle: Text(
                  l10n.approvalPolicyDisabled,
                  style: TextStyle(color: surfaces.inkSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResourcePolicyCard extends StatelessWidget {
  const _ResourcePolicyCard({
    required this.surfaces,
    required this.policy,
    required this.onChanged,
  });

  final QingluanSurfaceColors surfaces;
  final String policy;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Material(
      color: surfaces.subtle,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        side: BorderSide(color: surfaces.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: RadioGroup<String>(
          groupValue: policy,
          onChanged: (next) {
            if (next != null) onChanged(next);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.resourcePolicyLabel,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 10),
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                value: 'ask',
                title: Text(l10n.resourcePolicyAskShort),
                subtitle: Text(
                  l10n.resourcePolicyAsk,
                  style: TextStyle(color: surfaces.inkSecondary),
                ),
              ),
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                value: 'deny',
                title: Text(l10n.trustDenyAlways),
                subtitle: Text(
                  l10n.resourcePolicyDeny,
                  style: TextStyle(color: surfaces.inkSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkspaceTrustCard extends ConsumerWidget {
  const _WorkspaceTrustCard({required this.surfaces, required this.workspaces});

  final QingluanSurfaceColors surfaces;
  final List<WorkspaceItem> workspaces;

  Future<void> _applyDecision(
    BuildContext context,
    WidgetRef ref,
    String workspaceId,
    String decision,
  ) async {
    try {
      await ref
          .read(workspacesProvider.notifier)
          .updateTrust(workspaceId, decision);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Material(
      color: surfaces.subtle,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        side: BorderSide(color: surfaces.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.workspaceTrustListTitle,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 10),
            if (workspaces.isEmpty)
              Text(
                '暂无工作区',
                style: TextStyle(fontSize: 12.5, color: surfaces.inkMuted),
              )
            else
              for (final ws in workspaces)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ws.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              '${_trustLabel(l10n, ws.trustStatus)} · ${ws.path}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: surfaces.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (ws.trustStatus != 'trusted')
                        TextButton(
                          onPressed: () =>
                              _applyDecision(context, ref, ws.id, 'trust'),
                          child: Text(l10n.trustWorkspace),
                        ),
                      if (ws.trustStatus != 'denied')
                        TextButton(
                          onPressed: () =>
                              _applyDecision(context, ref, ws.id, 'deny'),
                          child: Text(l10n.trustDenyAlways),
                        ),
                      if (ws.trustStatus != 'undecided')
                        TextButton(
                          onPressed: () =>
                              _applyDecision(context, ref, ws.id, 'reset'),
                          child: Text(l10n.trustRevoke),
                        ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  String _trustLabel(AppLocalizations l10n, String status) {
    return switch (status) {
      'trusted' => l10n.trustStatusTrusted,
      'denied' => l10n.trustStatusDenied,
      'session_denied' => l10n.trustStatusSessionDenied,
      _ => l10n.trustStatusUndecided,
    };
  }
}
