import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';

class AppearancePane extends ConsumerWidget {
  const AppearancePane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final surfaces = context.surfaces;
    final appearance = ref.watch(appearanceProvider);
    final notifier = ref.read(appearanceProvider.notifier);
    final rowShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(QingluanRadius.md),
    );
    final divider = Divider(
      height: 1,
      indent: 12,
      endIndent: 12,
      color: surfaces.border,
    );
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: settingsContentMaxWidth),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          children: [
            Text(l10n.settingsAppearance, style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            Material(
              color: surfaces.subtle,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(QingluanRadius.lg),
                side: BorderSide(color: surfaces.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Column(
                  children: [
                    _AppearancePicker<ThemeMode>(
                      label: l10n.themeModeLabel,
                      options: {
                        ThemeMode.system: l10n.themeSystem,
                        ThemeMode.light: l10n.themeLight,
                        ThemeMode.dark: l10n.themeDark,
                      },
                      value: appearance.themeMode,
                      onChanged: (value) => notifier.update(
                        appearance.copyWith(themeMode: value),
                      ),
                    ),
                    divider,
                    SwitchListTile(
                      shape: rowShape,
                      hoverColor: surfaces.hover,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                      ),
                      visualDensity: VisualDensity.compact,
                      title: Text(
                        l10n.compactModeLabel,
                        style: theme.textTheme.titleSmall,
                      ),
                      subtitle: Text(
                        l10n.compactModeDesc,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: surfaces.inkSecondary,
                        ),
                      ),
                      value: appearance.compactMode,
                      onChanged: (value) => notifier.update(
                        appearance.copyWith(compactMode: value),
                      ),
                    ),
                    divider,
                    SwitchListTile(
                      shape: rowShape,
                      hoverColor: surfaces.hover,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                      ),
                      visualDensity: VisualDensity.compact,
                      title: Text(
                        l10n.showThinkingLabel,
                        style: theme.textTheme.titleSmall,
                      ),
                      subtitle: Text(
                        l10n.showThinkingDesc,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: surfaces.inkSecondary,
                        ),
                      ),
                      value: appearance.showThinking,
                      onChanged: (value) => notifier.update(
                        appearance.copyWith(showThinking: value),
                      ),
                    ),
                    divider,
                    _AppearancePicker<double>(
                      label: l10n.fontSizeLabel,
                      options: {
                        13: l10n.fontSizeSmall,
                        14: l10n.fontSizeMedium,
                        15: l10n.fontSizeLarge,
                      },
                      value: appearance.chatFontSize,
                      onChanged: (value) => notifier.update(
                        appearance.copyWith(chatFontSize: value),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppearancePicker<T> extends StatelessWidget {
  const _AppearancePicker({
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final title = Text(label, style: Theme.of(context).textTheme.titleSmall);
    final control = SegmentedButton<T>(
      segments: [
        for (final option in options.entries)
          ButtonSegment<T>(value: option.key, label: Text(option.value)),
      ],
      selected: {value},
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      onSelectionChanged: (values) => onChanged(values.single),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth <
              MediaQuery.textScalerOf(context).scale(420)) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [title, const SizedBox(height: 8), control],
            );
          }
          return Row(
            children: [
              Expanded(child: title),
              control,
            ],
          );
        },
      ),
    );
  }
}
