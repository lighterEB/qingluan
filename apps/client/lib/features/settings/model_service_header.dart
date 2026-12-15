import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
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
    final tabs = SegmentedButton<bool>(
      style: SegmentedButton.styleFrom(
        minimumSize: const Size(0, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(QingluanRadius.sm),
        ),
        side: BorderSide(color: surfaces.borderStrong),
        selectedBackgroundColor: Theme.of(context).colorScheme.primaryContainer,
        selectedForegroundColor: Theme.of(context).colorScheme.primary,
      ),
      showSelectedIcon: false,
      segments: [
        ButtonSegment(value: false, label: Text(l10n.providerModelList)),
        ButtonSegment(
          value: true,
          label: Text(l10n.providerConnectionSettings),
        ),
      ],
      selected: {showConnection},
      onSelectionChanged: onSelectTab == null
          ? null
          : (selection) => onSelectTab!(selection.single),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: surfaces.border)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final inline =
              constraints.maxWidth >=
              MediaQuery.textScalerOf(context).scale(450);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Tooltip(
                          message: provider.name,
                          child: Text(
                            provider.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        Text(
                          l10n.providerSummaryMeta(
                            provider.id,
                            provider.modelCount,
                          ),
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
                  if (inline) ...[
                    const SizedBox(width: 12),
                    tabs,
                    const SizedBox(width: 12),
                  ],
                  Switch(value: provider.enabled, onChanged: onToggleEnabled),
                ],
              ),
              if (!inline) ...[const SizedBox(height: 8), tabs],
            ],
          );
        },
      ),
    );
  }
}
