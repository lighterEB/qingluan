import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/select.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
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
  String _directoryProtocol = 'openai';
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

  String _modelSummary(DiscoveredModel model, AppLocalizations l10n) {
    return [
      if (model.id != model.name) model.id,
      if (!model.hasCapabilities) l10n.capabilitySourceUnconfirmed,
      if (model.contextWindow case final limit?)
        '${l10n.contextWindowLabel} $limit',
      if (model.maxTokens case final limit?) '${l10n.maxTokensLabel} $limit',
      if (model.reasoning == true) l10n.providerSupportsThinking,
      if (model.supportsImages == true) l10n.providerSupportsImages,
    ].join(' · ');
  }

  void _setModelSelected(DiscoveredModel model, bool selected) {
    setState(() {
      if (selected) {
        _selectedModels.add(model.id);
      } else {
        _selectedModels.remove(model.id);
      }
    });
  }

  bool _hasInvalidModelLimits(
    List<DiscoveredModel> models,
    int? defaultContextWindow,
    int? defaultMaxTokens,
  ) {
    return models.any((model) {
      final contextWindow = model.contextWindow ?? defaultContextWindow;
      final maxTokens = model.maxTokens ?? defaultMaxTokens;
      return contextWindow == null ||
          maxTokens == null ||
          contextWindow <= 0 ||
          maxTokens <= 0 ||
          maxTokens > contextWindow;
    });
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
        _contextController.clear();
        _outputController.clear();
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
    final selected = [
      for (final model in _discovered ?? const <DiscoveredModel>[])
        if (_selectedModels.contains(model.id)) model,
    ];
    if (selected.isNotEmpty &&
        _hasInvalidModelLimits(selected, contextWindow, maxTokens)) {
      setState(
        () => _errorText = AppLocalizations.of(context)!.modelParamsRequired,
      );
      return;
    }
    final models = [
      for (final model in selected)
        <String, dynamic>{
          'id': model.id,
          'name': model.name,
          'reasoning': model.reasoning ?? false,
          'discovered': true,
          if (model.hasCapabilities) 'capabilitiesFromDirectory': true,
          'supportsImages': model.supportsImages ?? false,
          'thinkingLevels': ['off'],
          'contextWindow': model.contextWindow ?? contextWindow,
          'maxTokens': model.maxTokens ?? maxTokens,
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
    final selected = models.where(
      (model) => _selectedModels.contains(model.id),
    );
    final needsContext = selected.any((model) => model.contextWindow == null);
    final needsOutput = selected.any((model) => model.maxTokens == null);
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
          Row(
            children: [
              TextButton(
                onPressed: _saving
                    ? null
                    : () => setState(() {
                        _selectedModels.addAll(models.map((model) => model.id));
                      }),
                child: Text(l10n.selectAllDiscoveredModels),
              ),
              TextButton(
                onPressed: _saving
                    ? null
                    : () => setState(_selectedModels.clear),
                child: Text(l10n.clearDiscoveredModelsSelection),
              ),
            ],
          ),
          SizedBox(
            height: 200,
            child: ListView.builder(
              itemCount: models.length,
              itemBuilder: (context, index) {
                final model = models[index];
                return CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(model.name),
                  subtitle: Text(_modelSummary(model, l10n)),
                  value: _selectedModels.contains(model.id),
                  onChanged: _saving
                      ? null
                      : (checked) => _setModelSelected(model, checked == true),
                );
              },
            ),
          ),
          if (needsContext || needsOutput) ...[
            const SizedBox(height: 12),
            Text(
              l10n.importModelLimits,
              style: TextStyle(color: context.surfaces.inkSecondary),
            ),
            if (needsContext)
              _limitField(_contextController, l10n.contextWindowLabel),
            if (needsOutput)
              _limitField(_outputController, l10n.maxTokensLabel),
          ],
        ],
        if (_errorText != null)
          Text(
            _errorText!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }

  Widget _limitField(TextEditingController controller, String label) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: TextField(
      key: ObjectKey(controller),
      controller: controller,
      enabled: !_saving,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label),
    ),
  );

  Widget _buildFields(AppLocalizations l10n) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          enabled: !_saving,
          controller: _idController,
          decoration: InputDecoration(
            labelText: l10n.providerIdLabel,
            hintText: 'deepseek',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _nameController,
          enabled: !_saving,
          decoration: InputDecoration(
            labelText: l10n.providerNameLabel,
            hintText: 'DeepSeek',
          ),
        ),
        const SizedBox(height: 12),
        QingluanSelect<String>(
          value: _selectedApi,
          label: l10n.providerApiTypeLabel,
          enabled: !_saving,
          options: providerApiOptions
              .map(
                (api) => QingluanSelectOption<String>(value: api, label: api),
              )
              .toList(growable: false),
          onChanged: (value) {
            setState(() => _selectedApi = value);
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _baseUrlController,
          enabled: !_saving,
          decoration: InputDecoration(
            labelText: l10n.providerBaseUrlLabel,
            hintText: 'https://api.example.com/v1',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _apiKeyController,
          enabled: !_saving,
          obscureText: true,
          decoration: InputDecoration(labelText: l10n.apiKeyLabel),
        ),
        const SizedBox(height: 12),
        QingluanSelect<String>(
          value: _directoryProtocol,
          label: l10n.modelDirectoryProtocol,
          enabled: !_saving,
          options: const [
            QingluanSelectOption(value: 'openai', label: 'OpenAI'),
            QingluanSelectOption(value: 'anthropic', label: 'Anthropic'),
          ],
          onChanged: (value) => setState(() => _directoryProtocol = value),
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
