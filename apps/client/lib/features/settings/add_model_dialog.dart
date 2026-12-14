import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/select.dart';
import '../../app/alert_dialog.dart';
import '../../l10n/generated/app_localizations.dart';
import 'settings_models.dart';
import 'settings_provider.dart';
import 'model_advanced_options.dart';

const allModelThinkingLevels = <String>[
  'off',
  'minimal',
  'low',
  'medium',
  'high',
  'xhigh',
  'max',
];

/// 为自定义服务商添加自定义模型弹窗。
Future<void> showAddCustomModelDialog(
  BuildContext context,
  WidgetRef ref,
  List<ProviderItem> providers, {
  ModelItem? editing,
}) async {
  final customProviders = providers
      .where(
        (p) => p.isCustom && (editing == null || p.id == editing.providerId),
      )
      .toList();
  if (customProviders.isEmpty) return;

  await showDialog<void>(
    context: context,
    builder: (dialogContext) => _AddCustomModelDialog(
      customProviders: customProviders,
      editing: editing,
    ),
  );
}

class _AddCustomModelDialog extends ConsumerStatefulWidget {
  const _AddCustomModelDialog({required this.customProviders, this.editing});

  final List<ProviderItem> customProviders;
  final ModelItem? editing;

  @override
  ConsumerState<_AddCustomModelDialog> createState() =>
      _AddCustomModelDialogState();
}

class _AddCustomModelDialogState extends ConsumerState<_AddCustomModelDialog> {
  late String _selectedProviderId = widget.customProviders.first.id;
  late final _modelIdController = TextEditingController(
    text: widget.editing?.modelId,
  );
  late final _nameController = TextEditingController(
    text: widget.editing?.name,
  );
  late final _contextController = TextEditingController(
    text: '${widget.editing?.contextWindow ?? 128000}',
  );
  late final _maxTokensController = TextEditingController(
    text: '${widget.editing?.maxTokens ?? 8192}',
  );
  late bool _reasoning = widget.editing?.reasoning ?? false;
  late bool _supportsImages = widget.editing?.supportsImages ?? false;
  late final Set<String> _selectedLevels =
      widget.editing?.thinkingLevels.toSet() ??
      {'off', 'low', 'medium', 'high'};
  late final Map<String, String> _mappings = {
    ...?widget.editing?.thinkingLevelMap,
  };
  late final Map<String, dynamic> _compat = {...?widget.editing?.compat};
  int _mappingRevision = 0;

  void _applyCatalogReference(CatalogReference reference) {
    setState(() {
      _reasoning = reference.reasoning;
      _supportsImages = reference.supportsImages;
      _contextController.text = '${reference.contextWindow}';
      _maxTokensController.text = '${reference.maxTokens}';
      _selectedLevels
        ..clear()
        ..addAll(reference.thinkingLevels);
      _mappings
        ..clear()
        ..addAll(reference.thinkingLevelMap);
      _mappingRevision++;
    });
  }

  String? _errorText;
  bool _saving = false;

  @override
  void dispose() {
    _modelIdController.dispose();
    _nameController.dispose();
    _contextController.dispose();
    _maxTokensController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final modelId = _modelIdController.text.trim();
    final name = _nameController.text.trim();
    final ctx = int.tryParse(_contextController.text.trim()) ?? 0;
    final maxTok = int.tryParse(_maxTokensController.text.trim()) ?? 0;
    if (modelId.isEmpty || ctx <= 0 || maxTok <= 0 || maxTok > ctx) {
      setState(
        () => _errorText = AppLocalizations.of(context)!.modelParamsRequired,
      );
      return;
    }
    setState(() {
      _saving = true;
      _errorText = null;
    });
    try {
      await ref
          .read(settingsBundleProvider.notifier)
          .addCustomModel(
            _selectedProviderId,
            id: modelId,
            name: name.isEmpty ? modelId : name,
            reasoning: _reasoning,
            supportsImages: _supportsImages,
            thinkingLevels: _reasoning
                ? _selectedLevels.toList(growable: false)
                : const ['off'],
            thinkingLevelMap: {
              for (final entry in _mappings.entries)
                if (_reasoning &&
                    _selectedLevels.contains(entry.key) &&
                    entry.value.trim().isNotEmpty)
                  entry.key: entry.value.trim(),
            },
            compat: _compat,
            contextWindow: ctx,
            maxTokens: maxTok,
            edit: widget.editing != null,
          );
      if (mounted) Navigator.of(context).pop();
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
        widget.editing == null ? l10n.addCustomModel : l10n.editCustomModel,
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(child: _buildFormBody(l10n)),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(widget.editing == null ? l10n.add : l10n.save),
        ),
      ],
    );
  }

  Widget _buildFormBody(AppLocalizations l10n) {
    final editing = widget.editing;
    final reference = editing?.catalogReference;
    final api =
        widget.customProviders
            .firstWhere((provider) => provider.id == _selectedProviderId)
            .api ??
        providerApiOptions.first;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        QingluanSelect<String>(
          value: _selectedProviderId,
          label: l10n.modelProviderLabel,
          options: widget.customProviders
              .map(
                (p) => QingluanSelectOption<String>(value: p.id, label: p.name),
              )
              .toList(growable: false),
          enabled: !_saving && widget.editing == null,
          onChanged: (value) => setState(() => _selectedProviderId = value),
        ),
        const SizedBox(height: 10),
        if (editing != null) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              capabilitySourceLabel(l10n, editing),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          if (reference != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _saving
                    ? null
                    : () => _applyCatalogReference(reference),
                child: Text(l10n.useCatalogReference(reference.providerId)),
              ),
            ),
        ],
        TextField(
          controller: _modelIdController,
          readOnly: widget.editing != null,
          enabled: !_saving,
          decoration: InputDecoration(labelText: l10n.modelIdLabel),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _nameController,
          decoration: InputDecoration(labelText: l10n.modelNameLabel),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _contextController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l10n.contextWindowLabel),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _maxTokensController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l10n.maxTokensLabel),
              ),
            ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.supportsReasoningLabel),
          value: _reasoning,
          onChanged: (v) => setState(() => _reasoning = v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.supportsImagesLabel),
          value: _supportsImages,
          onChanged: (v) => setState(() => _supportsImages = v),
        ),
        if (_reasoning)
          Wrap(
            spacing: 6,
            children: allModelThinkingLevels
                .map(
                  (lvl) => FilterChip(
                    label: Text(lvl),
                    selected: _selectedLevels.contains(lvl),
                    onSelected: _saving || lvl == 'off'
                        ? null
                        : (checked) {
                            setState(() {
                              if (checked) {
                                _selectedLevels.add(lvl);
                              } else if (_selectedLevels.length > 1) {
                                _selectedLevels.remove(lvl);
                              }
                            });
                          },
                  ),
                )
                .toList(growable: false),
          ),
        ModelAdvancedOptions(
          key: ValueKey(_mappingRevision),
          api: api,
          reasoning: _reasoning,
          levels: allModelThinkingLevels
              .where(_selectedLevels.contains)
              .toList(),
          mappings: _mappings,
          compat: _compat,
          enabled: !_saving,
          onMappingChanged: (level, value) {
            _mappings[level] = value;
          },
          onCompatChanged: (key, value) => setState(() {
            if (value == null) {
              _compat.remove(key);
            } else {
              _compat[key] = value;
            }
          }),
        ),
        if (_errorText != null) ...[
          const SizedBox(height: 8),
          Text(
            _errorText!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      ],
    );
  }
}
