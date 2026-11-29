import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';

/// 外观设置面板。
class AppearancePane extends ConsumerWidget {
  const AppearancePane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = Theme.of(context).extension<QingluanSurfaceColors>()!;
    final appearance = ref.watch(appearanceProvider);
    final notifier = ref.read(appearanceProvider.notifier);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          l10n.settingsAppearance,
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        _SettingCard(
          surfaces: surfaces,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.themeModeLabel,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 12),
              SegmentedButton<ThemeMode>(
                segments: [
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.system,
                    label: Text(l10n.themeSystem),
                  ),
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.light,
                    label: Text(l10n.themeLight),
                  ),
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.dark,
                    label: Text(l10n.themeDark),
                  ),
                ],
                selected: {appearance.themeMode},
                onSelectionChanged: (values) {
                  if (values.isEmpty) return;
                  notifier.update(appearance.copyWith(themeMode: values.first));
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _SettingCard(
          surfaces: surfaces,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.compactModeLabel),
            subtitle: Text(
              l10n.compactModeDesc,
              style: TextStyle(color: surfaces.inkSecondary),
            ),
            value: appearance.compactMode,
            onChanged: (value) {
              notifier.update(appearance.copyWith(compactMode: value));
            },
          ),
        ),
        const SizedBox(height: 16),
        _SettingCard(
          surfaces: surfaces,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.showThinkingLabel),
            subtitle: Text(
              l10n.showThinkingDesc,
              style: TextStyle(color: surfaces.inkSecondary),
            ),
            value: appearance.showThinking,
            onChanged: (value) {
              notifier.update(appearance.copyWith(showThinking: value));
            },
          ),
        ),
        const SizedBox(height: 16),
        _SettingCard(
          surfaces: surfaces,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.fontSizeLabel,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 12),
              SegmentedButton<double>(
                segments: [
                  ButtonSegment<double>(
                    value: 13.0,
                    label: Text(l10n.fontSizeSmall),
                  ),
                  ButtonSegment<double>(
                    value: 14.0,
                    label: Text(l10n.fontSizeMedium),
                  ),
                  ButtonSegment<double>(
                    value: 15.0,
                    label: Text(l10n.fontSizeLarge),
                  ),
                ],
                selected: {appearance.chatFontSize},
                onSelectionChanged: (values) {
                  if (values.isEmpty) return;
                  notifier.update(
                    appearance.copyWith(chatFontSize: values.first),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingCard extends StatelessWidget {
  const _SettingCard({required this.surfaces, required this.child});

  final QingluanSurfaceColors surfaces;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: surfaces.subtle,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        side: BorderSide(color: surfaces.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}
