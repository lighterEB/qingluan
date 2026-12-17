import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../app/v4_surface.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../workspace/workspace_models.dart';
import '../workspace/workspace_provider.dart';
import 'auto_approval_rules_card.dart';
import 'settings_provider.dart';

/// 权限与安全设置面板（v4 卡片选择 + 扁平列表风格）。
class PermissionsPane extends ConsumerWidget {
  const PermissionsPane({super.key});

  Future<void> _updateSettings(
    BuildContext context,
    SettingsBundleNotifier notifier, {
    String? approvalPolicy,
    String? projectResourcePolicy,
  }) async {
    try {
      await notifier.updateAppSettings(
        approvalPolicy: approvalPolicy,
        projectResourcePolicy: projectResourcePolicy,
      );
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
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final connected = ref.watch(runtimeApiProvider) != null;
    final settings = ref.watch(
      settingsBundleProvider.select((b) => b.settings),
    );
    final notifier = ref.read(settingsBundleProvider.notifier);
    final workspaces = ref.watch(workspacesProvider);

    return V4TwoColumnStage(
      main: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          V4PageHeader(title: l10n.settingsPermissions),
          if (!connected) ...[
            const SizedBox(height: 12),
            V4SurfaceCard(
              backgroundColor: surfaces.subtle,
              child: Row(
                children: [
                  Icon(LucideIcons.wifiOff, size: 15, color: scheme.error),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.settingsDisconnectedNotice,
                      style: TextStyle(fontSize: 12, color: scheme.error),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          V4SectionTitle(text: l10n.approvalPolicyLabel),
          const SizedBox(height: 10),
          _ApprovalPolicyGrid(
            policy: settings.approvalPolicy,
            enabled: connected,
            onChanged: (next) =>
                _updateSettings(context, notifier, approvalPolicy: next),
          ),
          if (settings.approvalPolicy == 'lead_auto') ...[
            const SizedBox(height: 18),
            const AutoApprovalRulesCard(),
          ],
          const SizedBox(height: 20),
          V4SectionTitle(text: l10n.resourcePolicyLabel),
          const SizedBox(height: 10),
          _ResourcePolicyList(
            policy: settings.projectResourcePolicy,
            enabled: connected,
            onChanged: (next) =>
                _updateSettings(context, notifier, projectResourcePolicy: next),
          ),
          const SizedBox(height: 20),
          V4SectionTitle(text: l10n.workspaceTrustListTitle),
          const SizedBox(height: 10),
          _WorkspaceTrustList(workspaces: workspaces, enabled: connected),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: surfaces.subtle,
              borderRadius: BorderRadius.circular(QingluanRadius.xl),
              border: Border.all(color: surfaces.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(LucideIcons.shield, size: 18, color: scheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.securityBoundaryNote,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: surfaces.inkSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ApprovalPolicyGrid extends StatelessWidget {
  const _ApprovalPolicyGrid({
    required this.policy,
    required this.enabled,
    required this.onChanged,
  });

  final String policy;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final items = [
      (
        value: 'always',
        icon: LucideIcons.shieldCheck,
        title: l10n.approvalPolicyAlwaysShort,
        desc: l10n.approvalPolicyAlways,
      ),
      (
        value: 'high_risk',
        icon: LucideIcons.shieldAlert,
        title: l10n.approvalPolicyHighRiskShort,
        desc: l10n.approvalPolicyHighRisk,
      ),
      (
        value: 'lead_auto',
        icon: LucideIcons.zap,
        title: l10n.approvalPolicyLeadAutoShort,
        desc: l10n.approvalPolicyLeadAuto,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 640;
        const gap = 10.0;
        Widget buildCard(
          ({String value, IconData icon, String title, String desc}) item,
        ) {
          return Opacity(
            opacity: enabled ? 1 : 0.6,
            child: V4SurfaceCard(
              selected: policy == item.value,
              onTap: enabled ? () => onChanged(item.value) : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        item.icon,
                        size: 15,
                        color: policy == item.value
                            ? Theme.of(context).colorScheme.primary
                            : context.surfaces.inkSecondary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: context.surfaces.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.desc,
                    style: TextStyle(
                      fontSize: 11.8,
                      height: 1.45,
                      color: context.surfaces.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        if (!wide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(height: gap),
                buildCard(items[i]),
              ],
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(width: gap),
                Expanded(child: buildCard(items[i])),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ResourcePolicyList extends StatelessWidget {
  const _ResourcePolicyList({
    required this.policy,
    required this.enabled,
    required this.onChanged,
  });

  final String policy;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return RadioGroup<String>(
      groupValue: policy,
      onChanged: (next) {
        if (enabled && next != null) onChanged(next);
      },
      child: V4FlatList(
        children: [
          RadioListTile<String>(
            dense: true,
            value: 'ask',
            enabled: enabled,
            title: Text(l10n.resourcePolicyAskShort),
            subtitle: Text(
              l10n.resourcePolicyAsk,
              style: TextStyle(color: context.surfaces.inkMuted, fontSize: 12),
            ),
          ),
          RadioListTile<String>(
            dense: true,
            value: 'deny',
            enabled: enabled,
            title: Text(l10n.trustDenyAlways),
            subtitle: Text(
              l10n.resourcePolicyDeny,
              style: TextStyle(color: context.surfaces.inkMuted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkspaceTrustList extends ConsumerWidget {
  const _WorkspaceTrustList({required this.workspaces, required this.enabled});

  final List<WorkspaceItem> workspaces;
  final bool enabled;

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
    final surfaces = context.surfaces;
    if (workspaces.isEmpty) {
      return V4SurfaceCard(
        child: Text(
          l10n.noWorkspaces,
          style: TextStyle(fontSize: 12.5, color: surfaces.inkMuted),
        ),
      );
    }
    return V4FlatList(
      children: [
        for (final ws in workspaces)
          V4FlatRow(
            title: Text(ws.name),
            subtitle: Text(
              '${_trustLabel(l10n, ws.trustStatus)} · ${ws.path}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Wrap(
              spacing: 4,
              children: [
                if (ws.trustStatus != 'trusted')
                  TextButton(
                    onPressed: enabled
                        ? () => _applyDecision(context, ref, ws.id, 'trust')
                        : null,
                    child: Text(l10n.trustWorkspace),
                  ),
                if (ws.trustStatus != 'denied')
                  TextButton(
                    onPressed: enabled
                        ? () => _applyDecision(context, ref, ws.id, 'deny')
                        : null,
                    child: Text(l10n.trustDenyAlways),
                  ),
                if (ws.trustStatus != 'undecided')
                  TextButton(
                    onPressed: enabled
                        ? () => _applyDecision(context, ref, ws.id, 'reset')
                        : null,
                    child: Text(l10n.trustRevoke),
                  ),
              ],
            ),
          ),
      ],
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
