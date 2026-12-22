import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import 'provider_brand_icon.dart';
import 'provider_catalog_meta.dart';
import 'settings_models.dart';

class ProviderCatalogHeader extends StatelessWidget {
  const ProviderCatalogHeader({super.key, required this.onAdd});
  final VoidCallback? onAdd;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.providersTitle,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  l.providerPageDescription,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(LucideIcons.plus, size: 16),
            label: Text(l.addCustomProvider),
          ),
        ],
      ),
    );
  }
}

class ProviderCatalogPage extends StatefulWidget {
  const ProviderCatalogPage({
    super.key,
    required this.providers,
    required this.onOpen,
    required this.selectedId,
    required this.compact,
    required this.onToggleEnabled,
    required this.busyProviders,
  });
  final List<ProviderItem> providers;
  final ValueChanged<ProviderItem> onOpen;
  final String? selectedId;
  final bool compact;
  final void Function(ProviderItem, bool)? onToggleEnabled;
  final Set<String> busyProviders;
  @override
  State<ProviderCatalogPage> createState() => _ProviderCatalogPageState();
}

class _ProviderCatalogPageState extends State<ProviderCatalogPage> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final matches = widget.providers.where(
      (p) =>
          p.id.toLowerCase().contains(_query) ||
          p.name.toLowerCase().contains(_query),
    );
    final configured = matches.where((p) => p.configured);
    final others = matches.where((p) => !p.configured);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 6),
          child: TextField(
            style: const TextStyle(fontSize: 13),
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
            decoration: InputDecoration(
              hintText: l.searchProviders,
              prefixIcon: const Icon(LucideIcons.search, size: 15),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 20),
            children: [
              if (matches.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    _query.isEmpty ? l.noProviders : l.noMatchingProviders,
                  ),
                ),
              if (configured.isNotEmpty)
                ..._group(context, l.providerConfigured, configured),
              if (others.isNotEmpty)
                ..._group(context, l.providerOthers, others),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _group(
    BuildContext context,
    String label,
    Iterable<ProviderItem> items,
  ) {
    final l = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 12, 10, 6),
        child: Text(
          label,
          style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
        ),
      ),
      for (final p in items)
        Material(
          color: widget.selectedId == p.id
              ? surfaces.selected
              : Colors.transparent,
          borderRadius: BorderRadius.circular(QingluanRadius.sm),
          child: InkWell(
            onTap: () => widget.onOpen(p),
            borderRadius: BorderRadius.circular(QingluanRadius.sm),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Row(
                children: [
                  ProviderBrandIcon(
                    providerId: p.id,
                    name: p.name,
                    baseUrl: p.baseUrl,
                    size: 23,
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      p.name,
                      style: TextStyle(
                        fontSize: 13,
                        color: widget.selectedId == p.id
                            ? Theme.of(context).colorScheme.primary
                            : surfaces.ink,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (widget.compact) ...[
                    Text(
                      p.configured
                          ? '${providerStatus(l, p)} · ${l.providerModelsCountLabel(p.modelCount)}'
                          : l.providerConnectionSettings,
                      style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
                    ),
                    if (p.configured)
                      Transform.scale(
                        scale: .7,
                        child: Switch(
                          value: p.enabled,
                          onChanged:
                              widget.onToggleEnabled == null ||
                                  widget.busyProviders.contains(p.id)
                              ? null
                              : (v) => widget.onToggleEnabled!(p, v),
                        ),
                      ),
                    const Icon(LucideIcons.chevronRight, size: 14),
                  ] else if (!p.enabled && p.configured)
                    Text(
                      l.providerStatusDisabled,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
          ),
        ),
    ];
  }
}
