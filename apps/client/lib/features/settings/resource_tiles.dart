import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'resource_models.dart';

class ResourceSection extends StatelessWidget {
  const ResourceSection({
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

class ResourceTile extends StatelessWidget {
  const ResourceTile({
    super.key,
    required this.item,
    required this.onToggle,
    this.onRemove,
  });

  final ResourceItem item;
  final ValueChanged<bool>? onToggle;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scopeLabel = item.scope == 'workspace'
        ? l10n.resourceScopeWorkspace
        : l10n.resourceScopeUser;
    final status = !item.enabled
        ? l10n.resourceDisabled
        : item.loaded == null
        ? l10n.resourceStatusUnknown
        : item.loaded!
        ? (item.kind == 'skill' ? l10n.resourceAvailable : l10n.resourceLoaded)
        : l10n.resourceNotLoaded;
    final detail = [
      if (item.description.isNotEmpty) item.description,
      if (item.origin == 'builtin' || item.source == 'builtin')
        l10n.resourceBuiltinScope
      else
        scopeLabel,
      item.source,
      status,
      if (item.referencingAssistants.isNotEmpty)
        '${l10n.resourceReferencingAssistants}：${item.referencingAssistants.join('、')}',
      item.path,
    ].join(' · ');
    final tile = SwitchListTile(
      dense: true,
      value: item.enabled,
      onChanged: onToggle,
      title: Text(item.name),
      subtitle: Tooltip(
        message: detail,
        child: Text(
          detail,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: surfaces.inkSecondary),
        ),
      ),
    );
    if (!item.removable) return tile;
    return Row(
      children: [
        Expanded(child: tile),
        IconButton(
          tooltip: l10n.resourceRemoveFile,
          icon: const Icon(LucideIcons.trash2, size: 16),
          onPressed: onRemove,
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}

class PackageTile extends StatelessWidget {
  const PackageTile({
    super.key,
    required this.item,
    required this.resources,
    required this.onRemove,
    required this.onToggle,
    this.expandForSearch = false,
  });

  final InstalledPackage item;
  final List<ResourceItem> resources;
  final VoidCallback? onRemove;
  final void Function(ResourceItem, bool)? onToggle;
  final bool expandForSearch;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scopeLabel = item.scope == 'workspace'
        ? l10n.resourceScopeWorkspace
        : l10n.resourceScopeUser;
    return ExpansionTile(
      key: PageStorageKey((item.scope, item.source, expandForSearch)),
      initiallyExpanded: expandForSearch,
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
          ResourceTile(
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

class ResourceDiagnosticsCard extends StatelessWidget {
  const ResourceDiagnosticsCard({super.key, required this.items});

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
