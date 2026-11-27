import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/runtime/runtime_models.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../inspector/inspector_panel.dart';
import '../inspector/inspector_provider.dart';
import '../session/session_models.dart';
import '../session/session_provider.dart';
import '../session/sidebar.dart';
import '../session/sidebar_dialogs.dart';
import '../workspace/workspace_provider.dart';
import '../workspace/workspace_trust_banner.dart';
import 'chat_provider.dart';
import 'composer.dart';
import 'launch_pad.dart';
import 'message_timeline.dart';

class WorkbenchScreen extends ConsumerWidget {
  const WorkbenchScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final runtimeState = ref.watch(runtimeControllerProvider);
    final sessionsState = ref.watch(sessionsProvider);
    final chatState = ref.watch(chatProvider);
    final inspectorState = ref.watch(inspectorProvider);
    final session = sessionsState.selectedSession;

    return Scaffold(
      backgroundColor: surfaces.chrome,
      body: Row(
        children: [
          if (!sessionsState.sidebarCollapsed) const WorkbenchSidebar(),
          Expanded(
            child: Container(
              color: surfaces.sheet,
              child: Column(
                children: [
                  _buildTopBar(context, ref, l10n, sessionsState, session),
                  _buildRuntimeBanner(context, ref, l10n, runtimeState),
                  const WorkspaceTrustBanner(),
                  if (session != null && session.workspaceMissing)
                    _buildMissingWorkspaceBanner(context, ref, l10n, session),
                  Expanded(
                    child: session == null
                        ? const LaunchPad()
                        : Stack(
                            children: [
                              Positioned.fill(
                                child: MessageTimeline(
                                  sessionId: session.id,
                                  chatState: chatState.forSession(session.id),
                                  connected: runtimeState.isConnected,
                                ),
                              ),
                              Align(
                                alignment: Alignment.bottomCenter,
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    0,
                                    20,
                                    16,
                                  ),
                                  child: ChatComposer(selectedSession: session),
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
          if (sessionsState.inspectorOpen) ...[
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragUpdate: (details) {
                ref
                    .read(inspectorProvider.notifier)
                    .setWidth(inspectorState.width - details.delta.dx);
              },
              child: MouseRegion(
                cursor: SystemMouseCursors.resizeColumn,
                child: Container(width: 4, color: surfaces.border),
              ),
            ),
            const InspectorPanel(),
          ],
        ],
      ),
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    SessionsState sessionsState,
    SessionSummary? session,
  ) {
    final surfaces = context.surfaces;
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: surfaces.sheet,
        border: Border(bottom: BorderSide(color: surfaces.border)),
      ),
      child: Row(
        children: [
          if (sessionsState.sidebarCollapsed)
            IconButton(
              iconSize: 18,
              tooltip: l10n.expandSidebar,
              icon: const Icon(Icons.menu_open),
              onPressed: () =>
                  ref.read(sessionsProvider.notifier).toggleSidebar(),
            ),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    session?.title ?? l10n.newChat,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: surfaces.ink,
                    ),
                  ),
                ),
                if (session != null) ...[
                  const SizedBox(width: 8),
                  _StatusChip(status: session.status),
                ],
              ],
            ),
          ),
          IconButton(
            iconSize: 18,
            tooltip: l10n.toggleInspector,
            isSelected: sessionsState.inspectorOpen,
            icon: const Icon(Icons.view_sidebar_outlined),
            onPressed: () {
              final next = !sessionsState.inspectorOpen;
              ref.read(sessionsProvider.notifier).setInspectorOpen(next);
              if (next) {
                ref.read(inspectorProvider.notifier).refreshActiveTab();
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRuntimeBanner(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    RuntimeConnectionState runtimeState,
  ) {
    if (runtimeState.phase == RuntimeConnectionPhase.connected) {
      return const SizedBox.shrink();
    }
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
            Icons.warning_amber_rounded,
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

  Widget _buildMissingWorkspaceBanner(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    SessionSummary session,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: scheme.tertiaryContainer,
      child: Row(
        children: [
          Icon(
            Icons.folder_off_outlined,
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

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final SessionRunStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final (label, color) = switch (status) {
      SessionRunStatus.running => (l10n.statusRunning, scheme.primary),
      SessionRunStatus.waitingApproval => (
        l10n.statusWaitingApproval,
        scheme.tertiary,
      ),
      SessionRunStatus.stopping => (l10n.statusStopping, scheme.primary),
      SessionRunStatus.stopped => (l10n.statusStopped, surfaces.inkMuted),
      SessionRunStatus.completed => (l10n.statusCompleted, surfaces.success),
      SessionRunStatus.failed => (l10n.statusFailed, scheme.error),
      SessionRunStatus.idle => (l10n.statusIdle, surfaces.inkMuted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: surfaces.subtle,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: surfaces.border),
      ),
      child: Text(label, style: TextStyle(fontSize: 11, color: color)),
    );
  }
}
