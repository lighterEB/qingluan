import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'models_pane.dart';
import 'provider_brand_icon.dart';
import 'provider_catalog_meta.dart';
import 'settings_models.dart';

class ProviderDetailPage extends StatelessWidget {
  const ProviderDetailPage({
    super.key,
    required this.provider,
    required this.tab,
    required this.onTabChanged,
    required this.onBack,
    required this.onToggleEnabled,
    required this.onDeleteProvider,
    required this.connected,
    required this.providerInUse,
    required this.connectionPanel,
  });
  final ProviderItem provider;
  final int tab;
  final ValueChanged<int> onTabChanged;
  final VoidCallback? onBack;
  final ValueChanged<bool>? onToggleEnabled;
  final VoidCallback? onDeleteProvider;
  final bool connected;
  final bool providerInUse;
  final Widget connectionPanel;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final status = providerStatus(l, provider);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: onBack == null ? 28 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (tab == 0 || onBack != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: tab == 0 ? () => onTabChanged(1) : onBack,
                icon: const Icon(LucideIcons.arrowLeft, size: 15),
                label: Text(
                  tab == 0 ? l.backToConnection : l.providerBrowseCatalog,
                ),
              ),
            ),
          SizedBox(height: tab == 0 || onBack != null ? 6 : 22),
          Row(
            children: [
              ProviderBrandIcon(
                providerId: provider.id,
                name: provider.name,
                baseUrl: provider.baseUrl,
                size: 34,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      provider.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      status,
                      style: TextStyle(
                        fontSize: 12,
                        color:
                            provider.lastCheck?.ok == true &&
                                provider.enabled &&
                                provider.configured
                            ? surfaces.success
                            : surfaces.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Transform.scale(
                scale: .68,
                child: Switch(
                  value: provider.enabled,
                  onChanged: onToggleEnabled,
                ),
              ),
              if (provider.isCustom)
                PopupMenuButton<String>(
                  tooltip: l.providerDetailMore,
                  icon: const Icon(LucideIcons.ellipsis, size: 17),
                  onSelected: (_) => onDeleteProvider?.call(),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'delete',
                      enabled: onDeleteProvider != null,
                      child: Text(
                        l.deleteProvider,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 16),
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
      ),
    );
  }
}
