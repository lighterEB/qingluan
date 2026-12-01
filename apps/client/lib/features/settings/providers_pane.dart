import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'provider_detail_panel.dart';
import 'provider_dialogs.dart';
import 'settings_models.dart';
import 'settings_provider.dart';

/// 模型服务商配置面板：左列表右详情，支持内置开关、兼容服务商增删改、API Key 与连接检查。
class ProvidersPane extends ConsumerStatefulWidget {
  const ProvidersPane({super.key});

  @override
  ConsumerState<ProvidersPane> createState() => _ProvidersPaneState();
}

class _ProvidersPaneState extends ConsumerState<ProvidersPane> {
  String? _selectedId;
  String? _loadedProviderId;
  final _nameController = TextEditingController();
  final _baseUrlController = TextEditingController();
  final _apiKeyController = TextEditingController();
  String _selectedApi = providerApiOptions.first;
  bool _dirty = false;
  bool _busy = false;
  String? _feedback;
  bool _feedbackIsError = false;

  @override
  void dispose() {
    _nameController.dispose();
    _baseUrlController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  void _syncSelection(List<ProviderItem> providers) {
    if (providers.isEmpty) {
      _selectedId = null;
      _loadedProviderId = null;
      return;
    }
    final targetId =
        (_selectedId != null && providers.any((p) => p.id == _selectedId))
        ? _selectedId!
        : providers.first.id;
    final selected = providers.firstWhere((p) => p.id == targetId);
    if (_loadedProviderId != selected.id) {
      _selectedId = selected.id;
      _loadedProviderId = selected.id;
      _nameController.text = selected.name;
      _baseUrlController.text = selected.baseUrl ?? '';
      _selectedApi = providerApiOptions.contains(selected.api)
          ? selected.api!
          : providerApiOptions.first;
      _apiKeyController.clear();
      _dirty = false;
    }
  }

  Future<void> _selectProvider(ProviderItem next) async {
    if (_selectedId == next.id) return;
    if (_dirty) {
      final discard = await showDiscardProviderChangesDialog(context);
      if (!discard || !mounted) return;
    }
    setState(() {
      _selectedId = next.id;
      _loadedProviderId = null;
      _feedback = null;
    });
  }

  Future<void> _handleAddProvider() async {
    final addedId = await showAddCustomProviderDialog(context, ref);
    if (addedId != null && mounted) {
      setState(() {
        _selectedId = addedId;
        _loadedProviderId = null;
        _feedback = null;
      });
    }
  }

  Future<void> _runBusy(
    Future<void> Function() action, {
    String? successMessage,
    VoidCallback? onDone,
  }) async {
    setState(() {
      _busy = true;
      _feedback = null;
    });
    try {
      await action();
      if (mounted) {
        onDone?.call();
        setState(() {
          _busy = false;
          if (successMessage != null) {
            _feedback = successMessage;
            _feedbackIsError = false;
          }
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _feedback = '$error';
          _feedbackIsError = true;
        });
      }
    }
  }

  Future<void> _checkConnection(ProviderItem provider) async {
    setState(() {
      _busy = true;
      _feedback = null;
    });
    try {
      final result = await ref
          .read(settingsBundleProvider.notifier)
          .checkConnection(provider.id);
      if (mounted) {
        setState(() {
          _busy = false;
          _feedback = '${result.message} (${result.latencyMs}ms)';
          _feedbackIsError = !result.ok;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _feedback = '$error';
          _feedbackIsError = true;
        });
      }
    }
  }

  Future<void> _deleteCustomProvider(ProviderItem provider) async {
    final confirmed = await showDeleteProviderDialog(context, provider);
    if (!confirmed || !mounted) return;
    await _runBusy(
      () =>
          ref.read(settingsBundleProvider.notifier).deleteProvider(provider.id),
      onDone: () {
        _selectedId = null;
        _loadedProviderId = null;
        _dirty = false;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final providers = ref.watch(
      settingsBundleProvider.select((b) => b.providers),
    );
    _syncSelection(providers);

    final selected = providers
        .where((p) => p.id == _selectedId)
        .cast<ProviderItem?>()
        .firstWhere((p) => p != null, orElse: () => null);
    final connected = ref.watch(
      runtimeControllerProvider.select((state) => state.isConnected),
    );
    final providerInUse =
        selected != null &&
        ref.watch(
          sessionsProvider.select(
            (state) => state.sessions.any(
              (session) =>
                  session.modelProvider == selected.id && session.status.isBusy,
            ),
          ),
        );

    return Row(
      children: [
        _buildProviderList(
          l10n,
          surfaces,
          providers,
          canAdd: connected && !_busy,
        ),
        Expanded(
          child: selected == null
              ? Center(child: Text(l10n.noProviders))
              : ProviderDetailPanel(
                  provider: selected,
                  nameController: _nameController,
                  baseUrlController: _baseUrlController,
                  apiKeyController: _apiKeyController,
                  selectedApi: _selectedApi,
                  dirty: _dirty,
                  busy: _busy || !connected,
                  providerInUse: providerInUse,
                  feedback: _feedback,
                  feedbackIsError: _feedbackIsError,
                  onToggleEnabled: (enabled) => _runBusy(
                    () => ref
                        .read(settingsBundleProvider.notifier)
                        .updateProvider(selected.id, enabled: enabled),
                  ),
                  onNameChanged: () => setState(() => _dirty = true),
                  onBaseUrlChanged: () => setState(() => _dirty = true),
                  onApiChanged: (api) => setState(() {
                    _selectedApi = api;
                    _dirty = true;
                  }),
                  onSaveCustom: () => _runBusy(
                    () => ref
                        .read(settingsBundleProvider.notifier)
                        .updateProvider(
                          selected.id,
                          name: _nameController.text.trim(),
                          apiType: _selectedApi,
                          baseUrl: _baseUrlController.text.trim(),
                        ),
                    successMessage: l10n.providerSettingsSaved,
                    onDone: () => _dirty = false,
                  ),
                  onSaveApiKey: () {
                    final key = _apiKeyController.text.trim();
                    if (key.isEmpty) return;
                    _runBusy(
                      () => ref
                          .read(settingsBundleProvider.notifier)
                          .setApiKey(selected.id, key),
                      successMessage: l10n.providerApiKeySaved,
                      onDone: _apiKeyController.clear,
                    );
                  },
                  onRemoveApiKey: () => _runBusy(
                    () => ref
                        .read(settingsBundleProvider.notifier)
                        .removeApiKey(selected.id),
                    successMessage: l10n.providerApiKeyRemoved,
                  ),
                  onCheckConnection: () => _checkConnection(selected),
                  onDeleteProvider: () => _deleteCustomProvider(selected),
                ),
        ),
      ],
    );
  }

  Widget _buildProviderList(
    AppLocalizations l10n,
    QingluanSurfaceColors surfaces,
    List<ProviderItem> providers, {
    required bool canAdd,
  }) {
    return Container(
      width: 248,
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: surfaces.border)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: canAdd ? _handleAddProvider : null,
                icon: const Icon(LucideIcons.plus, size: 18),
                label: Text(l10n.addCustomProvider),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              itemCount: providers.length,
              itemBuilder: (context, index) {
                final item = providers[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: ListTile(
                    selected: item.id == _selectedId,
                    selectedTileColor: surfaces.selected,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(QingluanRadius.lg),
                    ),
                    title: Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      item.configured
                          ? l10n.providerConfigured
                          : l10n.providerNotConfigured,
                      style: TextStyle(
                        fontSize: 12,
                        color: item.configured
                            ? surfaces.success
                            : surfaces.inkMuted,
                      ),
                    ),
                    trailing: item.enabled
                        ? null
                        : Icon(
                            LucideIcons.circlePause,
                            size: 16,
                            color: surfaces.inkMuted,
                          ),
                    onTap: () => _selectProvider(item),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
