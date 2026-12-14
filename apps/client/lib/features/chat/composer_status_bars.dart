import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';

class ComposerNoModelNotice extends StatelessWidget {
  const ComposerNoModelNotice({super.key, this.unavailableSelection = false});

  final bool unavailableSelection;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: surfaces.subtle,
        borderRadius: BorderRadius.circular(QingluanRadius.md),
        border: Border.all(color: surfaces.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              unavailableSelection
                  ? l10n.modelUnavailableNotice
                  : l10n.noModelNotice,
              style: TextStyle(fontSize: 12, color: surfaces.inkSecondary),
            ),
          ),
          TextButton(
            onPressed: () => context.go(
              unavailableSelection
                  ? '/settings?section=models'
                  : '/settings?section=providers',
            ),
            child: Text(
              unavailableSelection
                  ? l10n.settingsModels
                  : l10n.configureProviders,
            ),
          ),
        ],
      ),
    );
  }
}

class ComposerArchivedReadOnlyBar extends StatelessWidget {
  const ComposerArchivedReadOnlyBar({super.key, required this.onRestore});

  final VoidCallback? onRestore;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: conversationContentMaxWidth),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: surfaces.sheet,
          borderRadius: BorderRadius.circular(QingluanRadius.xl),
          border: Border.all(color: surfaces.borderStrong),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                l10n.archivedReadOnlyNotice,
                style: TextStyle(color: surfaces.inkSecondary),
              ),
            ),
            const SizedBox(width: 12),
            OutlinedButton(onPressed: onRestore, child: Text(l10n.restoreChat)),
          ],
        ),
      ),
    );
  }
}
