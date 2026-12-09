import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import '../workspace/workspace_provider.dart';
import 'resources_provider.dart';

class InstallPackageDialog extends ConsumerStatefulWidget {
  const InstallPackageDialog({super.key});

  @override
  ConsumerState<InstallPackageDialog> createState() =>
      _InstallPackageDialogState();
}

class _InstallPackageDialogState extends ConsumerState<InstallPackageDialog> {
  final _source = TextEditingController();
  String _sourceType = 'local';
  String _scope = 'user';
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _source.dispose();
    super.dispose();
  }

  bool get _isFile => _sourceType == 'skill' || _sourceType == 'extension';

  Future<void> _chooseSource() async {
    try {
      final path = _isFile
          ? (await openFile(
              acceptedTypeGroups: [
                XTypeGroup(
                  label: _sourceType,
                  extensions: _sourceType == 'skill' ? ['md'] : ['ts', 'js'],
                ),
              ],
            ))?.path
          : await getDirectoryPath();
      if (mounted && path != null) setState(() => _source.text = path);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  Future<void> _install() async {
    final raw = _source.text.trim();
    if (raw.isEmpty) return;
    final source = _sourceType == 'npm' && !raw.startsWith('npm:')
        ? 'npm:$raw'
        : _sourceType == 'git' &&
              !raw.startsWith('git:') &&
              !raw.startsWith('https://') &&
              !raw.startsWith('http://') &&
              !raw.startsWith('ssh://') &&
              !raw.startsWith('git@')
        ? 'git:$raw'
        : raw;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final notifier = ref.read(resourcesProvider.notifier);
      if (_isFile) {
        await notifier.importFile(
          kind: _sourceType,
          path: source,
          scope: _scope,
        );
      } else {
        await notifier.install(
          source: source,
          scope: _scope,
          local: _sourceType == 'local',
        );
      }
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
    final workspaceId = ref.watch(
      sessionsProvider.select((state) => state.activeWorkspaceId),
    );
    final workspace = ref
        .watch(workspacesProvider)
        .where((item) => item.id == workspaceId)
        .firstOrNull;
    final workspaceAvailable =
        workspace?.exists == true && workspace?.trustStatus == 'trusted';
    final scope = workspaceAvailable ? _scope : 'user';
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        scrollable: true,
        title: Text(l10n.resourceInstallTitle),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _sourceType,
                decoration: InputDecoration(labelText: l10n.resourceSourceType),
                items: [
                  DropdownMenuItem(
                    value: 'local',
                    child: Text(l10n.resourceSourceLocal),
                  ),
                  const DropdownMenuItem(value: 'npm', child: Text('npm')),
                  const DropdownMenuItem(value: 'git', child: Text('Git')),
                  DropdownMenuItem(
                    value: 'skill',
                    child: Text(l10n.resourceImportSkill),
                  ),
                  DropdownMenuItem(
                    value: 'extension',
                    child: Text(l10n.resourceImportExtension),
                  ),
                ],
                onChanged: _saving
                    ? null
                    : (value) {
                        if (value == null) return;
                        setState(() {
                          _sourceType = value;
                          _source.clear();
                          _error = null;
                        });
                      },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _source,
                enabled: !_saving,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: l10n.resourceSource,
                  helperText: switch (_sourceType) {
                    'npm' => 'npm:@scope/package@1.0.0',
                    'git' => 'git:github.com/owner/repo@v1',
                    'skill' => l10n.resourceSkillFileHint,
                    'extension' => l10n.resourceExtensionFileHint,
                    _ => l10n.resourceInstallHint,
                  },
                  helperMaxLines: 2,
                  suffixIcon: _sourceType == 'local' || _isFile
                      ? IconButton(
                          tooltip: _isFile
                              ? l10n.resourceBrowseFile
                              : l10n.resourceBrowse,
                          onPressed: _saving ? null : _chooseSource,
                          icon: const Icon(LucideIcons.folderOpen),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: scope,
                decoration: InputDecoration(labelText: l10n.resourceScope),
                items: [
                  DropdownMenuItem(
                    value: 'user',
                    child: Text(l10n.resourceScopeUser),
                  ),
                  if (workspaceAvailable)
                    DropdownMenuItem(
                      value: 'workspace',
                      child: Text(
                        '${l10n.resourceScopeWorkspace} · ${workspace!.name}',
                      ),
                    ),
                ],
                onChanged: _saving
                    ? null
                    : (value) {
                        if (value != null) setState(() => _scope = value);
                      },
              ),
              if (!workspaceAvailable) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.resourceTrustedWorkspaceRequired,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 12),
              Text(
                _isFile ? l10n.resourceFileRisk : l10n.resourceInstallRisk,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: scheme.error, fontSize: 12.5),
                ),
              ],
              if (_saving) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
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
            onPressed: _saving || _source.text.trim().isEmpty
                ? null
                : () {
                    _scope = scope;
                    _install();
                  },
            child: Text(
              _saving ? l10n.resourceInstalling : l10n.resourceConfirm,
            ),
          ),
        ],
      ),
    );
  }
}
