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
import 'provider_brand_icon.dart';
import 'settings_models.dart';
import 'settings_provider.dart';

enum _Status { all, enabled, disabled, unavailable }

class ModelCatalogPane extends ConsumerStatefulWidget {
  const ModelCatalogPane({
    super.key,
    this.initialOwner,
    this.initialModel,
    required this.onProviders,
  });
  final String? initialOwner;
  final String? initialModel;
  final VoidCallback onProviders;
  @override
  ConsumerState<ModelCatalogPane> createState() => _ModelCatalogPaneState();
}

class _ModelCatalogPaneState extends ConsumerState<ModelCatalogPane> {
  late String? _owner = widget.initialOwner;
  late String? _selectedKey = widget.initialModel;
  final _search = TextEditingController();
  _Status _filter = _Status.all;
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
    final providers = {for (final p in bundle.providers) p.id: p};
    final busy = ref
        .watch(sessionsProvider)
        .sessions
        .where((s) => s.status.isBusy)
        .map((s) => s.modelProvider)
        .toSet();
    final selected = bundle.models
        .where((m) => m.key == _selectedKey)
        .firstOrNull;
    final owner = providers[selected?.providerId];
    if (selected != null && owner != null) {
      return ModelDetails(
        model: selected,
        provider: owner,
        canEdit: connected && !busy.contains(owner.id),
        onBack: () => setState(() => _selectedKey = null),
      );
    }
    final query = _search.text.trim().toLowerCase();
    final filter = providers[_owner]?.id;
    final matches = bundle.models
        .where((m) {
          if (filter != null && filter != m.providerId) return false;
          if (query.isNotEmpty &&
              ![
                m.name,
                m.modelId,
                m.providerId,
                providers[m.providerId]?.name ?? '',
              ].any((s) => s.toLowerCase().contains(query))) {
            return false;
          }
          return switch (_filter) {
            _Status.all => true,
            _Status.enabled => m.enabled,
            _Status.disabled => !m.enabled,
            _Status.unavailable => !m.available,
          };
        })
        .toList(growable: false);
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
                  OutlinedButton(
                    onPressed: widget.onProviders,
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
                    ? Center(child: Text(l.noMatchingModels))
                    : _list(
                        bundle.settings,
                        matches,
                        providers,
                        busy,
                        connected,
                      ),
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
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: matches.length,
          separatorBuilder: (_, _) =>
              Divider(height: 1, color: context.surfaces.border),
          itemBuilder: (context, index) {
            final model = matches[index];
            final provider = providers[model.providerId];
            return Row(
              children: [
                ProviderBrandIcon(
                  providerId: model.providerId,
                  name: provider?.name ?? model.providerId,
                  baseUrl: provider?.baseUrl,
                  size: 23,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: ModelRow(
                    key: ValueKey(model.key),
                    model: model,
                    providerName: provider?.name ?? model.providerId,
                    isDefault:
                        settings.defaultModelMode == 'fixed' &&
                        settings.defaultModelProvider == model.providerId &&
                        settings.defaultModelId == model.modelId,
                    onOpen: provider == null
                        ? null
                        : () => setState(() => _selectedKey = model.key),
                    notifier: ref.read(settingsBundleProvider.notifier),
                    connected: connected,
                    canEdit:
                        connected &&
                        !busy.contains(model.providerId) &&
                        provider != null,
                    onEdit: () {
                      if (provider != null) {
                        showAddCustomModelDialog(context, ref, [
                          provider,
                        ], editing: model);
                      }
                    },
                  ),
                ),
              ],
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
