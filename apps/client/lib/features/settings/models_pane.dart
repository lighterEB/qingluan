import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'add_model_dialog.dart';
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
    final l10n = AppLocalizations.of(context)!;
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.directoryRefreshNoNewModels)),
        );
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
    final l10n = AppLocalizations.of(context)!;
    final bundle = ref.watch(settingsBundleProvider);
    final notifier = ref.read(settingsBundleProvider.notifier);
    final models = bundle.models
        .where(
          (model) =>
              model.providerId == widget.provider.id &&
              (!_enabledOnly || model.enabled) &&
              (model.name.toLowerCase().contains(_query) ||
                  model.modelId.toLowerCase().contains(_query)),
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
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: widget.provider.isCustom ? 180 : 216,
                    child: TextField(
                      onChanged: (value) =>
                          setState(() => _query = value.trim().toLowerCase()),
                      style: const TextStyle(fontSize: 13),
                      decoration: InputDecoration(
                        hintText: l10n.searchModels,
                        prefixIcon: const Icon(LucideIcons.search, size: 16),
                      ),
                    ),
                  ),
                  FilterChip(
                    showCheckmark: false,
                    label: Text(l10n.enabledModelsOnly),
                    selected: _enabledOnly,
                    onSelected: (value) => setState(() => _enabledOnly = value),
                  ),
                  if (widget.provider.isCustom)
                    OutlinedButton.icon(
                      onPressed: canEdit ? _refreshDirectory : null,
                      icon: const Icon(LucideIcons.refreshCw, size: 16),
                      label: Text(
                        _refreshing
                            ? l10n.directoryRefreshing
                            : l10n.directoryRefresh,
                      ),
                    ),
                  if (widget.provider.isCustom)
                    FilledButton.tonalIcon(
                      onPressed: canEdit
                          ? () => showAddCustomModelDialog(context, ref, [
                              widget.provider,
                            ])
                          : null,
                      icon: const Icon(LucideIcons.plus, size: 16),
                      label: Text(l10n.addCustomModel),
                    ),
                ],
              ),
              if (widget.providerInUse)
                Text(
                  l10n.providerBusyNotice,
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
                    widget.provider.isCustom &&
                            widget.provider.modelCount == 0 &&
                            _query.isEmpty &&
                            !_enabledOnly
                        ? l10n.modelSetupHint
                        : l10n.noMatchingModels,
                    style: TextStyle(color: context.surfaces.inkMuted),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: models.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final model = models[index];
                    return _ModelRow(
                      notifier: notifier,
                      model: model,
                      connected: widget.connected,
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

class _ModelRow extends StatelessWidget {
  const _ModelRow({
    required this.notifier,
    required this.model,
    required this.connected,
    required this.canEdit,
    required this.onEdit,
  });

  final SettingsBundleNotifier notifier;
  final ModelItem model;
  final bool connected;
  final bool canEdit;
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
      builder: (ctx) => QingluanAlertDialog(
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Tooltip(
                        message: model.name,
                        child: Text(
                          model.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      capabilitySourceLabel(l10n, model),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: surfaces.inkSecondary,
                      ),
                    ),
                  ],
                ),
                if (model.directoryMissing)
                  Text(
                    l10n.directoryModelMissing,
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                const SizedBox(height: 2),
                Tooltip(
                  message: model.modelId,
                  child: Text(
                    l10n.modelSummaryMeta(
                      model.providerId,
                      model.modelId,
                      model.contextWindow,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: surfaces.inkSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.modelCheck,
            icon: const Icon(LucideIcons.play, size: 18),
            onPressed: canEdit && model.available
                ? () => showModelCheckDialog(context, notifier, model)
                : null,
          ),
          if (model.isCustom) ...[
            IconButton(
              tooltip: l10n.editCustomModel,
              icon: const Icon(LucideIcons.pencil, size: 18),
              onPressed: canEdit ? onEdit : null,
            ),
            IconButton(
              tooltip: l10n.delete,
              icon: const Icon(LucideIcons.trash2, size: 18),
              onPressed: canEdit ? () => _confirmDelete(context) : null,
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
