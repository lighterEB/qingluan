import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../l10n/generated/app_localizations.dart';
import 'directory_model_list.dart';
import 'provider_protocol_fields.dart';
import 'settings_models.dart';
import 'settings_provider.dart';

/// 添加兼容模型服务商弹窗。
Future<String?> showAddCustomProviderDialog(
  BuildContext context,
  WidgetRef ref,
) {
  return showDialog<String>(
    context: context,
    builder: (_) => const _AddCustomProviderDialog(),
  );
}

Future<void> showImportDirectoryModelsDialog(
  BuildContext context,
  String providerId,
  DirectoryRefreshResult directory,
) async {
  await showDialog<String>(
    context: context,
    builder: (_) =>
        _AddCustomProviderDialog(providerId: providerId, directory: directory),
  );
}

class _AddCustomProviderDialog extends ConsumerStatefulWidget {
  const _AddCustomProviderDialog({this.providerId, this.directory});

  final String? providerId;
  final DirectoryRefreshResult? directory;

  @override
  ConsumerState<_AddCustomProviderDialog> createState() =>
      _AddCustomProviderDialogState();
}

class _AddCustomProviderDialogState
    extends ConsumerState<_AddCustomProviderDialog> {
  final _idController = TextEditingController();
  final _nameController = TextEditingController();
  final _baseUrlController = TextEditingController();
  final _apiKeyController = TextEditingController();
  String _selectedApi = providerApiOptions.first;
  String? _directoryOverride;
  String get _directoryProtocol =>
      _directoryOverride ?? defaultDirectoryProtocol(_selectedApi);
  bool _customId = false;
  bool _customName = false;

  void _suggestProvider(String address) {
    if (_customId && _customName) return;
    final uri = Uri.tryParse(address.trim());
    final host = uri != null && (uri.scheme == 'https' || uri.scheme == 'http')
        ? uri.host
        : '';
    if (!_customName) _nameController.text = host;
    if (_customId) return;
    var id = host
        .toLowerCase()
        .replaceAll(RegExp('[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    if (id.length < 2) {
      _idController.clear();
      return;
    }
    if (id.length > 60) id = id.substring(0, 60);
    final existing = ref
        .read(settingsBundleProvider)
        .providers
        .map((p) => p.id)
        .toSet();
    var candidate = id;
    for (var number = 2; existing.contains(candidate); number++) {
      candidate = '$id-$number';
    }
    _idController.text = candidate;
  }

  late List<DiscoveredModel>? _discovered = widget.directory?.models;
  bool get _importing => widget.directory != null;
  final Set<String> _selectedModels = {};
  final _contextController = TextEditingController();
  final _outputController = TextEditingController();
  String? _errorText;
  bool _saving = false;

  @override
  void dispose() {
    _idController.dispose();
    _nameController.dispose();
    _baseUrlController.dispose();
    _apiKeyController.dispose();
    _contextController.dispose();
    _outputController.dispose();
    super.dispose();
  }

  Future<void> _discover() async {
    if (_idController.text.trim().isEmpty ||
        _baseUrlController.text.trim().isEmpty) {
      setState(
        () => _errorText = AppLocalizations.of(context)!.providerRequiredFields,
      );
      return;
    }
    setState(() {
      _saving = true;
      _errorText = null;
    });
    try {
      final models = await ref
          .read(settingsBundleProvider.notifier)
          .discoverModels(
            baseUrl: _baseUrlController.text.trim(),
            directoryProtocol: _directoryProtocol,
            apiKey: _apiKeyController.text,
          );
      if (!mounted) return;
      setState(() {
        _discovered = models;
        _selectedModels.clear();
        _saving = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errorText = '$error';
      });
    }
  }

  Future<void> _submit() async {
    final id = widget.providerId ?? _idController.text.trim().toLowerCase();
    final name = _nameController.text.trim();
    final baseUrl = _baseUrlController.text.trim();
    if (!_importing && (id.isEmpty || baseUrl.isEmpty)) {
      setState(
        () => _errorText = AppLocalizations.of(context)!.providerRequiredFields,
      );
      return;
    }
    final contextWindow = int.tryParse(_contextController.text.trim());
    final maxTokens = int.tryParse(_outputController.text.trim());
    if (_selectedModels.isNotEmpty &&
        (contextWindow == null ||
            maxTokens == null ||
            contextWindow <= 0 ||
            maxTokens <= 0 ||
            maxTokens > contextWindow)) {
      setState(
        () => _errorText = AppLocalizations.of(context)!.modelParamsRequired,
      );
      return;
    }
    final models = [
      for (final model in _discovered ?? const <DiscoveredModel>[])
        if (_selectedModels.contains(model.id))
          <String, dynamic>{
            'id': model.id,
            'name': model.name,
            'reasoning': false,
            'discovered': true,
            'supportsImages': false,
            'thinkingLevels': ['off'],
            'contextWindow': contextWindow,
            'maxTokens': maxTokens,
          },
    ];
    setState(() {
      _saving = true;
      _errorText = null;
    });
    try {
      final notifier = ref.read(settingsBundleProvider.notifier);
      if (_importing) {
        await notifier.importDirectory(id, widget.directory!, models);
      } else {
        await notifier.addCustomProvider(
          id: id,
          name: name.isEmpty ? id : name,
          apiType: _selectedApi,
          baseUrl: baseUrl,
          apiKey: _apiKeyController.text,
          directoryProtocol: _directoryProtocol,
          models: models,
        );
      }
      if (mounted) Navigator.of(context).pop(id);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _errorText = '$error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return QingluanAlertDialog(
      title: Text(
        _importing ? l10n.importDirectoryModels : l10n.addCustomProvider,
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: _discovered == null
              ? _buildFields(l10n)
              : _buildDiscoveredModels(l10n),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        if (!_importing && _discovered == null)
          OutlinedButton(
            onPressed: _saving ? null : _discover,
            child: Text(_saving ? l10n.discoveringModels : l10n.discoverModels),
          )
        else if (!_importing)
          TextButton(
            onPressed: _saving
                ? null
                : () => setState(() {
                    _discovered = null;
                    _selectedModels.clear();
                    _errorText = null;
                  }),
            child: Text(l10n.backToConnection),
          ),
        FilledButton(
          onPressed: _saving || (_importing && _selectedModels.isEmpty)
              ? null
              : _submit,
          child: Text(l10n.add),
        ),
      ],
    );
  }

  Widget _buildDiscoveredModels(AppLocalizations l10n) {
    final models = _discovered ?? const <DiscoveredModel>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (models.isEmpty)
          Text(l10n.emptyModelDirectory)
        else ...[
          Text(
            l10n.discoveredModels,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          DirectoryModelList(
            models: models,
            selected: _selectedModels,
            enabled: !_saving,
            onChanged: (ids, selected) => setState(() {
              if (selected) {
                _selectedModels.addAll(ids);
              } else {
                _selectedModels.removeAll(ids);
              }
            }),
          ),
          const SizedBox(height: 12),
          Text(l10n.importModelLimits),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _contextController,
                  enabled: !_saving,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: l10n.contextWindowLabel,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _outputController,
                  enabled: !_saving,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: l10n.maxTokensLabel),
                ),
              ),
            ],
          ),
        ],
        if (_errorText != null)
          Text(
            _errorText!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }

  Widget _buildFields(AppLocalizations l10n) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          autofocus: true,
          controller: _baseUrlController,
          enabled: !_saving,
          onChanged: _suggestProvider,
          decoration: InputDecoration(
            labelText: l10n.providerBaseUrlLabel,
            hintText: 'https://api.example.com/v1',
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _apiKeyController,
          enabled: !_saving,
          obscureText: true,
          decoration: InputDecoration(labelText: l10n.apiKeyLabel),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _nameController,
                enabled: !_saving,
                onChanged: (_) => _customName = true,
                decoration: InputDecoration(labelText: l10n.providerNameLabel),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _idController,
                enabled: !_saving,
                onChanged: (_) => _customId = true,
                decoration: InputDecoration(labelText: l10n.providerIdLabel),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ProviderProtocolFields(
          api: _selectedApi,
          directoryProtocol: _directoryProtocol,
          enabled: !_saving,
          onApiChanged: (api) => setState(() => _selectedApi = api),
          onDirectoryChanged: (value) =>
              setState(() => _directoryOverride = value),
        ),
        if (_errorText != null) ...[
          const SizedBox(height: 10),
          Text(
            _errorText!,
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontSize: 12.5,
            ),
          ),
        ],
      ],
    );
  }
}

/// 删除自定义服务商确认弹窗。
Future<bool> showDeleteProviderDialog(
  BuildContext context,
  ProviderItem provider,
) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => QingluanAlertDialog(
      title: Text(l10n.deleteProviderConfirm(provider.name)),
      content: Text(l10n.deleteProviderDesc),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.delete),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// 未保存修改离开确认弹窗。
Future<bool> showDiscardProviderChangesDialog(BuildContext context) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => QingluanAlertDialog(
      title: Text(l10n.unsavedChangesTitle),
      content: Text(l10n.unsavedChangesDesc),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.discard),
        ),
      ],
    ),
  );
  return confirmed == true;
}
