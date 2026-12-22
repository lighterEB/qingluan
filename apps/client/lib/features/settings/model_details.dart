import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/v4_surface.dart';
import '../../l10n/generated/app_localizations.dart';
import 'add_model_dialog.dart';
import 'model_check_dialog.dart';
import 'provider_brand_icon.dart';
import 'settings_models.dart';
import 'settings_provider.dart';

class ModelDetails extends ConsumerWidget {
  const ModelDetails({
    super.key,
    required this.model,
    required this.provider,
    required this.canEdit,
    required this.onBack,
  });
  final ModelItem model;
  final ProviderItem provider;
  final bool canEdit;
  final VoidCallback onBack;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final levelNames = model.thinkingLevels
        .map((v) => thinkingLevelLabel(l10n, v))
        .join(' · ');
    final unknown = model.capabilitySource == 'unconfirmed';
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onBack,
                icon: const Icon(LucideIcons.arrowLeft, size: 16),
                label: Text(l10n.providerModelList),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                ProviderBrandIcon(
                  providerId: provider.id,
                  name: provider.name,
                  baseUrl: provider.baseUrl,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    model.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                if (model.isCustom)
                  OutlinedButton(
                    onPressed: canEdit
                        ? () => showAddCustomModelDialog(context, ref, [
                            provider,
                          ], editing: model)
                        : null,
                    child: Text(l10n.editCustomModel),
                  ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: canEdit && model.available
                      ? () => showModelCheckDialog(
                          context,
                          ref.read(settingsBundleProvider.notifier),
                          model,
                        )
                      : null,
                  child: Text(l10n.modelCheck),
                ),
              ],
            ),
            if (!model.available)
              Text(
                model.directoryMissing
                    ? l10n.directoryModelMissing
                    : l10n.modelUnavailableNotice,
              ),
            const SizedBox(height: 22),
            V4SectionTitle(text: l10n.modelSpecifications),
            const SizedBox(height: 8),
            V4FlatList(
              children: [
                _value(l10n.modelProviderLabel, provider.name),
                _value(l10n.modelIdLabel, model.modelId),
                _value(l10n.providerApiTypeLabel, model.api),
                _value(l10n.contextWindowLabel, '${model.contextWindow}'),
                _value(l10n.maxTokensLabel, '${model.maxTokens}'),
              ],
            ),
            const SizedBox(height: 20),
            V4SectionTitle(text: l10n.modelCapabilities),
            const SizedBox(height: 8),
            V4FlatList(
              children: [
                _value(
                  l10n.modelCapabilitySource,
                  capabilitySourceLabel(l10n, model),
                ),
                if (!unknown) ...[
                  _value(
                    l10n.providerSupportsImages,
                    model.supportsImages ? l10n.compatYes : l10n.compatNo,
                  ),
                  _value(
                    l10n.providerSupportsThinking,
                    model.reasoning ? levelNames : l10n.compatNo,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Text(
              l10n.modelCheckDescription,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _value(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    child: Row(
      children: [
        SizedBox(width: 155, child: Text(label)),
        Expanded(child: SelectableText(value, textAlign: TextAlign.end)),
      ],
    ),
  );
}
