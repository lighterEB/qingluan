import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'provider_detail_panel.dart';
import 'provider_dialogs.dart';
import 'provider_navigation.dart';
import 'settings_models.dart';
import 'settings_provider.dart';

/// 模型服务商配置面板：左列表右详情，支持内置开关、兼容服务商增删改、API Key 与连接检查。
class ProvidersPane extends ConsumerStatefulWidget {
  const ProvidersPane({super.key, this.onUnsavedChanges});

  final ValueChanged<bool>? onUnsavedChanges;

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

  bool get _hasUnsavedChanges => _dirty || _apiKeyController.text.isNotEmpty;

  void _notifyUnsavedChanges() =>
      widget.onUnsavedChanges?.call(_hasUnsavedChanges);

  void _markEdited() {
    setState(() => _dirty = true);
    _notifyUnsavedChanges();
  }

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
      _apiKeyController.clear();
      _dirty = false;
      _notifyUnsavedChanges();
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
      _notifyUnsavedChanges();
    }
  }

  Future<void> _selectProvider(ProviderItem next) async {
    if (_selectedId == next.id) return;
    if (_hasUnsavedChanges) {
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
    if (_hasUnsavedChanges) {
      final discard = await showDiscardProviderChangesDialog(context);
      if (!discard || !mounted) return;
    }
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
    final source = ref.watch(settingsBundleProvider.select((b) => b.providers));
    final providers = [
      ...source.where((provider) => provider.configured),
      ...source.where((provider) => !provider.configured),
    ];
    _syncSelection(providers);

    final selected = providers.where((p) => p.id == _selectedId).firstOrNull;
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
        ProviderNavigation(
          providers: providers,
          selectedId: _selectedId,
          onSelect: _selectProvider,
          onAdd: connected && !_busy ? _handleAddProvider : null,
        ),
        Expanded(
          child: selected == null
              ? Center(child: Text(l10n.noProviders))
              : Align(
                  alignment: Alignment.topLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: settingsContentMaxWidth,
                    ),
                    child: ProviderDetailPanel(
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
                      onNameChanged: _markEdited,
                      onBaseUrlChanged: _markEdited,
                      onApiKeyChanged: _notifyUnsavedChanges,
                      onApiChanged: (api) {
                        _selectedApi = api;
                        _markEdited();
                      },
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
                        onDone: () {
                          _dirty = false;
                          _notifyUnsavedChanges();
                        },
                      ),
                      onSaveApiKey: () {
                        final key = _apiKeyController.text.trim();
                        if (key.isEmpty) return;
                        _runBusy(
                          () => ref
                              .read(settingsBundleProvider.notifier)
                              .setApiKey(selected.id, key),
                          successMessage: l10n.providerApiKeySaved,
                          onDone: () {
                            _apiKeyController.clear();
                            _notifyUnsavedChanges();
                          },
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
                ),
        ),
      ],
    );
  }
}
