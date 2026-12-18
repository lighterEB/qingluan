import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../app/v4_surface.dart';
import '../../l10n/generated/app_localizations.dart';
import 'provider_brand_icon.dart';
import 'provider_catalog_meta.dart';
import 'settings_models.dart';

/// 模型服务商目录页：按分组展示图标卡片，点击进入详情，已配置服务商可直接启停。
class ProviderCatalogPage extends StatefulWidget {
  const ProviderCatalogPage({
    super.key,
    required this.providers,
    required this.onOpen,
    required this.onAdd,
    required this.onToggleEnabled,
    this.locked = false,
  });

  final List<ProviderItem> providers;
  final ValueChanged<ProviderItem> onOpen;
  final VoidCallback? onAdd;
  final void Function(ProviderItem provider, bool enabled)? onToggleEnabled;
  final bool locked;

  @override
  State<ProviderCatalogPage> createState() => _ProviderCatalogPageState();
}

class _ProviderCatalogPageState extends State<ProviderCatalogPage> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final configuredCount = widget.providers.where((p) => p.configured).length;
    final query = _query.trim().toLowerCase();
    final filtered = query.isEmpty
        ? widget.providers
        : widget.providers
              .where(
                (p) =>
                    p.name.toLowerCase().contains(query) ||
                    p.id.toLowerCase().contains(query),
              )
              .toList(growable: false);
    final sections = <(ProviderGroup, List<ProviderItem>)>[];
    for (final group in providerGroupOrder) {
      final items = filtered
          .where((p) => providerGroupOf(p) == group)
          .toList(growable: false);
      if (items.isEmpty) continue;
      sections.add((group, items));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
      children: [
        V4PageHeader(
          title: l10n.providersTitle,
          actions: [
            SizedBox(
              width: 220,
              child: TextField(
                controller: _searchController,
                style: const TextStyle(fontSize: 12.5),
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: l10n.searchProviders,
                  prefixIcon: const Icon(LucideIcons.search, size: 15),
                  isDense: true,
                ),
              ),
            ),
            FilledButton.icon(
              onPressed: widget.onAdd,
              icon: const Icon(LucideIcons.plus, size: 16),
              label: Text(l10n.addCustomProvider),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (configuredCount == 0 && widget.providers.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(QingluanRadius.md),
            ),
            child: Text(
              l10n.providerEmptyHint,
              style: TextStyle(
                fontSize: 12.5,
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (sections.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Center(
              child: Text(
                query.isEmpty
                    ? l10n.noProviders
                    : l10n.noMatchingProviders,
                style: TextStyle(color: surfaces.inkMuted),
              ),
            ),
          ),
        for (final (group, items) in sections) ...[
          _SectionHeader(label: _groupLabel(l10n, group), count: items.length),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 760
                  ? 3
                  : constraints.maxWidth >= 480
                  ? 2
                  : 1;
              const spacing = 8.0;
              final cardWidth =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final provider in items)
                    SizedBox(
                      width: cardWidth,
                      child: _ProviderCard(
                        provider: provider,
                        onOpen: () => widget.onOpen(provider),
                        onToggleEnabled:
                            widget.locked || !provider.configured
                            ? null
                            : (enabled) =>
                                  widget.onToggleEnabled!(provider, enabled),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }

  String _groupLabel(AppLocalizations l10n, ProviderGroup group) =>
      switch (group) {
        ProviderGroup.connected => l10n.providerGroupConnected,
        ProviderGroup.vendor => l10n.providerGroupVendor,
        ProviderGroup.gateway => l10n.providerGroupGateway,
        ProviderGroup.plan => l10n.providerGroupPlan,
        ProviderGroup.preset => l10n.providerGroupPreset,
        ProviderGroup.custom => l10n.providerGroupCustom,
      };
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: surfaces.ink,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          '$count',
          style: TextStyle(fontSize: 11.5, color: surfaces.inkMuted),
        ),
      ],
    );
  }
}

class _ProviderCard extends StatelessWidget {
  const _ProviderCard({
    required this.provider,
    required this.onOpen,
    required this.onToggleEnabled,
  });

  final ProviderItem provider;
  final VoidCallback onOpen;
  final ValueChanged<bool>? onToggleEnabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final status = _status(l10n, provider);
    final countText = provider.configured
        ? l10n.providerModelsCountLabel(provider.modelCount)
        : l10n.providerBuiltinModelsStat(provider.modelCount);
    return Material(
      color: surfaces.sheet,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.md),
        side: BorderSide(color: surfaces.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        hoverColor: surfaces.hover,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              ProviderBrandIcon(
                providerId: provider.id,
                name: provider.name,
                baseUrl: provider.baseUrl,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      provider.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: surfaces.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: switch (status.tone) {
                              _StatusTone.ok => surfaces.success,
                              _StatusTone.error => scheme.error,
                              _StatusTone.neutral => surfaces.inkDisabled,
                            },
                          ),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            '${status.label} · $countText',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: surfaces.inkMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (onToggleEnabled != null) ...[
                const SizedBox(width: 6),
                Transform.scale(
                  scale: 0.85,
                  child: Switch(
                    value: provider.enabled,
                    onChanged: onToggleEnabled,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  ({String label, _StatusTone tone}) _status(
    AppLocalizations l10n,
    ProviderItem provider,
  ) {
    if (!provider.configured) {
      return (label: l10n.providerStatusNotConfigured, tone: _StatusTone.neutral);
    }
    if (!provider.enabled) {
      return (label: l10n.providerStatusDisabled, tone: _StatusTone.neutral);
    }
    if (provider.lastCheck != null && !provider.lastCheck!.ok) {
      return (label: l10n.providerStatusCheckFailed, tone: _StatusTone.error);
    }
    return (label: l10n.providerStatusConnected, tone: _StatusTone.ok);
  }
}

enum _StatusTone { ok, error, neutral }
