import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/runtime/runtime_models.dart';
import '../../core/runtime/runtime_providers.dart';
import '../inspector/inspector_panel.dart';
import '../inspector/inspector_provider.dart';
import '../session/session_models.dart';
import '../session/session_provider.dart';
import '../session/sidebar.dart';
import '../workspace/workspace_trust_banner.dart';
import 'chat_provider.dart';
import 'conversation_stage.dart';
import 'desktop_commands.dart';
import 'launch_pad.dart';
import 'workbench_banners.dart';
import 'workbench_top_bar.dart';

class WorkbenchScreen extends ConsumerStatefulWidget {
  const WorkbenchScreen({super.key});

  @override
  ConsumerState<WorkbenchScreen> createState() => _WorkbenchScreenState();
}

class _WorkbenchScreenState extends ConsumerState<WorkbenchScreen> {
  static const _sidebarWidth = 252.0;
  static const _inspectorResizeHandleWidth = 4.0;
  static const _minimumStageWidth = 500.0;
  static const _minimumInspectorWidth = 300.0;
  static const _maximumOverlayInspectorWidth = 420.0;
  static const _overlayInset = 12.0;

  final _inspectorToggleFocus = FocusNode();
  final _conversationKey = GlobalKey<ConversationStageState>();

  void _openFind() => _conversationKey.currentState?.openFind();
  FocusNode? _focusBeforeInspector;

  @override
  void dispose() {
    _inspectorToggleFocus.dispose();
    super.dispose();
  }

