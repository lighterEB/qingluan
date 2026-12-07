import 'dart:math' as math;

import 'package:flutter/services.dart';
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
import '../workspace/workspace_trust_banner.dart';
import 'chat_provider.dart';
import 'conversation_stage.dart';
import 'launch_pad.dart';
import 'workbench_banners.dart';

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
    final l10n = AppLocalizations.of(context)!;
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
          l10n,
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
    AppLocalizations l10n,
    RuntimeConnectionState runtimeState,
    SessionsState sessionsState,
    ChatState chatState,
    InspectorState inspectorState,
    SessionSummary? session,
  ) {
    final surfaces = context.surfaces;
    final sidebarWidth = sessionsState.sidebarCollapsed ? 0.0 : _sidebarWidth;
    final maxInspectorWidth =
        availableWidth -
        sidebarWidth -
        _inspectorResizeHandleWidth -
        _minimumStageWidth;
    final showDockedInspector =
        sessionsState.inspectorOpen &&
        maxInspectorWidth >= _minimumInspectorWidth;
    final showInspectorOverlay =
        sessionsState.inspectorOpen && !showDockedInspector;
    final renderedInspectorWidth = inspectorState.width < maxInspectorWidth
        ? inspectorState.width
        : maxInspectorWidth;
    final stageWidth = availableWidth - sidebarWidth;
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

    final columns = Row(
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
          ),
        ),
        if (showDockedInspector)
          ..._buildDockedInspector(renderedInspectorWidth, surfaces.border),
      ],
    );
    return CallbackShortcuts(
      bindings: {
        if (showInspectorOverlay)
          const SingleActivator(LogicalKeyboardKey.escape): _closeInspector,
      },
      child: columns,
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
            color: dividerColor,
          ),
        ),
      ),
      SizedBox(
        key: const Key('inspector_docked'),
        width: width,
        child: InspectorPanel(width: width, onClose: _closeInspector),
      ),
    ];
  }

  Widget _buildMainStage(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    RuntimeConnectionState runtimeState,
    SessionsState sessionsState,
    ChatState chatState,
    SessionSummary? session, {
    required Widget? inspectorOverlay,
    required VoidCallback? onToggleInspector,
  }) {
    return ColoredBox(
      color: context.surfaces.sheet,
      child: Column(
        children: [
          _buildTopBar(
            context,
            ref,
            l10n,
            sessionsState,
            session,
            onToggleInspector: onToggleInspector,
          ),
          RuntimeStatusBanner(runtimeState: runtimeState),
          const WorkspaceTrustBanner(),
          if (session != null && session.workspaceMissing)
            MissingWorkspaceBanner(session: session),
          Expanded(
            child: session == null
                ? LaunchPad(inspectorOverlay: inspectorOverlay)
                : ConversationStage(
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

  Widget _buildTopBar(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    SessionsState sessionsState,
    SessionSummary? session, {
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
            child: session == null
                ? const SizedBox.shrink()
                : Row(
                    children: [
                      Flexible(
                        child: Text(
                          session.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: surfaces.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SessionStatusChip(status: session.status),
                    ],
                  ),
          ),
          IconButton(
            iconSize: 18,
            tooltip: l10n.toggleInspector,
            focusNode: _inspectorToggleFocus,
            isSelected: sessionsState.inspectorOpen,
            icon: const Icon(LucideIcons.panelRight),
            onPressed: onToggleInspector,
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
