import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import 'workspace_models.dart';
import 'workspace_provider.dart';

Future<WorkspaceItem?> showAddWorkspaceDialog(
  BuildContext context,
  WidgetRef ref,
) {
  return showDialog<WorkspaceItem>(
    context: context,
    builder: (context) => _AddWorkspaceDialog(ref: ref),
  );
}

class _AddWorkspaceDialog extends StatefulWidget {
  const _AddWorkspaceDialog({required this.ref});

  final WidgetRef ref;

  @override
  State<_AddWorkspaceDialog> createState() => _AddWorkspaceDialogState();
}

class _AddWorkspaceDialogState extends State<_AddWorkspaceDialog> {
  final _nameController = TextEditingController();
  final _pathController = TextEditingController();
  String? _error;
  bool _submitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _pathController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    final path = _pathController.text.trim();
    if (path.isEmpty) {
      setState(() => _error = l10n.workspacePathRequired);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final created = await widget.ref
          .read(workspacesProvider.notifier)
          .addWorkspace(path: path, name: _nameController.text);
      if (mounted) Navigator.of(context).pop(created);
    } catch (error) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = error.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.addWorkspace),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: l10n.workspaceName,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _pathController,
              autofocus: true,
              decoration: InputDecoration(
                labelText: l10n.workspacePath,
                hintText: '/path/to/workspace',
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) => _submitting ? null : _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: Text(l10n.add),
        ),
      ],
    );
  }
}
