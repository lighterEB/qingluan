import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../l10n/generated/app_localizations.dart';
import 'settings_models.dart';
import 'settings_provider.dart';

const allModelThinkingLevels = <String>[
  'off',
  'minimal',
  'low',
  'medium',
  'high',
  'xhigh',
];

/// 为自定义服务商添加自定义模型弹窗。
Future<void> showAddCustomModelDialog(
  BuildContext context,
  WidgetRef ref,
  List<ProviderItem> providers,
) async {
  final customProviders = providers.where((p) => p.isCustom).toList();
  if (customProviders.isEmpty) return;

  await showDialog<void>(
    context: context,
    builder: (dialogContext) =>
        _AddCustomModelDialog(customProviders: customProviders),
  );
}

class _AddCustomModelDialog extends ConsumerStatefulWidget {
  const _AddCustomModelDialog({required this.customProviders});

  final List<ProviderItem> customProviders;

  @override
  ConsumerState<_AddCustomModelDialog> createState() =>
      _AddCustomModelDialogState();
}

class _AddCustomModelDialogState extends ConsumerState<_AddCustomModelDialog> {
  late String _selectedProviderId = widget.customProviders.first.id;
  final _modelIdController = TextEditingController();
  final _nameController = TextEditingController();
  final _contextController = TextEditingController(text: '128000');
  final _maxTokensController = TextEditingController(text: '8192');
  bool _reasoning = true;
  bool _supportsImages = false;
  final Set<String> _selectedLevels = {'off', 'low', 'medium', 'high'};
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
    if (modelId.isEmpty || ctx <= 0 || maxTok <= 0) {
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
            thinkingLevels: _selectedLevels.toList(growable: false),
            contextWindow: ctx,
            maxTokens: maxTok,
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
      title: Text(l10n.addCustomModel),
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
          child: Text(l10n.add),
        ),
      ],
    );
  }

  Widget _buildFormBody(AppLocalizations l10n) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownMenu<String>(
          selectOnly: true,
          expandedInsets: EdgeInsets.zero,
          menuHeight: 300,
          initialSelection: _selectedProviderId,
          label: Text(l10n.modelProviderLabel),
          dropdownMenuEntries: widget.customProviders
              .map((p) => DropdownMenuEntry<String>(value: p.id, label: p.name))
              .toList(growable: false),
          onSelected: (value) {
            if (value != null) setState(() => _selectedProviderId = value);
          },
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _modelIdController,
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
        Wrap(
          spacing: 6,
          children: allModelThinkingLevels
              .map(
                (lvl) => FilterChip(
                  label: Text(lvl),
                  selected: _selectedLevels.contains(lvl),
                  onSelected: (checked) {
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
