import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'add_model_dialog.dart';
import 'settings_models.dart';
import 'settings_provider.dart';

/// 模型管理面板：默认模型、默认思考深度、模型启用开关及自定义模型增删。
class ModelsPane extends ConsumerStatefulWidget {
  const ModelsPane({super.key});

  @override
  ConsumerState<ModelsPane> createState() => _ModelsPaneState();
}

class _ModelsPaneState extends ConsumerState<ModelsPane> {
  String? _providerFilter;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final bundle = ref.watch(settingsBundleProvider);
    final notifier = ref.read(settingsBundleProvider.notifier);

    final filteredModels = bundle.models
        .where(
          (m) => _providerFilter == null || m.providerId == _providerFilter,
        )
        .toList(growable: false);

    final defaultModelValue =
        bundle.settings.defaultModelMode == 'fixed' &&
            bundle.settings.defaultModelProvider != null &&
            bundle.settings.defaultModelId != null
        ? '${bundle.settings.defaultModelProvider}::${bundle.settings.defaultModelId}'
        : '__auto__';

    final availableKeys = bundle.availableModels.map((m) => m.key).toSet();
    final defaultModelUnavailable =
        defaultModelValue != '__auto__' &&
        !availableKeys.contains(defaultModelValue);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.settingsModels,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            if (bundle.providers.any((p) => p.isCustom))
              FilledButton.tonalIcon(
                onPressed: () =>
                    showAddCustomModelDialog(context, ref, bundle.providers),
                icon: const Icon(LucideIcons.plus, size: 18),
                label: Text(l10n.addCustomModel),
              ),
          ],
        ),
        const SizedBox(height: 16),
        _ModelDefaultsCard(
          bundle: bundle,
          notifier: notifier,
          defaultModelValue: defaultModelValue,
          defaultModelUnavailable: defaultModelUnavailable,
        ),
        const SizedBox(height: 16),
        _buildFilterBar(l10n, bundle.providers),
        const SizedBox(height: 12),
        if (filteredModels.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                l10n.noMatchingModels,
                style: TextStyle(color: surfaces.inkMuted),
              ),
            ),
          )
        else
          ...filteredModels.map(
            (model) => _ModelRow(notifier: notifier, model: model),
          ),
      ],
    );
  }

  Widget _buildFilterBar(AppLocalizations l10n, List<ProviderItem> providers) {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        ChoiceChip(
          label: Text(l10n.allProviders),
          selected: _providerFilter == null,
          onSelected: (_) => setState(() => _providerFilter = null),
        ),
        ...providers.map(
          (p) => ChoiceChip(
            label: Text(p.name),
            selected: _providerFilter == p.id,
            onSelected: (_) => setState(() => _providerFilter = p.id),
          ),
        ),
      ],
    );
  }
}

class _ModelDefaultsCard extends StatelessWidget {
  const _ModelDefaultsCard({
    required this.bundle,
    required this.notifier,
    required this.defaultModelValue,
    required this.defaultModelUnavailable,
  });

  final SettingsBundle bundle;
  final SettingsBundleNotifier notifier;
  final String defaultModelValue;
  final bool defaultModelUnavailable;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final unavailableModel = defaultModelUnavailable
        ? bundle.models
              .where((model) => model.key == defaultModelValue)
              .firstOrNull
        : null;
    final unavailableLabel = unavailableModel == null
        ? '${bundle.settings.defaultModelProvider} · ${bundle.settings.defaultModelId}'
        : '${unavailableModel.name} (${unavailableModel.providerId})';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaces.subtle,
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        border: Border.all(color: surfaces.border),
      ),
      child: Column(
        children: [
          DropdownButtonFormField<String>(
            initialValue: defaultModelValue,
            decoration: InputDecoration(labelText: l10n.defaultModelLabel),
            items: [
              DropdownMenuItem<String>(
                value: '__auto__',
                child: Text(l10n.defaultModelAuto),
              ),
              if (defaultModelUnavailable)
                DropdownMenuItem<String>(
                  value: defaultModelValue,
                  enabled: false,
                  child: Text(
                    '$unavailableLabel · ${l10n.unavailableModelSuffix}',
                  ),
                ),
              ...bundle.availableModels.map(
                (m) => DropdownMenuItem<String>(
                  value: m.key,
                  child: Text('${m.name} (${m.providerId})'),
                ),
              ),
            ],
            onChanged: (value) {
              if (value == null) return;
              if (value == '__auto__') {
                notifier.updateAppSettings(defaultModel: {'mode': 'auto'});
              } else {
                final sep = value.indexOf('::');
                notifier.updateAppSettings(
                  defaultModel: {
                    'mode': 'fixed',
                    'providerId': value.substring(0, sep),
                    'modelId': value.substring(sep + 2),
                  },
                );
              }
            },
          ),
          if (defaultModelUnavailable) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                l10n.modelUnavailableNotice,
                style: TextStyle(color: surfaces.inkSecondary),
              ),
            ),
          ],
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue:
                allModelThinkingLevels.contains(
                  bundle.settings.defaultThinkingLevel,
                )
                ? bundle.settings.defaultThinkingLevel
                : 'medium',
            decoration: InputDecoration(labelText: l10n.defaultThinkingLabel),
            items: allModelThinkingLevels
                .map(
                  (level) => DropdownMenuItem<String>(
                    value: level,
                    child: Text(thinkingLevelLabel(l10n, level)),
                  ),
                )
                .toList(growable: false),
            onChanged: (value) {
              if (value != null) {
                notifier.updateAppSettings(defaultThinkingLevel: value);
              }
            },
          ),
        ],
      ),
    );
  }
}

class _ModelRow extends StatelessWidget {
  const _ModelRow({required this.notifier, required this.model});

  final SettingsBundleNotifier notifier;
  final ModelItem model;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: surfaces.subtle,
        borderRadius: BorderRadius.circular(QingluanRadius.lg),
        border: Border.all(color: surfaces.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  model.name,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.modelSummaryMeta(
                    model.providerId,
                    model.modelId,
                    model.contextWindow,
                  ),
                  style: TextStyle(fontSize: 12, color: surfaces.inkSecondary),
                ),
              ],
            ),
          ),
          if (model.isCustom)
            IconButton(
              icon: const Icon(LucideIcons.trash2, size: 18),
              onPressed: () =>
                  notifier.deleteCustomModel(model.providerId, model.modelId),
            ),
          Switch(
            value: model.enabled,
            onChanged: (enabled) => notifier.setModelEnabled(
              model.providerId,
              model.modelId,
              enabled,
            ),
          ),
        ],
      ),
    );
  }
}
