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
import '../settings/update_banner.dart';

import '../workspace/workspace_trust_banner.dart';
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
    final layout = ref.watch(
      sessionsProvider.select(
        (state) => (
          session: state.selectedSession,
          sidebarCollapsed: state.sidebarCollapsed,
          inspectorOpen: state.inspectorOpen,
        ),
      ),
    );
    final inspector = ref.watch(
      inspectorProvider.select((state) => (tab: state.tab, width: state.width)),
    );

    return Scaffold(
      backgroundColor: surfaces.chrome,
      body: UpdateBanner(
        child: LayoutBuilder(
          builder: (context, constraints) => _buildWorkbenchColumns(
            context,
            constraints.maxWidth,
            runtimeState: runtimeState,
            session: layout.session,
            sidebarCollapsed: layout.sidebarCollapsed,
            inspectorOpen: layout.inspectorOpen,
            inspectorTab: inspector.tab,
            inspectorWidth: inspector.width,
          ),
        ),
      ),
    );
  }

  Widget _buildWorkbenchColumns(
    BuildContext context,
    double availableWidth, {
    required RuntimeConnectionState runtimeState,
    required SessionSummary? session,
    required bool sidebarCollapsed,
    required bool inspectorOpen,
    required InspectorTab inspectorTab,
    required double inspectorWidth,
  }) {
    final surfaces = context.surfaces;
    final sidebarWidth = sidebarCollapsed ? 0.0 : _sidebarWidth;
    final stageInsets = EdgeInsets.fromLTRB(
      sidebarCollapsed ? QingluanSpacing.sm : 0,
      QingluanSpacing.sm,
      QingluanSpacing.sm,
      QingluanSpacing.sm,
    );
    final stageWidth = availableWidth - sidebarWidth - stageInsets.horizontal;
    final maxInspectorWidth =
        stageWidth - _inspectorResizeHandleWidth - _minimumStageWidth;
    final showDockedInspector =
        inspectorOpen && maxInspectorWidth >= _minimumInspectorWidth;
    final showInspectorOverlay = inspectorOpen && !showDockedInspector;
    final renderedInspectorWidth = math.min(inspectorWidth, maxInspectorWidth);
    final overlayInspectorWidth = math.min(
      inspectorWidth,
      math.min(_maximumOverlayInspectorWidth, stageWidth - _overlayInset * 2),
    );
    final canOpenInspector =
        maxInspectorWidth + sidebarWidth >= _minimumInspectorWidth;

    void toggleInspector() {
      if (inspectorOpen) {
        _closeInspector();
        return;
      }
      _focusBeforeInspector = FocusManager.instance.primaryFocus;
      ref.read(sessionsProvider.notifier).setInspectorOpen(true);
      ref.read(inspectorProvider.notifier).refreshActiveTab();
    }

    void openChangesTab() {
      if (inspectorOpen && inspectorTab == InspectorTab.changes) {
        _closeInspector();
        return;
      }
      if (!inspectorOpen) {
        _focusBeforeInspector = FocusManager.instance.primaryFocus;
        ref.read(sessionsProvider.notifier).setInspectorOpen(true);
      }
      ref.read(inspectorProvider.notifier).setTab(InspectorTab.changes);
      ref.read(inspectorProvider.notifier).refreshActiveTab();
    }

    final columns = Row(
      children: [
        if (!sidebarCollapsed) const WorkbenchSidebar(),
        Expanded(
          child: _buildMainStage(
            context,
            runtimeState: runtimeState,
            sidebarCollapsed: sidebarCollapsed,
            inspectorOpen: inspectorOpen,
            inspectorTab: inspectorTab,
            session: session,
            inspectorOverlay: showInspectorOverlay
                ? SizedBox(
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
    BuildContext context, {
    required RuntimeConnectionState runtimeState,
    required bool sidebarCollapsed,
    required bool inspectorOpen,
    required InspectorTab inspectorTab,
    required SessionSummary? session,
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
            sidebarCollapsed: sidebarCollapsed,
            inspectorOpen: inspectorOpen,
            inspectorTab: inspectorTab,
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
                    connected: runtimeState.isConnected,
                    inspectorOverlay: inspectorOverlay == null
                        ? null
                        : Positioned(
                            top: _overlayInset,
                            right: _overlayInset,
                            bottom: _overlayInset,
                            child: inspectorOverlay,
                          ),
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
