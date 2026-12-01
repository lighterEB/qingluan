import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/runtime/runtime_models.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import '../session/session_provider.dart';
import '../session/sidebar_dialogs.dart';
import '../workspace/workspace_provider.dart';

class RuntimeStatusBanner extends ConsumerWidget {
  const RuntimeStatusBanner({super.key, required this.runtimeState});

  final RuntimeConnectionState runtimeState;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (runtimeState.phase == RuntimeConnectionPhase.connected) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final text = switch (runtimeState.phase) {
      RuntimeConnectionPhase.starting => l10n.runtimeStartingBanner,
      RuntimeConnectionPhase.reconnecting => l10n.runtimeDisconnectedBanner,
      RuntimeConnectionPhase.error => l10n.runtimeErrorBanner(
        runtimeState.errorMessage ?? '',
      ),
      RuntimeConnectionPhase.connected => '',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: scheme.errorContainer,
      child: Row(
        children: [
          Icon(
            LucideIcons.triangleAlert,
            size: 16,
            color: scheme.onErrorContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12.5, color: scheme.onErrorContainer),
            ),
          ),
          if (runtimeState.phase != RuntimeConnectionPhase.starting)
            FilledButton.tonal(
              onPressed: () =>
                  ref.read(runtimeControllerProvider.notifier).reconnect(),
              child: Text(l10n.reconnect),
            ),
        ],
      ),
    );
  }
}

class MissingWorkspaceBanner extends ConsumerWidget {
  const MissingWorkspaceBanner({super.key, required this.session});

  final SessionSummary session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: scheme.tertiaryContainer,
      child: Row(
        children: [
          Icon(
            LucideIcons.folderX,
            size: 16,
            color: scheme.onTertiaryContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.missingWorkspaceNotice,
              style: TextStyle(
                fontSize: 12.5,
                color: scheme.onTertiaryContainer,
              ),
            ),
          ),
          FilledButton(
            onPressed: () => showContinueInWorkspaceDialog(
              context,
              ref,
              session,
              ref.read(workspacesProvider),
              isMissingRecovery: true,
            ),
            child: Text(l10n.continueInNewDir),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: () =>
                ref.read(sessionsProvider.notifier).startNewDraft(),
            child: Text(l10n.newChat),
          ),
        ],
      ),
    );
  }
}

class SessionStatusChip extends StatelessWidget {
  const SessionStatusChip({super.key, required this.status});

  final SessionRunStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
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
        LucideIcons.circleStop,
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: surfaces.subtle,
        borderRadius: BorderRadius.circular(QingluanRadius.xs),
        border: Border.all(color: surfaces.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 11, color: color)),
        ],
      ),
    );
  }
}
