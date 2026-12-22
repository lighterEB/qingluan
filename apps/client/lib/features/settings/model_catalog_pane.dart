import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/select.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'add_model_dialog.dart';
import 'model_defaults_card.dart';
import 'model_details.dart';
import 'models_pane.dart';
import 'builtin_model_picker.dart';
import 'settings_models.dart';
import 'settings_provider.dart';

enum _Status { all, enabled, disabled, unavailable }

class ModelCatalogFilters {
  const ModelCatalogFilters._(this._owner, this._query, this._status);
  final String? _owner;
  final String _query;
  final _Status _status;
}

class ModelCatalogPane extends ConsumerStatefulWidget {
  const ModelCatalogPane({
    super.key,
    this.initialOwner,
    this.initialModel,
    this.initialFilters,
    this.onBackToProvider,
    required this.onProviders,
  });
  final String? initialOwner;
  final String? initialModel;
  final ModelCatalogFilters? initialFilters;
  final ValueChanged<ModelCatalogFilters> onProviders;
  final VoidCallback? onBackToProvider;
  @override
  ConsumerState<ModelCatalogPane> createState() => _ModelCatalogPaneState();
}

class _ModelCatalogPaneState extends ConsumerState<ModelCatalogPane> {
  late String? _owner = widget.initialFilters?._owner ?? widget.initialOwner;
  late String? _selectedKey = widget.initialModel;
  late final _search = TextEditingController(
    text: widget.initialFilters?._query,
  );
  late _Status _filter = widget.initialFilters?._status ?? _Status.all;

  void _manageProviders() =>
      widget.onProviders(ModelCatalogFilters._(_owner, _search.text, _filter));

