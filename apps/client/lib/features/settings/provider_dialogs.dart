import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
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

class _AddCustomProviderDialog extends ConsumerStatefulWidget {
  const _AddCustomProviderDialog();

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
  String? _errorText;
  bool _saving = false;

  @override
  void dispose() {
    _idController.dispose();
    _nameController.dispose();
    _baseUrlController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final id = _idController.text.trim();
    final name = _nameController.text.trim();
    final baseUrl = _baseUrlController.text.trim();
    if (id.isEmpty || baseUrl.isEmpty) {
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
      await ref
          .read(settingsBundleProvider.notifier)
          .addCustomProvider(
            id: id,
            name: name.isEmpty ? id : name,
            apiType: _selectedApi,
            baseUrl: baseUrl,
            apiKey: _apiKeyController.text,
          );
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
      title: Text(l10n.addCustomProvider),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(child: _buildFields(l10n)),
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

  Widget _buildFields(AppLocalizations l10n) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _idController,
          decoration: InputDecoration(
            labelText: l10n.providerIdLabel,
            hintText: 'deepseek',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _nameController,
          decoration: InputDecoration(
            labelText: l10n.providerNameLabel,
            hintText: 'DeepSeek',
          ),
        ),
        const SizedBox(height: 12),
        DropdownMenu<String>(
          selectOnly: true,
          expandedInsets: EdgeInsets.zero,
          menuHeight: 300,
          initialSelection: _selectedApi,
          label: Text(l10n.providerApiTypeLabel),
          dropdownMenuEntries: providerApiOptions
              .map((api) => DropdownMenuEntry<String>(value: api, label: api))
              .toList(growable: false),
          onSelected: (value) {
            if (value != null) setState(() => _selectedApi = value);
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _baseUrlController,
          decoration: InputDecoration(
            labelText: l10n.providerBaseUrlLabel,
            hintText: 'https://api.example.com/v1',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _apiKeyController,
          obscureText: true,
          decoration: InputDecoration(labelText: l10n.apiKeyLabel),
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
