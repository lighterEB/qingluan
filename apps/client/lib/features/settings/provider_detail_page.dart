import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../app/v4_surface.dart';
import '../../l10n/generated/app_localizations.dart';
import 'models_pane.dart';
import 'provider_brand_icon.dart';
import 'settings_models.dart';

/// 模型服务商详情页：头部状态与概览，下方为「模型」与「连接」两个页签。
class ProviderDetailPage extends StatelessWidget {
  const ProviderDetailPage({
    super.key,
    required this.provider,
    required this.providerModels,
    required this.tab,
    required this.onTabChanged,
    required this.onBack,
    required this.onToggleEnabled,
    required this.onDeleteProvider,
    required this.connected,
    required this.busy,
    required this.providerInUse,
    required this.connectionPanel,
  });

  final ProviderItem provider;
  final List<ModelItem> providerModels;
  final int tab;
  final ValueChanged<int> onTabChanged;
  final VoidCallback onBack;
  final ValueChanged<bool>? onToggleEnabled;
  final VoidCallback? onDeleteProvider;
  final bool connected;
  final bool busy;
  final bool providerInUse;
  final Widget connectionPanel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(context, l10n),
        Expanded(
          child: tab == 0
              ? ProviderModelsPane(
                  key: ValueKey(provider.id),
                  provider: provider,
                  connected: connected,
                  providerInUse: providerInUse,
                )
              : connectionPanel,
        ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context, AppLocalizations l10n) {
    final surfaces = context.surfaces;
    final status = _statusOf(l10n, provider);
    final availableCount = providerModels
        .where((model) => model.available)
        .length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onBack,
              icon: const Icon(LucideIcons.arrowLeft, size: 15),
              label: Text(l10n.providerBrowseCatalog),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              ProviderBrandIcon(
                providerId: provider.id,
                name: provider.name,
                baseUrl: provider.baseUrl,
                size: 40,
              ),
              const SizedBox(width: 12),
              Expanded(child: _buildTitle(context, surfaces, status)),
              Transform.scale(
                scale: 0.85,
                child: Switch(
                  value: provider.enabled,
                  onChanged: onToggleEnabled,
                ),
              ),
              if (provider.isCustom) _buildMoreMenu(context, l10n),
            ],
          ),
          const SizedBox(height: 12),
          _buildStats(context, l10n, availableCount),
          const SizedBox(height: 8),
          V4TabsLine(
            tabs: [l10n.providerModelList, l10n.providerConnectionSettings],
            selectedIndex: tab,
            onSelected: onTabChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildTitle(
    BuildContext context,
    QingluanSurfaceColors surfaces,
    ({String label, V4PillTone tone}) status,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                provider.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            V4Pill(text: status.label, tone: status.tone),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          provider.baseUrl == null
              ? provider.id
              : '${provider.id} · ${provider.baseUrl}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11.5, color: surfaces.inkMuted),
        ),
      ],
    );
  }

  Widget _buildMoreMenu(BuildContext context, AppLocalizations l10n) {
    final error = Theme.of(context).colorScheme.error;
    return PopupMenuButton<String>(
      tooltip: l10n.providerDetailMore,
      icon: Icon(
        LucideIcons.ellipsisVertical,
        size: 18,
        color: context.surfaces.inkMuted,
      ),
      onSelected: (_) => onDeleteProvider?.call(),
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          value: 'delete',
          enabled: onDeleteProvider != null,
          child: Row(
            children: [
              Icon(LucideIcons.trash2, size: 15, color: error),
              const SizedBox(width: 8),
              Text(l10n.deleteProvider, style: TextStyle(color: error)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStats(
    BuildContext context,
    AppLocalizations l10n,
    int availableCount,
  ) {
    final stats = [
      _StatCard(
        label: l10n.providerOverviewModels,
        value: provider.configured
            ? l10n.providerModelsStat(availableCount, providerModels.length)
            : l10n.providerBuiltinModelsStat(provider.modelCount),
      ),
      _StatCard(
        label: l10n.providerOverviewCheck,
        value: _checkText(l10n, provider),
        tone: _checkTone(provider),
      ),
      _StatCard(
        label: l10n.providerOverviewAuth,
        value: provider.configured
            ? _authText(l10n, provider)
            : l10n.providerStatusNotConfigured,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 640) {
          return Row(
            children: [
              for (var i = 0; i < stats.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: stats[i]),
              ],
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: stats[0]),
            const SizedBox(width: 8),
            Expanded(child: stats[1]),
          ],
        );
      },
    );
  }

  static ({String label, V4PillTone tone}) _statusOf(
    AppLocalizations l10n,
    ProviderItem provider,
  ) {
    if (!provider.configured) {
      return (
        label: l10n.providerStatusNotConfigured,
        tone: V4PillTone.neutral,
      );
    }
    if (!provider.enabled) {
      return (label: l10n.providerStatusDisabled, tone: V4PillTone.neutral);
    }
    if (provider.lastCheck != null && !provider.lastCheck!.ok) {
      return (label: l10n.providerStatusCheckFailed, tone: V4PillTone.danger);
    }
    return (label: l10n.providerStatusConnected, tone: V4PillTone.success);
  }

  static String _checkText(AppLocalizations l10n, ProviderItem provider) {
    final check = provider.lastCheck;
    if (!provider.configured || check == null) return l10n.providerNotChecked;
    if (!check.ok) return l10n.providerStatusCheckFailed;
    return l10n.providerTestSuccess(check.latencyMs);
  }

  static V4PillTone _checkTone(ProviderItem provider) {
    final check = provider.lastCheck;
    if (check == null) return V4PillTone.neutral;
    return check.ok ? V4PillTone.success : V4PillTone.danger;
  }

  static String _authText(AppLocalizations l10n, ProviderItem provider) {
    final source = provider.authSource;
    if (source == null || source.isEmpty) return l10n.providerAuthApiKey;
    return source;
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, this.tone});

  final String label;
  final String value;
  final V4PillTone? tone;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: surfaces.subtle,
        borderRadius: BorderRadius.circular(QingluanRadius.sm),
        border: Border.all(color: surfaces.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11.5, color: surfaces.inkMuted),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              color: switch (tone) {
                V4PillTone.success => surfaces.success,
                V4PillTone.danger => Theme.of(context).colorScheme.error,
                _ => surfaces.ink,
              },
            ),
          ),
        ],
      ),
    );
  }
}