  Widget _backToProvider(AppLocalizations l) => TextButton.icon(
    onPressed: widget.onBackToProvider,
    icon: const Icon(LucideIcons.arrowLeft, size: 16),
    label: Text(l.backToProvider),
  );

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final bundle = ref.watch(settingsBundleProvider);
    final connected = ref.watch(
      runtimeControllerProvider.select((s) => s.isConnected),
    );
    final managed = bundle.models.where((m) => m.managed);
    final owners = managed.map((m) => m.providerId).toSet();
    final providers = {
      for (final p in bundle.providers)
        if (p.configured || owners.contains(p.id)) p.id: p,
    };
    final models = managed.where((m) => providers.containsKey(m.providerId));
    final canAdd = bundle.models.any(
      (m) => !m.managed && providers[m.providerId]?.configured == true,
    );
    if (models.isEmpty) {
      final configure = providers.isEmpty;
      final message = !connected
          ? l.connDisconnected
          : canAdd
          ? l.noManagedModels
          : configure
          ? l.modelCatalogNoProviders
          : l.modelCatalogEmpty;
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message),
            if (widget.onBackToProvider != null) _backToProvider(l),
            if (canAdd && connected)
              TextButton(onPressed: _addModels, child: Text(l.addCatalogModel))
            else if (connected && widget.onBackToProvider == null)
              TextButton(
                onPressed: _manageProviders,
                child: Text(
                  configure ? l.configureProviders : l.manageProviders,
                ),
              ),
          ],
        ),
      );
    }
    final busy = ref
        .watch(sessionsProvider)
        .sessions
        .where((s) => s.status.isBusy)
        .map((s) => s.modelProvider)
        .toSet();
    final selected = _selectedKey == null
        ? null
        : models.where((m) => m.key == _selectedKey).firstOrNull;
    final owner = providers[selected?.providerId];
    if (selected != null && owner != null) {
      return ModelDetails(
        model: selected,
        provider: owner,
        canEdit: connected && !busy.contains(owner.id),
        onBack: () => setState(() => _selectedKey = null),
      );
    }
    return _catalog(
      bundle.settings,
      models,
      providers,
      busy,
      connected,
      canAdd,
    );
  }

  Future<void> _addModels() async {
    final added = await showDialog<bool>(
      context: context,
      builder: (_) => BuiltinModelPicker(initialOwner: _owner),
    );
    if (mounted && added == true) _clearFilters();
  }

  Widget _empty(String message, String label, VoidCallback action) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message),
        TextButton(onPressed: action, child: Text(label)),
      ],
    ),
  );

  void _clearFilters() => setState(() {
    _search.clear();
    _owner = null;
    _filter = _Status.all;
  });

  List<ModelItem> _matches(
    Iterable<ModelItem> models,
    Map<String, ProviderItem> providers,
    String? filter,
  ) {
    final query = _search.text.trim().toLowerCase();
    return models
        .where((m) {
          if (filter != null && filter != m.providerId) return false;
          final provider = providers[m.providerId]!;
          if (query.isNotEmpty &&
              ![
                m.name,
                m.modelId,
                m.providerId,
                provider.name,
              ].any((s) => s.toLowerCase().contains(query))) {
            return false;
          }
          return switch (_filter) {
            _Status.all => true,
            _Status.enabled => provider.enabled && m.enabled,
            _Status.disabled => !m.enabled && provider.enabled,
            _Status.unavailable =>
              !provider.configured ||
                  !provider.enabled ||
                  m.directoryMissing ||
                  (m.enabled && !m.available),
          };
        })
        .toList(growable: false);
  }

  Widget _catalog(
    RuntimeSettingsData settings,
    Iterable<ModelItem> models,
    Map<String, ProviderItem> providers,
    Set<String?> busy,
    bool connected,
    bool canAdd,
  ) {
    final l = AppLocalizations.of(context)!;
    final filter = providers[_owner]?.id;
    final matches = _matches(models, providers, filter);
    final compact = MediaQuery.sizeOf(context).width < 1080;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980),
        child: Padding(
          padding: compact
              ? const EdgeInsets.fromLTRB(20, 16, 20, 12)
              : const EdgeInsets.fromLTRB(32, 26, 32, 20),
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
                          l.settingsModels,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l.modelPageDescription,
                          style: TextStyle(
                            fontSize: 13,
                            color: context.surfaces.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (canAdd) ...[
                    FilledButton.icon(
                      onPressed: connected ? _addModels : null,
                      icon: const Icon(LucideIcons.plus, size: 16),
                      label: Text(l.addCatalogModel),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (widget.onBackToProvider != null)
                    _backToProvider(l)
                  else
                    OutlinedButton(
                      onPressed: _manageProviders,
                      child: Text(l.manageProviders),
                    ),
                ],
              ),
              SizedBox(height: compact ? 24 : 36),
              ModelDefaultsCard(enabled: connected),
              Text(
                l.settingsModelList,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 12),
              _filters(l, providers.values, filter),
              const SizedBox(height: 14),
              Expanded(
                child: matches.isEmpty
                    ? _empty(
                        l.noMatchingModels,
                        l.modelCatalogClearFilters,
                        _clearFilters,
                      )
                    : _list(settings, matches, providers, busy, connected),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _list(
    RuntimeSettingsData settings,
    List<ModelItem> matches,
    Map<String, ProviderItem> providers,
    Set<String?> busy,
    bool connected,
  ) {
    return Align(
      alignment: Alignment.topCenter,
      child: Material(
        color: context.surfaces.subtle,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(QingluanRadius.xl),
          side: BorderSide(color: context.surfaces.border),
        ),
        child: ListView.separated(
          key: const PageStorageKey('global-models'),
          shrinkWrap: matches.length < 10,
          padding: EdgeInsets.zero,
          itemCount: matches.length,
          separatorBuilder: (_, _) => Divider(
            height: 1,
            indent: 16,
            endIndent: 16,
            color: context.surfaces.border,
          ),
          itemBuilder: (context, index) {
            final model = matches[index];
            final provider = providers[model.providerId]!;
            return ModelRow(
              key: ValueKey(model.key),
              model: model,
              provider: provider,
              isDefault:
                  settings.defaultModelMode == 'fixed' &&
                  settings.defaultModelProvider == model.providerId &&
                  settings.defaultModelId == model.modelId,
              onOpen: () => setState(() => _selectedKey = model.key),
              notifier: ref.read(settingsBundleProvider.notifier),
              connected: connected,
              canEdit: connected && !busy.contains(model.providerId),
              onEdit: () => showAddCustomModelDialog(context, ref, [
                provider,
              ], editing: model),
            );
          },
        ),
      ),
    );
  }

  Widget _filters(
    AppLocalizations l,
    Iterable<ProviderItem> providers,
    String? owner,
  ) => Row(
    children: [
      Expanded(
        child: TextField(
          controller: _search,
          decoration: InputDecoration(
            hintText: l.settingsModelSearch,
            prefixIcon: const Icon(LucideIcons.search, size: 16),
          ),
          onChanged: (_) => setState(() {}),
        ),
      ),
      const SizedBox(width: 8),
      SizedBox(
        width: 154,
        child: QingluanSelect<String?>(
          value: owner,
          options: [
            QingluanSelectOption(value: null, label: l.settingsAllProviders),
            for (final p in providers)
              QingluanSelectOption(value: p.id, label: p.name),
          ],
          onChanged: (value) => setState(() => _owner = value),
        ),
      ),
      const SizedBox(width: 8),
      SizedBox(
        width: 128,
        child: QingluanSelect<_Status>(
          value: _filter,
          options: [
            QingluanSelectOption(
              value: _Status.all,
              label: l.settingsAllModels,
            ),
            QingluanSelectOption(
              value: _Status.enabled,
              label: l.enabledModelsOnly,
            ),
            QingluanSelectOption(
              value: _Status.disabled,
              label: l.settingsDisabledModels,
            ),
            QingluanSelectOption(
              value: _Status.unavailable,
              label: l.settingsUnavailableModels,
            ),
          ],
          onChanged: (value) => setState(() => _filter = value),
        ),
      ),
    ],
  );
}
