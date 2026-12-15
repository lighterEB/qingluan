import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'settings_models.dart';

class DirectoryModelList extends StatefulWidget {
  const DirectoryModelList({
    super.key,
    required this.models,
    required this.selected,
    required this.enabled,
    required this.onChanged,
  });
  final List<DiscoveredModel> models;
  final Set<String> selected;
  final bool enabled;
  final void Function(Iterable<String> ids, bool selected) onChanged;
  @override
  State<DirectoryModelList> createState() => _DirectoryModelListState();
}

class _DirectoryModelListState extends State<DirectoryModelList> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final visible = widget.models
        .where(
          (m) =>
              m.name.toLowerCase().contains(_query) ||
              m.id.toLowerCase().contains(_query),
        )
        .toList(growable: false);
    final canChange = widget.enabled && visible.isNotEmpty;
    final ids = visible.map((m) => m.id);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.models.length > 5)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextField(
              enabled: widget.enabled,
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: l10n.searchModels,
                prefixIcon: const Icon(LucideIcons.search, size: 16),
              ),
            ),
          ),
        Row(
          children: [
            TextButton(
              onPressed: canChange ? () => widget.onChanged(ids, true) : null,
              child: Text(
                _query.isEmpty
                    ? l10n.selectAllDiscoveredModels
                    : l10n.selectMatchingModels,
              ),
            ),
            TextButton(
              onPressed: canChange ? () => widget.onChanged(ids, false) : null,
              child: Text(
                _query.isEmpty
                    ? l10n.clearDiscoveredModelsSelection
                    : l10n.clearMatchingModels,
              ),
            ),
            const Spacer(),
            Text(
              l10n.selectedModelCount(widget.selected.length),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        if (visible.isEmpty)
          Text(l10n.noMatchingModels)
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 180),
            child: ListView.builder(
              key: ValueKey(_query),
              primary: false,
              shrinkWrap: true,
              itemCount: visible.length,
              itemBuilder: (context, index) {
                final model = visible[index];
                return CheckboxListTile(
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  contentPadding: EdgeInsets.zero,
                  title: Row(
                    children: [
                      Flexible(
                        child: Tooltip(
                          message: model.name,
                          child: Text(
                            model.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      if (model.name != model.id) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Tooltip(
                            message: model.id,
                            child: Text(
                              model.id,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: context.surfaces.inkSecondary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  value: widget.selected.contains(model.id),
                  onChanged: widget.enabled
                      ? (value) => widget.onChanged([model.id], value == true)
                      : null,
                );
              },
            ),
          ),
      ],
    );
  }
}
