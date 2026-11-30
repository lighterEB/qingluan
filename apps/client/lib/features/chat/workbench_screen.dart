import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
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
import 'timeline_scroll_state.dart';
import 'chat_provider.dart';
import 'composer.dart';
import 'launch_pad.dart';
import 'message_timeline.dart';

class WorkbenchScreen extends ConsumerWidget {
  const WorkbenchScreen({super.key});

  static const _sidebarWidth = 252.0;
  static const _inspectorResizeHandleWidth = 4.0;
  static const _minimumStageWidth = 500.0;
  static const _minimumInspectorWidth = 300.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final runtimeState = ref.watch(runtimeControllerProvider);
    final sessionsState = ref.watch(sessionsProvider);
    final chatState = ref.watch(chatProvider);
    final inspectorState = ref.watch(inspectorProvider);
    final awayFromBottom = ref.watch(timelineAwayFromBottomProvider);
    final session = sessionsState.selectedSession;

    return Scaffold(
      backgroundColor: surfaces.chrome,
      body: LayoutBuilder(
        builder: (context, constraints) => _buildWorkbenchColumns(
          context,
          ref,
          constraints.maxWidth,
          l10n,
          runtimeState,
          sessionsState,
          chatState,
          inspectorState,
          awayFromBottom,
          session,
        ),
      ),
    );
  }

  Widget _buildWorkbenchColumns(
    BuildContext context,
    WidgetRef ref,
    double availableWidth,
    AppLocalizations l10n,
    RuntimeConnectionState runtimeState,
    SessionsState sessionsState,
    ChatState chatState,
    InspectorState inspectorState,
    bool awayFromBottom,
    SessionSummary? session,
  ) {
    final surfaces = context.surfaces;
    final sidebarWidth = sessionsState.sidebarCollapsed ? 0.0 : _sidebarWidth;
    final maxInspectorWidth =
        availableWidth -
        sidebarWidth -
        _inspectorResizeHandleWidth -
        _minimumStageWidth;
    final showInspector =
        sessionsState.inspectorOpen &&
        maxInspectorWidth >= _minimumInspectorWidth;
    final renderedInspectorWidth = inspectorState.width < maxInspectorWidth
        ? inspectorState.width
        : maxInspectorWidth;
    final canOpenInspector =
        maxInspectorWidth + sidebarWidth >= _minimumInspectorWidth;

    void toggleInspector() {
      final sessions = ref.read(sessionsProvider.notifier);
      if (!showInspector && maxInspectorWidth < _minimumInspectorWidth) {
        sessions.toggleSidebar();
      }
      sessions.setInspectorOpen(!showInspector);
      if (!showInspector) {
        ref.read(inspectorProvider.notifier).refreshActiveTab();
      }
    }

    return Row(
      children: [
        if (!sessionsState.sidebarCollapsed) const WorkbenchSidebar(),
        Expanded(
          child: _buildMainStage(
            context,
            ref,
            l10n,
            runtimeState,
            sessionsState,
            chatState,
            awayFromBottom,
            session,
            showInspector: showInspector,
            onToggleInspector: canOpenInspector ? toggleInspector : null,
          ),
        ),
        if (showInspector) ...[
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragUpdate: (details) {
              ref
                  .read(inspectorProvider.notifier)
                  .setWidth(renderedInspectorWidth - details.delta.dx);
            },
            child: MouseRegion(
              cursor: SystemMouseCursors.resizeColumn,
              child: Container(
                width: _inspectorResizeHandleWidth,
                color: surfaces.border,
              ),
            ),
          ),
          SizedBox(
            width: renderedInspectorWidth,
            child: const InspectorPanel(),
          ),
        ],
      ],
    );
  }

  Widget _buildMainStage(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    RuntimeConnectionState runtimeState,
    SessionsState sessionsState,
    ChatState chatState,
    bool awayFromBottom,
    SessionSummary? session, {
    required bool showInspector,
    required VoidCallback? onToggleInspector,
  }) {
    return Container(
      color: context.surfaces.sheet,
      child: Column(
        children: [
          _buildTopBar(
            context,
            ref,
            l10n,
            sessionsState,
            session,
            showInspector: showInspector,
            onToggleInspector: onToggleInspector,
          ),
          _buildRuntimeBanner(context, ref, l10n, runtimeState),
          const WorkspaceTrustBanner(),
          if (session != null && session.workspaceMissing)
            _buildMissingWorkspaceBanner(context, ref, l10n, session),
          Expanded(
            child: session == null
                ? const LaunchPad()
                : _buildConversationStage(
                    context,
                    ref,
                    session,
                    chatState,
                    runtimeState.isConnected,
                    awayFromBottom,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildConversationStage(
    BuildContext context,
    WidgetRef ref,
    SessionSummary session,
    ChatState chatState,
    bool connected,
    bool awayFromBottom,
  ) {
    final surfaces = context.surfaces;
    final l10n = AppLocalizations.of(context)!;
    return Stack(
      children: [
        Positioned.fill(
          child: MessageTimeline(
            sessionId: session.id,
            chatState: chatState.forSession(session.id),
            connected: connected,
          ),
        ),
        // 输入区：渐变层必须紧贴 composer 上沿，否则会被 composer 遮挡。
        // 底部整块使用不透明表面色，避免时间线内容从 composer 下方的留白透出。
        Align(
          alignment: Alignment.bottomCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (awayFromBottom)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: FilledButton.tonalIcon(
                    key: const Key('timeline_back_to_bottom'),
                    onPressed: () => ref
                        .read(timelineScrollCommandProvider.notifier)
                        .trigger(session.id),
                    icon: const Icon(LucideIcons.arrowDown, size: 15),
                    label: Text(l10n.scrollToBottom),
                  ),
                ),
              // 离开底部时，在输入区上方渐隐消息内容。
              IgnorePointer(
                child: AnimatedOpacity(
                  key: const Key('timeline_fade_gradient'),
                  opacity: awayFromBottom ? 1 : 0,
                  duration: QingluanMotion.standard,
                  curve: QingluanMotion.easing,
                  child: Container(
                    height: 96,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          surfaces.sheet.withValues(alpha: 0),
                          surfaces.sheet.withValues(alpha: 0.64),
                          surfaces.sheet,
                        ],
                        stops: const [0, 0.28, 0.74],
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                width: double.infinity,
                color: surfaces.sheet,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: ChatComposer(selectedSession: session),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    SessionsState sessionsState,
    SessionSummary? session, {
    required bool showInspector,
    required VoidCallback? onToggleInspector,
  }) {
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
              icon: const Icon(LucideIcons.panelLeftOpen),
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
            isSelected: showInspector,
            icon: const Icon(LucideIcons.panelRight),
            onPressed: onToggleInspector,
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

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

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
