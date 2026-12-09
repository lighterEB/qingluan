import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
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

  Future<void> _chooseDirectory() async {
    final path = await getDirectoryPath();
    if (mounted && path != null) {
      setState(() => _source.text = path);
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
      await ref
          .read(resourcesProvider.notifier)
          .install(
            source: source,
            scope: _scope,
            local: _sourceType == 'local',
          );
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
      child: QingluanAlertDialog(
        scrollable: true,
        title: Text(l10n.resourceInstallTitle),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownMenu<String>(
                selectOnly: true,
                expandedInsets: EdgeInsets.zero,
                menuHeight: 300,
                initialSelection: _sourceType,
                label: Text(l10n.resourceSourceType),
                dropdownMenuEntries: [
                  DropdownMenuEntry(
                    value: 'local',
                    label: l10n.resourceSourceLocal,
                  ),
                  const DropdownMenuEntry(value: 'npm', label: 'npm'),
                  const DropdownMenuEntry(value: 'git', label: 'Git'),
                ],
                enabled: !_saving,
                onSelected: (value) {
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
                    _ => l10n.resourceInstallHint,
                  },
                  helperMaxLines: 2,
                  suffixIcon: _sourceType == 'local'
                      ? IconButton(
                          tooltip: l10n.resourceBrowse,
                          onPressed: _saving ? null : _chooseDirectory,
                          icon: const Icon(Icons.folder_open),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              DropdownMenu<String>(
                selectOnly: true,
                expandedInsets: EdgeInsets.zero,
                menuHeight: 300,
                initialSelection: scope,
                label: Text(l10n.resourceScope),
                dropdownMenuEntries: [
                  DropdownMenuEntry(
                    value: 'user',
                    label: l10n.resourceScopeUser,
                  ),
                  if (workspaceAvailable)
                    DropdownMenuEntry(
                      value: 'workspace',
                      label:
                          '${l10n.resourceScopeWorkspace} · ${workspace!.name}',
                    ),
                ],
                enabled: !_saving,
                onSelected: (value) {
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
                l10n.resourceInstallRisk,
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
