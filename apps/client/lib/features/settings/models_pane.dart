import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'add_model_dialog.dart';
import 'model_filters.dart';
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
  bool _configuredOnly = false;
  bool _enabledOnly = false;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final bundle = ref.watch(settingsBundleProvider);
    final notifier = ref.read(settingsBundleProvider.notifier);
    final connected = ref.watch(runtimeApiProvider) != null;

    final providers = _configuredOnly
        ? bundle.providers.where((provider) => provider.configured).toList()
        : bundle.providers;
    final providerIds = providers.map((provider) => provider.id).toSet();
    final selectedProvider = providerIds.contains(_providerFilter)
        ? _providerFilter
        : null;
    final filteredModels = bundle.models
        .where((model) {
          if (_configuredOnly && !providerIds.contains(model.providerId)) {
            return false;
          }
          return (selectedProvider == null ||
                  model.providerId == selectedProvider) &&
              (!_enabledOnly || model.enabled) &&
              (model.name.toLowerCase().contains(_query) ||
                  model.modelId.toLowerCase().contains(_query));
        })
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
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            if (bundle.providers.any((p) => p.isCustom))
              FilledButton.tonalIcon(
                onPressed: connected
                    ? () => showAddCustomModelDialog(
                        context,
                        ref,
                        bundle.providers,
                      )
                    : null,
                icon: const Icon(LucideIcons.plus, size: 16),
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
        ModelFilters(
          providers: providers,
          selectedProvider: selectedProvider,
          configuredOnly: _configuredOnly,
          enabledOnly: _enabledOnly,
          onSelectProvider: (value) => setState(() => _providerFilter = value),
          onConfiguredOnly: (value) => setState(() {
            _configuredOnly = value;
            if (value &&
                !bundle.providers.any(
                  (p) => p.id == _providerFilter && p.configured,
                )) {
              _providerFilter = null;
            }
          }),
          onEnabledOnly: (value) => setState(() => _enabledOnly = value),
          onQuery: (value) =>
              setState(() => _query = value.trim().toLowerCase()),
        ),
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
            (model) => _ModelRow(
              notifier: notifier,
              model: model,
              connected: connected,
              onEdit: () => showAddCustomModelDialog(
                context,
                ref,
                bundle.providers,
                editing: model,
              ),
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          final dropdownStyle = Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontSize: 13, color: surfaces.ink);
          final modelPicker = DropdownButtonFormField<String>(
            isExpanded: true,
            style: dropdownStyle,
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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ...bundle.availableModels.map(
                (m) => DropdownMenuItem<String>(
                  value: m.key,
                  child: Text(
                    '${m.name} (${m.providerId})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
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
          );
          final thinkingPicker = DropdownButtonFormField<String>(
            isExpanded: true,
            style: dropdownStyle,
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
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (constraints.maxWidth >= 420)
                Row(
                  children: [
                    Expanded(flex: 3, child: modelPicker),
                    const SizedBox(width: 12),
                    Expanded(flex: 2, child: thinkingPicker),
                  ],
                )
              else ...[
                modelPicker,
                const SizedBox(height: 12),
                thinkingPicker,
              ],
              if (defaultModelUnavailable) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.modelUnavailableNotice,
                  style: TextStyle(color: surfaces.inkSecondary),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ModelRow extends StatelessWidget {
  const _ModelRow({
    required this.notifier,
    required this.model,
    required this.connected,
    required this.onEdit,
  });

  final SettingsBundleNotifier notifier;
  final ModelItem model;
  final bool connected;
  final VoidCallback onEdit;

  Future<void> _change(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteCustomModelTitle(model.name)),
        content: Text(l10n.deleteCustomModelDesc),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await _change(
        context,
        () => notifier.deleteCustomModel(model.providerId, model.modelId),
      );
    }
  }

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
          if (model.isCustom) ...[
            IconButton(
              tooltip: l10n.editCustomModel,
              icon: const Icon(LucideIcons.pencil, size: 18),
              onPressed: connected ? onEdit : null,
            ),
            IconButton(
              tooltip: l10n.delete,
              icon: const Icon(LucideIcons.trash2, size: 18),
              onPressed: connected ? () => _confirmDelete(context) : null,
            ),
          ],
          Switch(
            value: model.enabled,
            onChanged: connected
                ? (enabled) => _change(
                    context,
                    () => notifier.setModelEnabled(
                      model.providerId,
                      model.modelId,
                      enabled,
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
