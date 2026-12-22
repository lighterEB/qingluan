import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'provider_catalog_page.dart';
import 'provider_confirm_dialogs.dart';
import 'provider_detail_page.dart';
import 'provider_detail_panel.dart';
import 'provider_dialogs.dart';
import 'settings_models.dart';
import 'settings_provider.dart';

// 跨页只保留浏览位置，不能把密钥和未保存的表单带回详情。
typedef ProviderLocation = ({String id, String query});

class ProvidersPane extends ConsumerStatefulWidget {
  const ProvidersPane({
    super.key,
    this.onUnsavedChanges,
    this.onModels,
    this.initialLocation,
    this.onBackToModels,
  });
  final ValueChanged<ProviderLocation>? onModels;
  final ProviderLocation? initialLocation;
  final VoidCallback? onBackToModels;

  final ValueChanged<bool>? onUnsavedChanges;

  @override
  ConsumerState<ProvidersPane> createState() => _ProvidersPaneState();
}

class _ProvidersPaneState extends ConsumerState<ProvidersPane> {
  late String? _selectedId = widget.initialLocation?.id;
  late final _catalogSearch = TextEditingController(
    text: widget.initialLocation?.query,
  );
  String? _loadedProviderId;
  int _tab = 1;
  late bool _showDetail = widget.initialLocation != null;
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
    _showDetail = true;
    setState(() => _dirty = true);
    _notifyUnsavedChanges();
  }

  @override
  void dispose() {
    _catalogSearch.dispose();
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
    if (provider.id == _selectedId) {
      setState(() => _showDetail = true);
      return;
    }
    if (_hasUnsavedChanges) {
      final discard = await showDiscardProviderChangesDialog(context);
      if (!discard || !mounted) return;
    }
    setState(() {
      _selectedId = provider.id;
      _loadedProviderId = null;
      _showDetail = true;
      _tab = 1;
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
      _tab = 1;
      _showDetail = false;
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
      _loadedProviderId = null;
      _dirty = false;
      _apiKeyController.clear();
      _notifyUnsavedChanges();
    }
    setState(() {
      _showDetail = true;
      _tab = tab;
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
        _showDetail = true;
        _tab = 1;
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
        _showDetail = false;
        _tab = 1;
        _apiKeyController.clear();
        _notifyUnsavedChanges();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bundle = ref.watch(settingsBundleProvider);
    final providers = bundle.providers;
    final wide = MediaQuery.sizeOf(context).width >= 1080;
    final selected =
        providers.where((p) => p.id == _selectedId).firstOrNull ??
        (wide
            ? (providers.where((p) => p.configured).firstOrNull ??
                  providers.firstOrNull)
            : null);
    if (selected != null) _loadProviderForm(selected);
    final connected = ref.watch(
      runtimeControllerProvider.select((state) => state.isConnected),
    );
    final busyProviders = ref
        .watch(sessionsProvider)
        .sessions
        .where((session) => session.status.isBusy)
        .map((session) => session.modelProvider)
        .whereType<String>()
        .toSet();
    final providerInUse = busyProviders.contains(selected?.id);
    final canMutateProvider = connected && !_busy && !providerInUse;
    final list = ProviderCatalogPage(
      searchController: _catalogSearch,
      selectedId: wide ? selected?.id : null,
      compact: !wide,
      providers: providers,
      onOpen: _busy ? (_) {} : _openProvider,
      onToggleEnabled: connected && !_busy
          ? (provider, enabled) => _runBusy(
              () => ref
                  .read(settingsBundleProvider.notifier)
                  .updateProvider(provider.id, enabled: enabled),
            )
          : null,
      busyProviders: busyProviders,
    );
    final detail = selected == null
        ? null
        : ProviderDetailPage(
            key: ValueKey(selected.id),
            provider: selected,
            tab: _tab,
            onTabChanged: _busy ? (_) {} : _selectTab,
            onBack: wide ? null : _backToCatalog,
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
            providerInUse: providerInUse,
            connectionPanel: _buildConnection(
              selected,
              connected,
              providerInUse,
            ),
          );
    return Column(
      children: [
        ProviderCatalogHeader(
          onBackToModels:
              !_busy &&
                  (detail == null ||
                      (wide && _tab == 1) ||
                      (!wide && !_showDetail))
              ? widget.onBackToModels
              : null,
          onAdd: connected && !_busy ? _handleAddProvider : null,
        ),
        const Divider(height: 1),
        Expanded(
          child: wide
              ? Row(
                  children: [
                    SizedBox(
                      width: MediaQuery.sizeOf(context).width >= 1200
                          ? 234
                          : 210,
                      child: list,
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child:
                          detail ??
                          Center(
                            child: Text(
                              AppLocalizations.of(context)!.noProviders,
                            ),
                          ),
                    ),
                  ],
                )
              : (_showDetail && detail != null ? detail : list),
        ),
        if (_feedback != null && (selected == null || _tab == 0))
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
      key: ValueKey(selected.id),
      provider: selected,
      onModels: _busy ? null : () => _selectTab(0),
      onGlobalModels: !selected.configured || widget.onModels == null || _busy
          ? null
          : () =>
                widget.onModels!((id: selected.id, query: _catalogSearch.text)),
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
        setState(() => _showDetail = true);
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
