import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/tokens.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'install_package_dialog.dart';
import 'resource_models.dart';
import 'resources_provider.dart';

/// 扩展管理面板：技能、扩展与扩展包的真实发现、导入、启停与重载。
class ResourcesPane extends ConsumerWidget {
  const ResourcesPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final state = ref.watch(resourcesProvider);
    final enabled =
        ref.watch(runtimeApiProvider) != null &&
        !state.mutating &&
        !state.loading;

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.settingsResources,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            TextButton.icon(
              onPressed: enabled ? () => _reload(context, ref) : null,
              icon: const Icon(LucideIcons.refreshCcw, size: 16),
              label: Text(l10n.resourceReload),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: enabled ? () => _openInstall(context) : null,
              icon: const Icon(LucideIcons.packagePlus, size: 16),
              label: Text(l10n.resourceInstall),
            ),
          ],
        ),
        Column(
          key: const ValueKey('resource-status'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (state.mutating) const LinearProgressIndicator(),
            if (state.pendingReload) ...[
              const SizedBox(height: 8),
              Text(
                l10n.resourcePendingReload,
                style: TextStyle(fontSize: 12.5, color: surfaces.inkSecondary),
              ),
            ],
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
          ],
        ),
        const SizedBox(height: 16),
        if (state.loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          _ResourceSection(
            key: const ValueKey('packages'),
            title: l10n.resourcePackages,
            empty: l10n.resourceEmpty,
            children: [
              for (final item in state.catalog.packages)
                _PackageTile(
                  key: ValueKey((item.scope, item.source)),
                  item: item,
                  resources:
                      [...state.catalog.skills, ...state.catalog.extensions]
                          .where(
                            (resource) =>
                                resource.origin == 'package' &&
                                resource.source == item.source &&
                                resource.scope == item.scope,
                          )
                          .toList(),
                  onRemove: enabled
                      ? () => _confirmRemove(context, ref, item)
                      : null,
                  onToggle: enabled
                      ? (resource, value) =>
                            _toggle(context, ref, resource, value)
                      : null,
                ),
            ],
          ),
          const SizedBox(height: 16),
          _ResourceSection(
            key: const ValueKey('skills'),
            title: l10n.resourceSkills,
            empty: l10n.resourceEmpty,
            children: [
              for (final item in state.catalog.skills.where(
                (item) => !_isPackaged(state.catalog, item),
              ))
                _ResourceTile(
                  item: item,
                  onToggle: enabled && item.origin != 'builtin'
                      ? (value) => _toggle(context, ref, item, value)
                      : null,
                ),
            ],
          ),
          const SizedBox(height: 16),
          _ResourceSection(
            key: const ValueKey('extensions'),
            title: l10n.resourceExtensions,
            empty: l10n.resourceEmpty,
            children: [
              for (final item in state.catalog.extensions.where(
                (item) => !_isPackaged(state.catalog, item),
              ))
                _ResourceTile(
                  item: item,
                  onToggle: enabled && item.origin != 'builtin'
                      ? (value) => _toggle(context, ref, item, value)
                      : null,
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

  bool _isPackaged(ResourceCatalog catalog, ResourceItem resource) =>
      resource.origin == 'package' &&
      catalog.packages.any(
        (item) =>
            item.source == resource.source && item.scope == resource.scope,
      );

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    ResourceItem item,
    bool enabled,
  ) async {
    try {
      await ref
          .read(resourcesProvider.notifier)
          .toggle(item: item, enabled: enabled);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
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
      builder: (context) => const InstallPackageDialog(),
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
      builder: (context) => QingluanAlertDialog(
        title: Text(l10n.resourceRemoveTitle),
        content: Text(
          [
            l10n.resourceRemoveDesc,
            if (item.referencingAssistants.isNotEmpty)
              '${l10n.resourceReferencingAssistants}：${item.referencingAssistants.join('、')}',
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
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
    super.key,
    required this.title,
    required this.empty,
    required this.children,
  });

  final String title;
  final String empty;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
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
  final ValueChanged<bool>? onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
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
  const _PackageTile({
    super.key,
    required this.item,
    required this.resources,
    required this.onRemove,
    required this.onToggle,
  });

  final InstalledPackage item;
  final List<ResourceItem> resources;
  final VoidCallback? onRemove;
  final void Function(ResourceItem, bool)? onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scopeLabel = item.scope == 'workspace'
        ? l10n.resourceScopeWorkspace
        : l10n.resourceScopeUser;
    return ExpansionTile(
      key: PageStorageKey((item.scope, item.source)),
      dense: true,
      leading: const Icon(LucideIcons.package, size: 18),
      title: Text(item.source, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          scopeLabel,
          if (item.version != null) item.version!,
          item.installedPath ?? l10n.resourcePackageMissing,
        ].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, color: surfaces.inkSecondary),
      ),
      children: [
        for (final resource in resources)
          _ResourceTile(
            item: resource,
            onToggle: onToggle == null
                ? null
                : (value) => onToggle!(resource, value),
          ),
        ListTile(
          dense: true,
          title: item.referencingAssistants.isEmpty
              ? null
              : Text(
                  '${l10n.resourceReferencingAssistants}：${item.referencingAssistants.join('、')}',
                ),
          trailing: TextButton(
            onPressed: onRemove,
            child: Text(l10n.resourceRemove),
          ),
        ),
      ],
    );
  }
}

class _DiagnosticsCard extends StatelessWidget {
  const _DiagnosticsCard({required this.items});

  final List<ResourceDiagnostic> items;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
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
