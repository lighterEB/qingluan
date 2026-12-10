import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';

class ComposerSuggestionItem {
  const ComposerSuggestionItem({
    required this.title,
    this.details,
    this.source,
    this.argHint,
    this.icon,
    this.onSelect,
  });

  final String title;
  final String? details;
  final String? source;
  final String? argHint;
  final IconData? icon;
  final VoidCallback? onSelect;
}

class ComposerSuggestionPanel extends StatelessWidget {
  const ComposerSuggestionPanel({
    super.key,
    required this.scroll,
    required this.selectedKey,
    required this.selected,
    required this.suggestions,
  });

  final ScrollController scroll;
  final GlobalKey selectedKey;
  final ComposerSuggestionItem? selected;
  final List<ComposerSuggestionItem> suggestions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final surfaces = context.surfaces;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(QingluanRadius.lg),
        boxShadow: isDark
            ? QingluanElevation.composerDark
            : QingluanElevation.composer,
      ),
      child: Material(
        color: surfaces.raised,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(QingluanRadius.lg),
          side: BorderSide(color: surfaces.borderStrong),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 224),
          child: SingleChildScrollView(
            controller: scroll,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final item in suggestions)
                  ListTile(
                    key: identical(item, selected) ? selectedKey : null,
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    selected: identical(item, selected),
                    selectedTileColor: surfaces.selected,
                    selectedColor: scheme.primary,
                    leading: item.icon == null
                        ? null
                        : Icon(item.icon, size: 16),
                    title: Row(
                      children: [
                        Flexible(
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (item.argHint case final hint?) ...[
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              hint,
                              style: textTheme.labelSmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ],
                    ),
                    subtitle: item.details == null
                        ? null
                        : Text(
                            item.details!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                    trailing: item.source == null
                        ? null
                        : Text(item.source!, style: textTheme.labelSmall),
                    onTap: item.onSelect,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
