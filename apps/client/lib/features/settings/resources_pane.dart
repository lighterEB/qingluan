import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'resource_models.dart';
import 'resources_provider.dart';

/// 扩展管理面板：技能、扩展与扩展包的真实发现、导入、启停与重载。
class ResourcesPane extends ConsumerWidget {
  const ResourcesPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = Theme.of(context).extension<QingluanSurfaceColors>()!;
    final state = ref.watch(resourcesProvider);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.settingsResources,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            TextButton.icon(
              onPressed: () => _reload(context, ref),
              icon: const Icon(LucideIcons.refreshCcw, size: 16),
              label: Text(l10n.resourceReload),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: () => _openInstall(context),
              icon: const Icon(LucideIcons.packagePlus, size: 16),
              label: Text(l10n.resourceInstall),
            ),
          ],
        ),
        if (state.reloadMessage != null) ...[
          const SizedBox(height: 8),
          Text(
            state.reloadMessage!.startsWith('busy:')
                ? l10n.resourceReloadBusy(
                    int.tryParse(state.reloadMessage!.split(':').last) ?? 0,
                  )
                : l10n.resourceReloadDone,
            style: TextStyle(fontSize: 12.5, color: surfaces.inkSecondary),
          ),
        ],
        const SizedBox(height: 16),
        if (state.loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          _ResourceSection(
            title: l10n.resourcePackages,
            empty: l10n.resourceEmpty,
            children: [
              for (final item in state.catalog.packages)
                _PackageTile(
                  item: item,
                  onRemove: () => _confirmRemove(context, ref, item),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _ResourceSection(
            title: l10n.resourceSkills,
            empty: l10n.resourceEmpty,
            children: [
              for (final item in state.catalog.skills)
                _ResourceTile(
                  item: item,
                  onToggle: (enabled) => ref
                      .read(resourcesProvider.notifier)
                      .toggle(item: item, enabled: enabled),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _ResourceSection(
            title: l10n.resourceExtensions,
            empty: l10n.resourceEmpty,
            children: [
              for (final item in state.catalog.extensions)
                _ResourceTile(
                  item: item,
                  onToggle: (enabled) => ref
                      .read(resourcesProvider.notifier)
                      .toggle(item: item, enabled: enabled),
                ),
            ],
          ),
          if (state.catalog.diagnostics.isNotEmpty) ...[
            const SizedBox(height: 16),
            _DiagnosticsCard(items: state.catalog.diagnostics),
          ],
        ],
      ],
    );
  }

  Future<void> _reload(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(resourcesProvider.notifier).reload();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Future<void> _openInstall(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (context) => const _InstallPackageDialog(),
    );
  }

  Future<void> _confirmRemove(
    BuildContext context,
    WidgetRef ref,
    InstalledPackage item,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.resourceRemoveTitle),
        content: Text(l10n.resourceRemoveDesc),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.resourceCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.resourceRemove),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref
          .read(resourcesProvider.notifier)
          .remove(source: item.source, scope: item.scope);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }
}

class _ResourceSection extends StatelessWidget {
  const _ResourceSection({
    required this.title,
    required this.empty,
    required this.children,
  });

  final String title;
  final String empty;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final surfaces = Theme.of(context).extension<QingluanSurfaceColors>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        if (children.isEmpty)
          Text(
            empty,
            style: TextStyle(fontSize: 12.5, color: surfaces.inkMuted),
          )
        else
          Material(
            color: surfaces.subtle,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(QingluanRadius.xl),
              side: BorderSide(color: surfaces.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(children: children),
          ),
      ],
    );
  }
}

class _ResourceTile extends StatelessWidget {
  const _ResourceTile({required this.item, required this.onToggle});

  final ResourceItem item;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = Theme.of(context).extension<QingluanSurfaceColors>()!;
    final scopeLabel = item.scope == 'workspace'
        ? l10n.resourceScopeWorkspace
        : l10n.resourceScopeUser;
    return SwitchListTile(
      dense: true,
      value: item.enabled,
      onChanged: onToggle,
      title: Text(item.name),
      subtitle: Text(
        '${item.description} · $scopeLabel · ${item.source}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, color: surfaces.inkSecondary),
      ),
    );
  }
}

class _PackageTile extends StatelessWidget {
  const _PackageTile({required this.item, required this.onRemove});

  final InstalledPackage item;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = Theme.of(context).extension<QingluanSurfaceColors>()!;
    final scopeLabel = item.scope == 'workspace'
        ? l10n.resourceScopeWorkspace
        : l10n.resourceScopeUser;
    return ListTile(
      dense: true,
      leading: const Icon(LucideIcons.package, size: 18),
      title: Text(item.source, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${item.installedPath ?? item.source} · $scopeLabel',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, color: surfaces.inkSecondary),
      ),
      trailing: TextButton(
        onPressed: onRemove,
        child: Text(l10n.resourceRemove),
      ),
    );
  }
}

class _DiagnosticsCard extends StatelessWidget {
  const _DiagnosticsCard({required this.items});

  final List<ResourceDiagnostic> items;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = Theme.of(context).extension<QingluanSurfaceColors>()!;
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: surfaces.subtle,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        side: BorderSide(color: surfaces.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(LucideIcons.triangleAlert, size: 16, color: scheme.error),
                const SizedBox(width: 8),
                Text(
                  l10n.resourceLoadError,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  item.path == null
                      ? item.message
                      : '${item.message} · ${item.path}',
                  style: TextStyle(fontSize: 12, color: surfaces.inkSecondary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _InstallPackageDialog extends ConsumerStatefulWidget {
  const _InstallPackageDialog();

  @override
  ConsumerState<_InstallPackageDialog> createState() =>
      _InstallPackageDialogState();
}

class _InstallPackageDialogState extends ConsumerState<_InstallPackageDialog> {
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
          child: Text(l10n.resourceCancel),
        ),
        FilledButton(
          onPressed: _saving ? null : _install,
          child: Text(l10n.resourceConfirm),
        ),
      ],
    );
  }
}