  void _closeInspector() {
    ref.read(sessionsProvider.notifier).setInspectorOpen(false);
    final previous = _focusBeforeInspector;
    _focusBeforeInspector = null;
    if (previous != null &&
        previous.context?.mounted == true &&
        previous.canRequestFocus) {
      previous.requestFocus();
    } else {
      _inspectorToggleFocus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final runtimeState = ref.watch(runtimeControllerProvider);
    final sessionsState = ref.watch(sessionsProvider);
    final chatState = ref.watch(chatProvider);
    final inspectorState = ref.watch(inspectorProvider);
    final session = sessionsState.selectedSession;

    return Scaffold(
      backgroundColor: surfaces.chrome,
      body: LayoutBuilder(
        builder: (context, constraints) => _buildWorkbenchColumns(
          context,
          ref,
          constraints.maxWidth,
          runtimeState,
          sessionsState,
          chatState,
          inspectorState,
          session,
        ),
      ),
    );
  }

  Widget _buildWorkbenchColumns(
    BuildContext context,
    WidgetRef ref,
    double availableWidth,
    RuntimeConnectionState runtimeState,
    SessionsState sessionsState,
    ChatState chatState,
    InspectorState inspectorState,
    SessionSummary? session,
  ) {
    final surfaces = context.surfaces;
    final sidebarWidth = sessionsState.sidebarCollapsed ? 0.0 : _sidebarWidth;
    final stageInsets = EdgeInsets.fromLTRB(
      sessionsState.sidebarCollapsed ? QingluanSpacing.sm : 0,
      QingluanSpacing.sm,
      QingluanSpacing.sm,
      QingluanSpacing.sm,
    );
    final stageWidth = availableWidth - sidebarWidth - stageInsets.horizontal;
    final maxInspectorWidth =
        stageWidth - _inspectorResizeHandleWidth - _minimumStageWidth;
    final showDockedInspector =
        sessionsState.inspectorOpen &&
        maxInspectorWidth >= _minimumInspectorWidth;
    final showInspectorOverlay =
        sessionsState.inspectorOpen && !showDockedInspector;
    final renderedInspectorWidth = inspectorState.width < maxInspectorWidth
        ? inspectorState.width
        : maxInspectorWidth;
    final overlayInspectorWidth = math.min(
      inspectorState.width,
      math.min(_maximumOverlayInspectorWidth, stageWidth - _overlayInset * 2),
    );
    final canOpenInspector =
        maxInspectorWidth + sidebarWidth >= _minimumInspectorWidth;

    void toggleInspector() {
      if (sessionsState.inspectorOpen) {
        _closeInspector();
        return;
      }
      _focusBeforeInspector = FocusManager.instance.primaryFocus;
      ref.read(sessionsProvider.notifier).setInspectorOpen(true);
      ref.read(inspectorProvider.notifier).refreshActiveTab();
    }

    void openChangesTab() {
      if (sessionsState.inspectorOpen &&
          inspectorState.tab == InspectorTab.changes) {
        _closeInspector();
        return;
      }
      if (!sessionsState.inspectorOpen) {
        _focusBeforeInspector = FocusManager.instance.primaryFocus;
        ref.read(sessionsProvider.notifier).setInspectorOpen(true);
      }
      ref.read(inspectorProvider.notifier).setTab(InspectorTab.changes);
      ref.read(inspectorProvider.notifier).refreshActiveTab();
    }

    final columns = Row(
      children: [
        if (!sessionsState.sidebarCollapsed) const WorkbenchSidebar(),
        Expanded(
          child: _buildMainStage(
            context,
            runtimeState,
            sessionsState,
            chatState,
            inspectorState,
            session,
            inspectorOverlay: showInspectorOverlay
                ? Positioned(
                    top: _overlayInset,
                    right: _overlayInset,
                    bottom: _overlayInset,
                    width: overlayInspectorWidth,
                    child: _InspectorOverlay(
                      key: const Key('inspector_overlay'),
                      width: overlayInspectorWidth,
                      onClose: _closeInspector,
                    ),
                  )
                : null,
            onToggleInspector: canOpenInspector ? toggleInspector : null,
            onOpenChanges: canOpenInspector ? openChangesTab : null,
          ),
        ),
        if (showDockedInspector)
          ..._buildDockedInspector(renderedInspectorWidth, surfaces.border),
      ],
    );
    return DesktopCommands(
      onToggleInspector: canOpenInspector ? toggleInspector : null,
      onFindConversation: session == null ? null : _openFind,
      child: CallbackShortcuts(
        bindings: {
          if (showInspectorOverlay)
            const SingleActivator(LogicalKeyboardKey.escape): _closeInspector,
        },
        child: Padding(padding: stageInsets, child: columns),
      ),
    );
  }

  List<Widget> _buildDockedInspector(double width, Color dividerColor) {
    return [
      GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragUpdate: (details) {
          ref
              .read(inspectorProvider.notifier)
              .setWidth(width - details.delta.dx);
        },
        child: MouseRegion(
          cursor: SystemMouseCursors.resizeColumn,
          child: Container(
            width: _inspectorResizeHandleWidth,
            color: Colors.transparent,
          ),
        ),
      ),
      SizedBox(
        key: const Key('inspector_docked'),
        width: width,
        child: Material(
          color: context.surfaces.sheet,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(QingluanRadius.lg),
            side: BorderSide(color: dividerColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: InspectorPanel(width: width, onClose: _closeInspector),
        ),
      ),
    ];
  }

  Widget _buildMainStage(
    BuildContext context,
    RuntimeConnectionState runtimeState,
    SessionsState sessionsState,
    ChatState chatState,
    InspectorState inspectorState,
    SessionSummary? session, {
    required Widget? inspectorOverlay,
    required VoidCallback? onToggleInspector,
    required VoidCallback? onOpenChanges,
  }) {
    final surfaces = context.surfaces;
    return Material(
      color: surfaces.sheet,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.lg),
        side: BorderSide(color: surfaces.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          WorkbenchTopBar(
            sessionsState: sessionsState,
            inspectorState: inspectorState,
            session: session,
            inspectorToggleFocus: _inspectorToggleFocus,
            onToggleInspector: onToggleInspector,
            onOpenChanges: onOpenChanges,
            onFindConversation: session == null ? null : _openFind,
          ),
          RuntimeStatusBanner(runtimeState: runtimeState),
          const WorkspaceTrustBanner(),
          if (session != null && session.workspaceMissing)
            MissingWorkspaceBanner(session: session),
          Expanded(
            child: session == null
                ? LaunchPad(inspectorOverlay: inspectorOverlay)
                : ConversationStage(
                    key: _conversationKey,
                    session: session,
                    chatState: chatState.forSession(session.id),
                    connected: runtimeState.isConnected,
                    inspectorOverlay: inspectorOverlay,
                  ),
          ),
        ],
      ),
    );
  }
}

class _InspectorOverlay extends StatelessWidget {
  const _InspectorOverlay({
    super.key,
    required this.width,
    required this.onClose,
  });

  final double width;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Material(
      elevation: 16,
      color: surfaces.sheet,
      surfaceTintColor: Colors.transparent,
      borderRadius: BorderRadius.circular(QingluanRadius.xl),
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(QingluanRadius.xl),
          border: Border.all(color: surfaces.border),
        ),
        child: FocusScope(
          child: InspectorPanel(
            width: width,
            focusCloseButton: true,
            onClose: onClose,
          ),
        ),
      ),
    );
  }
}
