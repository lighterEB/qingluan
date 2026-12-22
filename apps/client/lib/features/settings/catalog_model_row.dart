import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'provider_brand_icon.dart';
import 'settings_models.dart';

class CatalogModelRow extends StatelessWidget {
  const CatalogModelRow({
    super.key,
    required this.model,
    required this.provider,
    required this.isDefault,
    required this.onOpen,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
    required this.onCheck,
  });
  final ModelItem model;
  final ProviderItem provider;
  final bool isDefault;
  final VoidCallback? onOpen, onEdit, onDelete, onCheck;
  final ValueChanged<bool>? onToggle;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return InkWell(
      onTap: onOpen,
      hoverColor: context.surfaces.hover,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        constraints: const BoxConstraints(minHeight: 64),
        child: Row(
          children: [
            ProviderBrandIcon(
              providerId: provider.id,
              name: provider.name,
              baseUrl: provider.baseUrl,
              size: 23,
            ),
            const SizedBox(width: 14),
            Expanded(child: _summary(context, l)),
            const SizedBox(width: 12),
            Transform.scale(
              scale: .7,
              child: Switch(value: model.enabled, onChanged: onToggle),
            ),
            PopupMenuButton<VoidCallback>(
              tooltip: l.providerDetailMore,
              icon: const Icon(LucideIcons.ellipsis, size: 18),
              onSelected: (run) => run(),
              itemBuilder: (_) => [
                for (final (label, action) in [
                  (l.modelDetails, onOpen),
                  (l.modelCheck, onCheck),
                  if (model.isCustom) (l.editCustomModel, onEdit),
                  (model.isCustom ? l.delete : l.catalogModelRemove, onDelete),
                ])
                  PopupMenuItem<VoidCallback>(
                    value: action,
                    enabled: action != null,
                    child: Text(label),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _summary(BuildContext context, AppLocalizations l) {
    final surfaces = context.surfaces;
    final caps = [
      if (model.supportsImages) l.providerSupportsImages,
      if (model.reasoning) l.providerSupportsThinking,
    ];
    final info = switch (model) {
      _ when !provider.configured => l.apiKeyNotConfigured,
      _ when !provider.enabled => l.modelProviderDisabled,
      ModelItem(directoryMissing: true) => l.directoryModelMissing,
      ModelItem(enabled: true, available: false) => l.settingsUnavailableModels,
      ModelItem(capabilitySource: 'unconfirmed') =>
        l.capabilitySourceUnconfirmed,
      _ => caps.isEmpty ? l.settingsTextOnly : caps.join(' · '),
    };
    final n = model.contextWindow;
    final limit = n % 1000000 == 0
        ? '${n ~/ 1000000}M'
        : n % 1000 == 0
        ? '${n ~/ 1000}K'
        : '$n';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  model.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${provider.name} · ${model.modelId}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
                ),
              ],
            ),
          ),
          if (isDefault)
            Text(
              l.modelDefaultMark,
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontSize: 11,
              ),
            ),
          const SizedBox(width: 14),
          SizedBox(
            width: 110,
            child: Text(
              info,
              style: TextStyle(fontSize: 12, color: surfaces.inkSecondary),
            ),
          ),
          SizedBox(
            width: 64,
            child: Tooltip(
              message: '$n Token',
              child: Text(
                limit,
                textAlign: TextAlign.end,
                style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
