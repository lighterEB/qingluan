import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'model_defaults_card.dart';
import 'provider_catalog_page.dart';
import 'provider_confirm_dialogs.dart';
import 'provider_detail_page.dart';
import 'provider_detail_panel.dart';
import 'provider_dialogs.dart';
import 'settings_models.dart';
import 'settings_provider.dart';

/// 模型服务商配置面板：目录页按分组展示服务商，进入详情后管理模型与连接配置。
class ProvidersPane extends ConsumerStatefulWidget {
  const ProvidersPane({super.key, this.onUnsavedChanges});

  final ValueChanged<bool>? onUnsavedChanges;

  @override
  ConsumerState<ProvidersPane> createState() => _ProvidersPaneState();
}

class _ProvidersPaneState extends ConsumerState<ProvidersPane> {
  String? _selectedId;
  String? _loadedProviderId;
  int _tab = 0;
  final _nameController = TextEditingController();
  final _baseUrlController = TextEditingController();
  final _apiKeyController = TextEditingController();
  String _selectedApi = providerApiOptions.first;
  String _directoryProtocol = 'openai';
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

  void _loadProviderForm(ProviderItem provider) {
    if (_loadedProviderId == provider.id) return;
    _selectedId = provider.id;
    _loadedProviderId = provider.id;
    _nameController.text = provider.name;
    _baseUrlController.text = provider.baseUrl ?? '';
    _directoryProtocol = provider.effectiveDirectoryProtocol;
    _selectedApi = providerApiOptions.contains(provider.api)
        ? provider.api!
        : providerApiOptions.first;
    _apiKeyController.clear();
    _dirty = false;
    _notifyUnsavedChanges();
  }

  Future<void> _openProvider(ProviderItem provider) async {
    if (_busy) return;
    if (_hasUnsavedChanges && provider.id != _selectedId) {
      final discard = await showDiscardProviderChangesDialog(context);
      if (!discard || !mounted) return;
    }
    setState(() {
      _selectedId = provider.id;
      _loadedProviderId = null;
      _tab = provider.configured ? 0 : 1;
      _feedback = null;
    });
  }

  Future<void> _backToCatalog() async {
    if (_busy) return;
    if (_hasUnsavedChanges) {
      final discard = await showDiscardProviderChangesDialog(context);
      if (!discard || !mounted) return;
    }
    setState(() {
      _selectedId = null;
      _loadedProviderId = null;
      _feedback = null;
      _dirty = false;
      _apiKeyController.clear();
      _notifyUnsavedChanges();
    });
  }

  Future<void> _selectTab(int tab) async {
    if (_busy || tab == _tab) return;
    if (_hasUnsavedChanges) {
      final discard = await showDiscardProviderChangesDialog(context);
      if (!discard || !mounted) return;
      final provider = _currentProvider();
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
      _tab = tab;
      _feedback = null;
    });
  }

  ProviderItem? _currentProvider() {
    final id = _selectedId;
    if (id == null) return null;
    return ref
        .read(settingsBundleProvider)
        .providers
        .where((provider) => provider.id == id)
        .firstOrNull;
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
        _tab = 0;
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
        _tab = 0;
        _apiKeyController.clear();
        _notifyUnsavedChanges();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bundle = ref.watch(settingsBundleProvider);
    final providers = bundle.providers;
    final selected = providers.where((p) => p.id == _selectedId).firstOrNull;
    if (selected != null) _loadProviderForm(selected);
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
    final canMutateProvider = connected && !_busy && !providerInUse;
    return Column(
      children: [
        Expanded(
          child: selected == null
              ? ProviderCatalogPage(
                  providers: providers,
                  onOpen: _busy ? (_) {} : _openProvider,
                  onAdd: connected && !_busy ? _handleAddProvider : null,
                  onToggleEnabled: canMutateProvider
                      ? (provider, enabled) => _runBusy(
                          () => ref
                              .read(settingsBundleProvider.notifier)
                              .updateProvider(
                                provider.id,
                                enabled: enabled,
                              ),
                        )
                      : null,
                  locked: _busy,
                )
              : ProviderDetailPage(
                  provider: selected,
                  providerModels: bundle.models
                      .where((model) => model.providerId == selected.id)
                      .toList(growable: false),
                  tab: _tab,
                  onTabChanged: _busy ? (_) {} : _selectTab,
                  onBack: _backToCatalog,
                  onToggleEnabled: canMutateProvider
                      ? (enabled) => _runBusy(
                          () => ref
                              .read(settingsBundleProvider.notifier)
                              .updateProvider(selected.id, enabled: enabled),
                        )
                      : null,
                  onDeleteProvider: connected && !_busy && !providerInUse
                      ? () => _deleteCustomProvider(selected)
                      : null,
                  connected: connected && !_busy,
                  busy: _busy,
                  providerInUse: providerInUse,
                  connectionPanel: _buildConnection(
                    selected,
                    connected,
                    providerInUse,
                  ),
                ),
        ),
        if (selected == null)
          ModelDefaultsCard(enabled: connected && !_busy && !_hasUnsavedChanges)
        else if (_feedback != null)
          _FeedbackBar(
            message: _feedback!,
            isError: _feedbackIsError,
            onDismiss: () => setState(() => _feedback = null),
          ),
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
        setState(() {});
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

class _FeedbackBar extends StatelessWidget {
  const _FeedbackBar({
    required this.message,
    required this.isError,
    required this.onDismiss,
  });

  final String message;
  final bool isError;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: isError ? scheme.errorContainer : surfaces.successContainer,
        border: Border(top: BorderSide(color: surfaces.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12.5,
                color: isError ? scheme.onErrorContainer : surfaces.success,
              ),
            ),
          ),
          IconButton(
            tooltip: AppLocalizations.of(context)!.close,
            icon: Icon(
              LucideIcons.x,
              size: 16,
              color: isError ? scheme.onErrorContainer : surfaces.success,
            ),
            onPressed: onDismiss,
          ),
        ],
      ),
    );
  }
}
