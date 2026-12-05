import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'session_models.dart';

({String label, Color color, IconData icon}) sessionStatusStyle(
  BuildContext context,
  SessionRunStatus status,
) {
  final l10n = AppLocalizations.of(context)!;
  final scheme = Theme.of(context).colorScheme;
  final surfaces = context.surfaces;
  final (label, color, icon) = switch (status) {
    SessionRunStatus.running => (
      l10n.statusRunning,
      scheme.primary,
      LucideIcons.play,
    ),
    SessionRunStatus.waitingApproval => (
      l10n.statusWaitingApproval,
      scheme.tertiary,
      LucideIcons.bellRing,
    ),
    SessionRunStatus.stopping => (
      l10n.statusStopping,
      scheme.primary,
      LucideIcons.circleStop,
    ),
    SessionRunStatus.stopped => (
      l10n.statusStopped,
      surfaces.inkMuted,
      LucideIcons.square,
    ),
    SessionRunStatus.completed => (
      l10n.statusCompleted,
      surfaces.success,
      LucideIcons.circleCheck,
    ),
    SessionRunStatus.failed => (
      l10n.statusFailed,
      scheme.error,
      LucideIcons.circleAlert,
    ),
    SessionRunStatus.idle => (
      l10n.statusIdle,
      surfaces.inkMuted,
      LucideIcons.messageSquare,
    ),
  };
  return (label: label, color: color, icon: icon);
}
