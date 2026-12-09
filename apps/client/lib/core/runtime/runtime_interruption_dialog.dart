import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../l10n/generated/app_localizations.dart';
import 'runtime_providers.dart';

enum RuntimeInterruption { exit, restart }

Future<bool> interruptRuntime(
  BuildContext context,
  WidgetRef ref,
  RuntimeInterruption action,
) => ref
    .read(runtimeControllerProvider.notifier)
    .requestInterruption(
      restart: action == RuntimeInterruption.restart,
      connectedApi: ref.read(runtimeApiProvider),
      confirm: (activeTasks) async =>
          context.mounted && await _confirm(context, action, activeTasks),
    );

Future<bool> _confirm(
  BuildContext context,
  RuntimeInterruption action,
  int? activeTasks,
) async {
  final l10n = AppLocalizations.of(context)!;
  final exiting = action == RuntimeInterruption.exit;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return QingluanAlertDialog(
        title: Text(
          exiting ? l10n.exitDuringRunTitle : l10n.restartDuringRunTitle,
        ),
        content: Text(
          activeTasks == null
              ? l10n.runtimeInterruptionUnknown
              : l10n.runtimeInterruptionActive,
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.returnToApp),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(exiting ? l10n.stopAndExit : l10n.stopAndRestart),
          ),
        ],
      );
    },
  );
  return confirmed == true;
}
