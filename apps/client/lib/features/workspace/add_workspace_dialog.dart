import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../l10n/generated/app_localizations.dart';
import 'workspace_models.dart';
import 'workspace_provider.dart';

enum _WorkspaceAddMode { local, gitClone, gitWorktree }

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
  _WorkspaceAddMode _mode = _WorkspaceAddMode.local;
  final _nameController = TextEditingController();
  final _pathController = TextEditingController();
  final _repoUrlController = TextEditingController();
  final _targetDirController = TextEditingController();
  final _branchController = TextEditingController();
  bool _createBranch = true;
  String? _error;
  bool _submitting = false;
  bool _choosingDirectory = false;

  bool get _busy => _submitting || _choosingDirectory;

  @override
  void dispose() {
    _nameController.dispose();
    _pathController.dispose();
    _repoUrlController.dispose();
    _targetDirController.dispose();
    _branchController.dispose();
    super.dispose();
  }

  Future<void> _chooseDir(TextEditingController target) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() => _choosingDirectory = true);
    try {
      final path = await getDirectoryPath();
      if (mounted && path != null) {
        setState(() {
          target.text = path;
          _error = null;
        });
      }
    } on Exception {
      if (mounted) setState(() => _error = l10n.workspaceDirectoryPickFailed);
    } finally {
      if (mounted) setState(() => _choosingDirectory = false);
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final notifier = widget.ref.read(workspacesProvider.notifier);
      final WorkspaceItem created;
      switch (_mode) {
        case _WorkspaceAddMode.local:
          final path = _pathController.text.trim();
          if (path.isEmpty) {
            setState(() {
              _submitting = false;
              _error = l10n.workspacePathRequired;
            });
            return;
          }
          created = await notifier.addWorkspace(
            path: path,
            name: _nameController.text,
          );
        case _WorkspaceAddMode.gitClone:
          created = await notifier.cloneGitWorkspace(
            repoUrl: _repoUrlController.text,
            targetDir: _targetDirController.text,
            branch: _branchController.text,
            name: _nameController.text,
          );
        case _WorkspaceAddMode.gitWorktree:
          created = await notifier.createGitWorktree(
            repoPath: _pathController.text,
            targetDir: _targetDirController.text,
            branch: _branchController.text,
            createBranch: _createBranch,
            name: _nameController.text,
          );
      }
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

  Widget _dirField({
    required TextEditingController controller,
    required String label,
    String? hint,
    bool autofocus = false,
  }) {
    final l10n = AppLocalizations.of(context)!;
    return TextField(
      controller: controller,
      enabled: !_busy,
      autofocus: autofocus,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixIcon: Padding(
          padding: const EdgeInsets.only(right: 6),
          child: TextButton.icon(
            onPressed: _busy ? null : () => _chooseDir(controller),
            icon: const Icon(LucideIcons.folderOpen, size: 16),
            label: Text(l10n.resourceBrowse),
          ),
        ),
      ),
      onSubmitted: (_) => _submit(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return QingluanAlertDialog(
      scrollable: true,
      title: Text(l10n.addWorkspace),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<_WorkspaceAddMode>(
              segments: [
                ButtonSegment(
                  value: _WorkspaceAddMode.local,
                  label: Text(l10n.workspaceSourceLocal),
                ),
                ButtonSegment(
                  value: _WorkspaceAddMode.gitClone,
                  label: Text(l10n.workspaceSourceGitClone),
                ),
                ButtonSegment(
                  value: _WorkspaceAddMode.gitWorktree,
                  label: Text(l10n.workspaceSourceGitWorktree),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: _busy
                  ? null
                  : (v) => setState(() {
                      _mode = v.first;
                      _error = null;
                    }),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameController,
              enabled: !_busy,
              decoration: InputDecoration(labelText: l10n.workspaceName),
            ),
            const SizedBox(height: 12),
            if (_mode == _WorkspaceAddMode.local)
              _dirField(
                controller: _pathController,
                label: l10n.workspacePath,
                hint: l10n.workspacePathHint,
                autofocus: true,
              )
            else if (_mode == _WorkspaceAddMode.gitClone) ...[
              TextField(
                controller: _repoUrlController,
                enabled: !_busy,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: l10n.workspaceGitRepoUrl,
                  hintText: 'https://github.com/org/repo.git',
                ),
              ),
              const SizedBox(height: 12),
              _dirField(
                controller: _targetDirController,
                label: l10n.workspaceGitTargetDir,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _branchController,
                enabled: !_busy,
                decoration: InputDecoration(labelText: l10n.workspaceGitBranch),
              ),
            ] else ...[
              _dirField(
                controller: _pathController,
                label: l10n.workspaceGitRepoPath,
                autofocus: true,
              ),
              const SizedBox(height: 12),
              _dirField(
                controller: _targetDirController,
                label: l10n.workspaceGitTargetDir,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _branchController,
                enabled: !_busy,
                decoration: InputDecoration(
                  labelText: l10n.workspaceGitWorktreeBranch,
                ),
              ),
              const SizedBox(height: 6),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: _createBranch,
                title: Text(l10n.workspaceGitCreateBranch),
                onChanged: _busy
                    ? null
                    : (v) => setState(() => _createBranch = v ?? true),
              ),
            ],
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
        FilledButton(onPressed: _busy ? null : _submit, child: Text(l10n.add)),
      ],
    );
  }
}
