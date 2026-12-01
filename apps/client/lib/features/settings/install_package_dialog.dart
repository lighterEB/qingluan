import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import 'resources_provider.dart';

/// 导入扩展包（本地目录或 npm/git 来源）弹窗。
class InstallPackageDialog extends ConsumerStatefulWidget {
  const InstallPackageDialog({super.key});

  @override
  ConsumerState<InstallPackageDialog> createState() =>
      _InstallPackageDialogState();
}

class _InstallPackageDialogState extends ConsumerState<InstallPackageDialog> {
  final _source = TextEditingController();
  String _scope = 'user';
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _source.dispose();
    super.dispose();
  }

  Future<void> _install() async {
    final source = _source.text.trim();
    if (source.isEmpty) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(resourcesProvider.notifier)
          .install(source: source, scope: _scope, local: true);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(l10n.resourceInstallTitle),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _source,
              decoration: InputDecoration(
                labelText: l10n.resourceSource,
                helperText: l10n.resourceInstallHint,
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _scope,
              decoration: InputDecoration(labelText: l10n.resourceScope),
              items: [
                DropdownMenuItem(
                  value: 'user',
                  child: Text(l10n.resourceScopeUser),
                ),
                DropdownMenuItem(
                  value: 'workspace',
                  child: Text(l10n.resourceScopeWorkspace),
                ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _scope = value);
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: scheme.error, fontSize: 12.5),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _saving ? null : _install,
          child: Text(l10n.resourceConfirm),
        ),
      ],
    );
  }
}
