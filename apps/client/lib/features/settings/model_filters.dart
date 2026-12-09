import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/select.dart';
import '../../l10n/generated/app_localizations.dart';
import 'settings_models.dart';

const _allProviders = '';

class ModelFilters extends StatelessWidget {
  const ModelFilters({
    super.key,
    required this.providers,
    required this.selectedProvider,
    required this.configuredOnly,
    required this.enabledOnly,
    required this.onSelectProvider,
    required this.onConfiguredOnly,
    required this.onEnabledOnly,
    required this.onQuery,
  });

  final List<ProviderItem> providers;
  final String? selectedProvider;
  final bool configuredOnly;
  final bool enabledOnly;
  final ValueChanged<String?> onSelectProvider;
  final ValueChanged<bool> onConfiguredOnly;
  final ValueChanged<bool> onEnabledOnly;
  final ValueChanged<String> onQuery;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DropdownMenu<String>(
              key: ValueKey((configuredOnly, selectedProvider)),
              width: 240,
              menuHeight: qingluanSelectMenuHeight,
              trailingIcon: const Icon(LucideIcons.chevronDown, size: 16),
              selectedTrailingIcon: const Icon(LucideIcons.chevronUp, size: 16),
              label: Text(l10n.searchProviders),
              inputDecorationTheme: Theme.of(context)
                  .dropdownMenuTheme
                  .inputDecorationTheme,
              enableFilter: true,
              requestFocusOnTap: true,
              initialSelection: selectedProvider ?? _allProviders,
              filterCallback: (items, query) {
                final term = query.trim().toLowerCase();
                return items
                    .where(
                      (item) =>
                          item.label.toLowerCase().contains(term) ||
                          item.value.toLowerCase().contains(term),
                    )
                    .toList(growable: false);
              },
              onSelected: (value) =>
                  onSelectProvider(value == _allProviders ? null : value),
              dropdownMenuEntries: [
                DropdownMenuEntry(
                  value: _allProviders,
                  label: l10n.allProviders,
                ),
                for (final provider in providers)
                  DropdownMenuEntry(value: provider.id, label: provider.name),
              ],
            ),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: false, label: Text(l10n.allFilterItems)),
                ButtonSegment(
                  value: true,
                  label: Text(l10n.providerConfigured),
                ),
              ],
              selected: {configuredOnly},
              onSelectionChanged: (value) => onConfiguredOnly(value.single),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 240,
              child: TextField(
                onChanged: onQuery,
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: l10n.searchModels,
                  prefixIcon: const Icon(LucideIcons.search, size: 15),
                ),
              ),
            ),
            FilterChip(
              label: Text(l10n.enabledModelsOnly),
              selected: enabledOnly,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
              onSelected: onEnabledOnly,
            ),
          ],
        ),
      ],
    );
  }
}
