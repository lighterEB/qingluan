import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import 'settings_models.dart';

class ProviderNavigation extends StatefulWidget {
  const ProviderNavigation({
    super.key,
    required this.providers,
    required this.selectedId,
    required this.onSelect,
    required this.onAdd,
  });

  final List<ProviderItem> providers;
  final String? selectedId;
  final ValueChanged<ProviderItem>? onSelect;
  final VoidCallback? onAdd;

  @override
  State<ProviderNavigation> createState() => _ProviderNavigationState();
}

class _ProviderNavigationState extends State<ProviderNavigation> {
  final _scroll = ScrollController();
  String _query = '';

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final providers = widget.providers
        .where(
          (provider) =>
              provider.name.toLowerCase().contains(_query) ||
              provider.id.toLowerCase().contains(_query),
        )
        .toList(growable: false);
    return Container(
      width: 178,
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: surfaces.border)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 14, 10, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  onPressed: widget.onAdd,
                  icon: const Icon(LucideIcons.plus, size: 16),
                  label: Text(l10n.addCustomProvider),
                ),
                const SizedBox(height: 8),
                TextField(
                  style: const TextStyle(fontSize: 13),
                  onChanged: (value) {
                    setState(() => _query = value.trim().toLowerCase());
                    if (_scroll.hasClients) _scroll.jumpTo(0);
                  },
                  decoration: InputDecoration(
                    hintText: l10n.searchProviders,
                    prefixIcon: const Icon(LucideIcons.search, size: 15),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: providers.isEmpty
                ? Center(
                    child: Text(
                      _query.isEmpty
                          ? l10n.noProviders
                          : l10n.noMatchingProviders,
                    ),
                  )
                : Scrollbar(
                    controller: _scroll,
                    thumbVisibility: true,
                    child: ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
                      itemCount: providers.length,
                      itemBuilder: (context, index) {
                        final item = providers[index];
                        return ListTile(
                          dense: true,
                          visualDensity: VisualDensity.compact,
                          selected: item.id == widget.selectedId,
                          selectedTileColor: Theme.of(context)
                              .colorScheme
                              .primaryContainer,
                          hoverColor: surfaces.hover,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              QingluanRadius.sm,
                            ),
                          ),
                          title: Tooltip(
                            message: item.name,
                            child: Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                          ),
                          horizontalTitleGap: 6,
                          minLeadingWidth: 14,
                          minTileHeight: 34,
                          titleTextStyle: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: surfaces.ink,
                                fontSize: 13,
                                fontWeight: item.id == widget.selectedId
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                          leading: Tooltip(
                            message: !item.enabled
                                ? l10n.resourceDisabled
                                : item.configured
                                ? l10n.providerConfigured
                                : l10n.providerNotConfigured,
                            child: Icon(
                              !item.enabled
                                  ? LucideIcons.circlePause
                                  : item.configured
                                  ? LucideIcons.circleCheck
                                  : LucideIcons.circleDashed,
                              size: 14,
                              color: item.configured && item.enabled
                                  ? surfaces.success
                                  : surfaces.inkMuted,
                            ),
                          ),
                          trailing: Text(
                            '${item.modelCount}',
                            style: TextStyle(
                              fontSize: 12,
                              color: surfaces.inkSecondary,
                            ),
                          ),
                          onTap: widget.onSelect == null
                              ? null
                              : () => widget.onSelect!(item),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
