import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'add_model_dialog.dart';
import 'catalog_model_row.dart';
import 'model_check_dialog.dart';
import 'provider_dialogs.dart';
import 'settings_models.dart';
import 'settings_provider.dart';

class ProviderModelsPane extends ConsumerStatefulWidget {
  const ProviderModelsPane({
    super.key,
    required this.provider,
    required this.connected,
    required this.providerInUse,
  });
  final ProviderItem provider;
  final bool connected;
  final bool providerInUse;
  @override
  ConsumerState<ProviderModelsPane> createState() => _ProviderModelsPaneState();
}

class _ProviderModelsPaneState extends ConsumerState<ProviderModelsPane> {
  bool _enabledOnly = false;
  String _query = '';
  bool _refreshing = false;
  Future<void> _refreshDirectory() async {
    final l = AppLocalizations.of(context)!;
    setState(() => _refreshing = true);
    try {
      final result = await ref
          .read(settingsBundleProvider.notifier)
          .refreshDirectory(widget.provider.id);
      if (!mounted) return;
      if (result.models.isNotEmpty) {
        await showImportDirectoryModelsDialog(
          context,
          widget.provider.id,
          result,
        );
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.directoryRefreshNoNewModels)));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final bundle = ref.watch(settingsBundleProvider);
    final models = bundle.models
        .where(
          (m) =>
              m.providerId == widget.provider.id &&
              (!_enabledOnly || m.enabled) &&
              (m.name.toLowerCase().contains(_query) ||
                  m.modelId.toLowerCase().contains(_query)),
        )
        .toList(growable: false);
    final canEdit = widget.connected && !widget.providerInUse && !_refreshing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                onChanged: (v) =>
                    setState(() => _query = v.trim().toLowerCase()),
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: l.searchModels,
                  prefixIcon: const Icon(LucideIcons.search, size: 16),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilterChip(
                    label: Text(l.enabledModelsOnly),
                    selected: _enabledOnly,
                    onSelected: (v) => setState(() => _enabledOnly = v),
                  ),
                  if (widget.provider.isCustom) ...[
                    OutlinedButton.icon(
                      onPressed: canEdit ? _refreshDirectory : null,
                      icon: const Icon(LucideIcons.refreshCw, size: 16),
                      label: Text(
                        _refreshing
                            ? l.directoryRefreshing
                            : l.directoryRefresh,
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: canEdit
                          ? () => showAddCustomModelDialog(context, ref, [
                              widget.provider,
                            ])
                          : null,
                      icon: const Icon(LucideIcons.plus, size: 16),
                      label: Text(l.addCustomModel),
                    ),
                  ],
                ],
              ),
              if (widget.providerInUse)
                Text(
                  l.providerBusyNotice,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: models.isEmpty
              ? Center(
                  child: Text(
                    l.noMatchingModels,
                    style: TextStyle(color: context.surfaces.inkMuted),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: models.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final model = models[index];
                    return ModelRow(
                      model: model,
                      notifier: ref.read(settingsBundleProvider.notifier),
                      connected:
                          widget.connected &&
                          widget.provider.enabled &&
                          widget.provider.configured,
                      canAdd: widget.provider.configured && canEdit,
                      canEdit: canEdit,
                      onEdit: () => showAddCustomModelDialog(context, ref, [
                        widget.provider,
                      ], editing: model),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class ModelRow extends StatelessWidget {
  const ModelRow({
    super.key,
    required this.notifier,
    required this.model,
    required this.connected,
    required this.canEdit,
    required this.onEdit,
    this.onOpen,
    this.provider,
    this.canAdd = false,
    this.isDefault = false,
  });
  final SettingsBundleNotifier notifier;
  final ModelItem model;
  final bool connected, canEdit, isDefault, canAdd;
  final VoidCallback onEdit;
  final VoidCallback? onOpen;
  final ProviderItem? provider;
  Future<void> _change(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final l = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => QingluanAlertDialog(
        title: Text(
          model.isCustom
              ? l.deleteCustomModelTitle(model.name)
              : l.catalogModelRemoveTitle(model.name),
        ),
        content: Text(
          model.isCustom ? l.deleteCustomModelDesc : l.catalogModelRemoveHint,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(model.isCustom ? l.delete : l.catalogModelRemove),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await _change(
        context,
        () => model.isCustom
            ? notifier.deleteCustomModel(model.providerId, model.modelId)
            : notifier.setModelManaged(model, false),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    void toggle(bool value) => _change(
      context,
      () => notifier.setModelEnabled(model.providerId, model.modelId, value),
    );
    void check() => showModelCheckDialog(context, notifier, model);
    void remove() => _confirmDelete(context);
    if (provider case final owner?) {
      return CatalogModelRow(
        model: model,
        provider: owner,
        isDefault: isDefault,
        onOpen: onOpen,
        onToggle: connected && owner.enabled && owner.configured
            ? toggle
            : null,
        onEdit: canEdit ? onEdit : null,
        onDelete: canEdit ? remove : null,
        onCheck: canEdit && model.available ? check : null,
      );
    }
    final secondary = TextStyle(
      fontSize: 12,
      color: context.surfaces.inkSecondary,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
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
                Text(capabilitySourceLabel(l, model), style: secondary),
                if (model.directoryMissing)
                  Text(
                    l.directoryModelMissing,
                    style: secondary.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                const SizedBox(height: 2),
                Text(
                  l.modelSummaryMeta(
                    model.providerId,
                    model.modelId,
                    model.contextWindow,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: secondary,
                ),
              ],
            ),
          ),
          if (!model.managed)
            TextButton(
              onPressed: canAdd
                  ? () => _change(
                      context,
                      () => notifier.setModelManaged(model, true),
                    )
                  : null,
              child: Text(l.add),
            )
          else ...[
            IconButton(
              tooltip: l.modelCheck,
              icon: const Icon(LucideIcons.play, size: 18),
              onPressed: canEdit && model.available ? check : null,
            ),
            if (model.isCustom) ...[
              IconButton(
                tooltip: l.editCustomModel,
                icon: const Icon(LucideIcons.pencil, size: 18),
                onPressed: canEdit ? onEdit : null,
              ),
              IconButton(
                tooltip: l.delete,
                icon: const Icon(LucideIcons.trash2, size: 18),
                onPressed: canEdit ? remove : null,
              ),
            ],
            Switch(value: model.enabled, onChanged: connected ? toggle : null),
          ],
        ],
      ),
    );
  }
}
