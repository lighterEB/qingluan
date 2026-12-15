import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'model_defaults_card.dart';
import 'model_service_header.dart';
import 'models_pane.dart';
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
  String _directoryProtocol = 'openai';
  bool _dirty = false;
  bool _showConnection = false;
  bool _busy = false;
  String? _feedback;
  bool _feedbackIsError = false;

  bool get _hasUnsavedChanges => _dirty || _apiKeyController.text.isNotEmpty;

  void _notifyUnsavedChanges() =>
      widget.onUnsavedChanges?.call(_hasUnsavedChanges);

  void _markEdited() {
    setState(() {
      _dirty = true;
      _feedback = null;
    });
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
      _showConnection = !selected.configured;
      _selectedId = selected.id;
      _loadedProviderId = selected.id;
      _nameController.text = selected.name;
      _baseUrlController.text = selected.baseUrl ?? '';
      _directoryProtocol = selected.effectiveDirectoryProtocol;
      _selectedApi = providerApiOptions.contains(selected.api)
          ? selected.api!
          : providerApiOptions.first;
      _apiKeyController.clear();
      _dirty = false;
      _notifyUnsavedChanges();
    }
  }

  Future<void> _selectProvider(ProviderItem next) async {
    if (_busy || _selectedId == next.id) return;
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

  Future<void> _selectTab(bool connection) async {
    if (_busy || connection == _showConnection) return;
    if (_hasUnsavedChanges) {
      final discard = await showDiscardProviderChangesDialog(context);
      if (!discard || !mounted) return;
      final provider = ref
          .read(settingsBundleProvider)
          .providers
          .where((p) => p.id == _selectedId)
          .firstOrNull;
      if (provider != null) {
        _nameController.text = provider.name;
        _baseUrlController.text = provider.baseUrl ?? '';
        _directoryProtocol = provider.effectiveDirectoryProtocol;
        _selectedApi = providerApiOptions.contains(provider.api)
            ? provider.api!
            : providerApiOptions.first;
      }
      _apiKeyController.clear();
      _dirty = false;
      _notifyUnsavedChanges();
    }
    setState(() {
      _showConnection = connection;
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
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              ProviderNavigation(
                providers: providers,
                selectedId: _selectedId,
                onSelect: _busy ? null : _selectProvider,
                onAdd: connected && !_busy ? _handleAddProvider : null,
              ),
              Expanded(
                child: selected == null
                    ? Center(child: Text(l10n.noProviders))
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ModelServiceHeader(
                            provider: selected,
                            showConnection: _showConnection,
                            onToggleEnabled:
                                connected && !_busy && !providerInUse
                                ? (enabled) => _runBusy(
                                    () => ref
                                        .read(settingsBundleProvider.notifier)
                                        .updateProvider(
                                          selected.id,
                                          enabled: enabled,
                                        ),
                                  )
                                : null,
                            onSelectTab: _busy ? null : _selectTab,
                          ),
                          Expanded(
                            child: _showConnection
                                ? _buildConnection(
                                    selected,
                                    connected,
                                    providerInUse,
                                  )
                                : ProviderModelsPane(
                                    key: ValueKey(selected.id),
                                    provider: selected,
                                    connected: connected && !_busy,
                                    providerInUse: providerInUse,
                                  ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
        ModelDefaultsCard(enabled: connected && !_busy && !_hasUnsavedChanges),
      ],
    );
  }

  Widget _buildConnection(
    ProviderItem selected,
    bool connected,
    bool providerInUse,
  ) {
    final l10n = AppLocalizations.of(context)!;
    return ProviderDetailPanel(
      provider: selected,
      nameController: _nameController,
      baseUrlController: _baseUrlController,
      apiKeyController: _apiKeyController,
      selectedApi: _selectedApi,
      directoryProtocol: _directoryProtocol,
      onDirectoryProtocolChanged: (value) {
        _directoryProtocol = value;
        _markEdited();
      },
      dirty: _dirty,
      busy: _busy || !connected,
      providerInUse: providerInUse,
      feedback: _feedback,
      feedbackIsError: _feedbackIsError,
      onNameChanged: _markEdited,
      onBaseUrlChanged: _markEdited,
      onApiKeyChanged: () {
        setState(() => _feedback = null);
        _notifyUnsavedChanges();
      },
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
              directoryProtocol: _directoryProtocol,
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
        () =>
            ref.read(settingsBundleProvider.notifier).removeApiKey(selected.id),
        successMessage: l10n.providerApiKeyRemoved,
      ),
      onCheckConnection: () => _checkConnection(selected),
      onDeleteProvider: () => _deleteCustomProvider(selected),
    );
  }
}
