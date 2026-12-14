import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'settings_models.dart';

class ModelServiceHeader extends StatelessWidget {
  const ModelServiceHeader({
    super.key,
    required this.provider,
    required this.showConnection,
    required this.onToggleEnabled,
    required this.onSelectTab,
  });

  final ProviderItem provider;
  final bool showConnection;
  final ValueChanged<bool>? onToggleEnabled;
  final ValueChanged<bool>? onSelectTab;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      provider.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      l10n.providerSummaryMeta(
                        provider.id,
                        provider.modelCount,
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        color: surfaces.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(value: provider.enabled, onChanged: onToggleEnabled),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(l10n.providerModelList),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(l10n.providerConnectionSettings),
                ),
              ],
              selected: {showConnection},
              onSelectionChanged: onSelectTab == null
                  ? null
                  : (selection) => onSelectTab!(selection.single),
            ),
          ),
          const SizedBox(height: 8),
          const Divider(height: 1),
        ],
      ),
    );
  }
}
