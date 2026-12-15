import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';

import 'theme_picker.dart';

class AppearancePane extends ConsumerWidget {
  const AppearancePane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final surfaces = context.surfaces;
    final appearance = ref.watch(appearanceProvider);
    final notifier = ref.read(appearanceProvider.notifier);
    final divider = Divider(height: 1, color: surfaces.border);
    final rowShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(QingluanRadius.md),
    );
    final descriptionStyle = theme.textTheme.bodySmall?.copyWith(
      color: surfaces.inkSecondary,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 24),
            children: [
              Text(l10n.settingsAppearance, style: theme.textTheme.titleLarge),
              const SizedBox(height: 20),
              Text(l10n.themeModeLabel, style: theme.textTheme.titleSmall),
              const SizedBox(height: 10),
              ThemePicker(
                value: appearance.themeMode,
                onChanged: (value) =>
                    notifier.update(appearance.copyWith(themeMode: value)),
              ),
              const SizedBox(height: 24),
              divider,
              SwitchListTile(
                shape: rowShape,
                hoverColor: surfaces.hover,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                minTileHeight: 68,
                title: Text(
                  l10n.compactModeLabel,
                  style: theme.textTheme.titleSmall,
                ),
                subtitle: Text(l10n.compactModeDesc, style: descriptionStyle),
                value: appearance.compactMode,
                onChanged: (value) =>
                    notifier.update(appearance.copyWith(compactMode: value)),
              ),
              divider,
              SwitchListTile(
                shape: rowShape,
                hoverColor: surfaces.hover,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                minTileHeight: 68,
                title: Text(
                  l10n.showThinkingLabel,
                  style: theme.textTheme.titleSmall,
                ),
                subtitle: Text(l10n.showThinkingDesc, style: descriptionStyle),
                value: appearance.showThinking,
                onChanged: (value) =>
                    notifier.update(appearance.copyWith(showThinking: value)),
              ),
              divider,
              _FontSizePicker(
                label: l10n.fontSizeLabel,
                description: l10n.fontSizeDesc,
                options: {
                  13: l10n.fontSizeSmall,
                  14: l10n.fontSizeMedium,
                  15: l10n.fontSizeLarge,
                },
                value: appearance.chatFontSize,
                onChanged: (value) =>
                    notifier.update(appearance.copyWith(chatFontSize: value)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FontSizePicker extends StatelessWidget {
  const _FontSizePicker({
    required this.label,
    required this.description,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String description;
  final Map<double, String> options;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = context.surfaces;
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.titleSmall),
        const SizedBox(height: QingluanSpacing.xs),
        Text(
          description,
          style: theme.textTheme.bodySmall?.copyWith(
            color: surfaces.inkSecondary,
          ),
        ),
      ],
    );
    final control = SegmentedButton<double>(
      segments: [
        for (final option in options.entries)
          ButtonSegment<double>(value: option.key, label: Text(option.value)),
      ],
      selected: {value},
      showSelectedIcon: false,
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(0, 30)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 12),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(QingluanRadius.sm),
          ),
        ),
        side: WidgetStatePropertyAll(BorderSide(color: surfaces.borderStrong)),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? surfaces.selected
              : surfaces.sheet,
        ),
        foregroundColor: WidgetStatePropertyAll(surfaces.ink),
      ),
      onSelectionChanged: (values) => onChanged(values.single),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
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
              const SizedBox(width: 16),
              control,
            ],
          );
        },
      ),
    );
  }
}
