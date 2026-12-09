import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/runtime/runtime_providers.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'install_package_dialog.dart';
import 'resource_models.dart';
import 'resource_tiles.dart';
import 'resources_provider.dart';

/// 扩展管理面板：技能、扩展与扩展包的真实发现、导入、启停与重载。
class ResourcesPane extends ConsumerStatefulWidget {
  const ResourcesPane({super.key});

  @override
  ConsumerState<ResourcesPane> createState() => _ResourcesPaneState();
}

class _ResourcesPaneState extends ConsumerState<ResourcesPane> {
  String _query = '';
  String _scope = 'all';

  bool _matchesScope(String scope, {bool builtin = false}) =>
      _scope == 'all' ||
      (_scope == 'builtin' ? builtin : !builtin && scope == _scope);

  bool _matchesText(Iterable<String> values) =>
      _query.isEmpty ||
      values.any((value) => value.toLowerCase().contains(_query));

  bool _matchesResource(ResourceItem item) =>
      _matchesScope(
        item.scope,
        builtin: item.origin == 'builtin' || item.source == 'builtin',
      ) &&
      _matchesText([
        item.name,
        item.description,
        item.source,
        item.path,
        ...item.referencingAssistants,
      ]);

  List<ResourceItem> _packageResources(
    ResourceCatalog catalog,
    InstalledPackage package,
  ) => [...catalog.skills, ...catalog.extensions]
      .where(
        (item) =>
            item.origin == 'package' &&
            item.scope == package.scope &&
            item.source == package.source,
      )
      .toList();

  @override
  Widget build(BuildContext context) {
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
        _ResourceFilters(
          scope: _scope,
          onScope: (value) => setState(() => _scope = value),
          onSearch: (value) =>
              setState(() => _query = value.trim().toLowerCase()),
        ),
        const SizedBox(height: 16),
        if (state.loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          ResourceSection(
            key: const ValueKey('packages'),
            title: l10n.resourcePackages,
            empty: l10n.resourceEmpty,
            children: [
              for (final item in state.catalog.packages.where(
                (package) =>
                    _matchesScope(package.scope) &&
                    (_matchesText([
                          package.source,
                          package.installedPath ?? '',
                          package.version ?? '',
                          ...package.referencingAssistants,
                        ]) ||
                        _packageResources(
                          state.catalog,
                          package,
                        ).any(_matchesResource)),
              ))
                PackageTile(
                  key: ValueKey((item.scope, item.source)),
                  item: item,
                  resources: _packageResources(state.catalog, item),
                  expandForSearch: _query.isNotEmpty,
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
          ResourceSection(
            key: const ValueKey('skills'),
            title: l10n.resourceSkills,
            empty: l10n.resourceEmpty,
            children: [
              for (final item in state.catalog.skills.where(
                (item) =>
                    !_isPackaged(state.catalog, item) && _matchesResource(item),
              ))
                ResourceTile(
                  item: item,
                  onToggle:
                      enabled &&
                          item.origin != 'builtin' &&
                          item.source != 'builtin'
                      ? (value) => _toggle(context, ref, item, value)
                      : null,
                  onRemove: enabled && item.removable
                      ? () => _confirmRemoveFile(context, ref, item)
                      : null,
                ),
            ],
          ),
          const SizedBox(height: 16),
          ResourceSection(
            key: const ValueKey('extensions'),
            title: l10n.resourceExtensions,
            empty: l10n.resourceEmpty,
            children: [
              for (final item in state.catalog.extensions.where(
                (item) =>
                    !_isPackaged(state.catalog, item) && _matchesResource(item),
              ))
                ResourceTile(
                  item: item,
                  onToggle:
                      enabled &&
                          item.origin != 'builtin' &&
                          item.source != 'builtin'
                      ? (value) => _toggle(context, ref, item, value)
                      : null,
                  onRemove: enabled && item.removable
                      ? () => _confirmRemoveFile(context, ref, item)
                      : null,
                ),
            ],
          ),
          if (state.catalog.diagnostics.isNotEmpty) ...[
            const SizedBox(height: 16),
            ResourceDiagnosticsCard(items: state.catalog.diagnostics),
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

  Future<void> _confirmRemoveFile(
    BuildContext context,
    WidgetRef ref,
    ResourceItem item,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.resourceRemoveFileTitle),
        content: Text(
          [
            item.name,
            item.path,
            l10n.resourceRemoveFileDesc,
            if (item.referencingAssistants.isNotEmpty)
              '${l10n.resourceReferencingAssistants}：${item.referencingAssistants.join('、')}',
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.resourceRemoveFile),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(resourcesProvider.notifier).removeFile(item);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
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
    if (confirmed != true || !context.mounted) return;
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

class _ResourceFilters extends StatelessWidget {
  const _ResourceFilters({
    required this.scope,
    required this.onScope,
    required this.onSearch,
  });
  final String scope;
  final ValueChanged<String> onScope;
  final ValueChanged<String> onSearch;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        Expanded(
          child: TextField(
            key: const ValueKey('resource-search'),
            onChanged: onSearch,
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(LucideIcons.search, size: 16),
              hintText: l10n.resourceSearch,
            ),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 136,
          child: DropdownButtonFormField<String>(
            initialValue: scope,
            isExpanded: true,
            decoration: const InputDecoration(isDense: true),
            items: [
              DropdownMenuItem(
                value: 'all',
                child: Text(l10n.resourceAllScopes),
              ),
              DropdownMenuItem(
                value: 'user',
                child: Text(l10n.resourceScopeUser),
              ),
              DropdownMenuItem(
                value: 'workspace',
                child: Text(l10n.resourceScopeWorkspace),
              ),
              DropdownMenuItem(
                value: 'builtin',
                child: Text(l10n.resourceBuiltinScope),
              ),
            ],
            onChanged: (value) {
              if (value != null) onScope(value);
            },
          ),
        ),
      ],
    );
  }
}
