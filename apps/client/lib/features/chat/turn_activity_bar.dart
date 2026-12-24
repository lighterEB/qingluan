import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import '../settings/settings_models.dart';
import 'chat_event_reducer.dart';
import 'chat_models.dart';

/// 展示最新活跃轮次的真实执行阶段（请求模型、思考、生成、准备/执行工具、等待审批、重试、压缩、停止）。
class TurnActivityBar extends StatefulWidget {
  const TurnActivityBar({
    super.key,
    required this.status,
    required this.chatState,
    required this.messages,
    this.fallbackModelId,
  });

  final SessionRunStatus status;
  final SessionChatState chatState;
  final List<TimelineMessageItem> messages;
  final String? fallbackModelId;

  @override
  State<TurnActivityBar> createState() => _TurnActivityBarState();
}

class _TurnActivityBarState extends State<TurnActivityBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    lowerBound: 0.35,
    upperBound: 1.0,
  );

  bool _animated = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant TurnActivityBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  void _syncAnimation() {
    final shouldAnimate =
        !MediaQuery.disableAnimationsOf(context) &&
        widget.status != SessionRunStatus.waitingApproval;
    if (shouldAnimate == _animated) return;
    _animated = shouldAnimate;
    if (shouldAnimate) {
      _pulse.repeat(reverse: true);
    } else {
      _pulse.stop();
      _pulse.value = 1.0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final info = _resolveActivity(l10n, scheme);
    final activity = widget.chatState.activity;
    final lastAssistant = widget.messages.lastWhere(
      (item) => item.role == 'assistant',
      orElse: () => const TimelineMessageItem(
        id: '',
        role: 'assistant',
        text: '',
        timestamp: '',
      ),
    );
    final modelId =
        activity?.modelId ?? lastAssistant.modelId ?? widget.fallbackModelId;
    final thinkingLevel =
        activity?.thinkingLevel ?? lastAssistant.thinkingLevel;
    final meta = [
      if (modelId != null && modelId.isNotEmpty) modelId,
      if (thinkingLevel != null &&
          thinkingLevel.isNotEmpty &&
          thinkingLevel != 'off')
        thinkingLevelLabel(l10n, thinkingLevel),
    ].join(' · ');
    final reduced = MediaQuery.disableAnimationsOf(context);
    final indicator = widget.status == SessionRunStatus.waitingApproval
        ? Icon(LucideIcons.bellRing, size: 12.5, color: info.color)
        : FadeTransition(
            opacity: _pulse,
            child: Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: info.color,
                shape: BoxShape.circle,
              ),
            ),
          );

    return Padding(
      key: const Key('turn_activity_bar'),
      padding: const EdgeInsets.only(top: 6, bottom: 2),
      child: Row(
        children: [
          SizedBox(width: 14, child: Center(child: indicator)),
          const SizedBox(width: 6),
          Flexible(
            flex: 2,
            child: DefaultTextStyle.merge(
              style: TextStyle(fontSize: 12, color: surfaces.inkSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              child: reduced ? Text(info.label) : _RollingPhase(info.label),
            ),
          ),
          if (meta.isNotEmpty) ...[
            const SizedBox(width: 8),
            Flexible(
              child: Tooltip(
                message: meta,
                child: Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: surfaces.inkMuted),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  ({String label, Color color}) _resolveActivity(
    AppLocalizations l10n,
    ColorScheme scheme,
  ) {
    if (widget.status == SessionRunStatus.stopping) {
      return (label: l10n.activityStopping, color: scheme.primary);
    }
    if (widget.chatState.compacting) {
      return (label: l10n.compactingContextNotice, color: scheme.primary);
    }
    final retry = widget.chatState.retryAttempt;
    if (retry != null) {
      return (
        label: l10n.retryAttemptNotice(retry.attempt, retry.maxAttempts),
        color: scheme.tertiary,
      );
    }
    final pendingApproval = widget.chatState.pendingApprovals.firstOrNull;
    if (widget.status == SessionRunStatus.waitingApproval ||
        pendingApproval != null) {
      final name = pendingApproval?.toolName;
      return (
        label: name != null && name.isNotEmpty
            ? l10n.activityWaitingApproval(name)
            : l10n.statusWaitingApproval,
        color: scheme.tertiary,
      );
    }
    final runningTools = [
      for (final message in widget.messages)
        for (final call in message.toolCalls)
          if (call.status == 'running') call.name,
    ];
    if (runningTools.length == 1) {
      return (
        label: l10n.activityRunningTool(runningTools.first),
        color: scheme.primary,
      );
    }
    if (runningTools.length > 1) {
      return (
        label: l10n.activityRunningTools(runningTools.length),
        color: scheme.primary,
      );
    }
    final activity = widget.chatState.activity;
    return switch (activity?.phase) {
      'requesting' => (label: l10n.activityRequesting, color: scheme.primary),
      'thinking' => (label: l10n.activityThinking, color: scheme.primary),
      'responding' => (label: l10n.activityResponding, color: scheme.primary),
      'preparing_tool' => (
        label: activity?.toolName != null && activity!.toolName!.isNotEmpty
            ? l10n.activityPreparingTool(activity.toolName!)
            : l10n.statusRunning,
        color: scheme.primary,
      ),
      _ => (label: l10n.statusRunning, color: scheme.primary),
    };
  }
}

class _RollingPhase extends StatefulWidget {
  const _RollingPhase(this.label);
  final String label;
  @override
  State<_RollingPhase> createState() => _RollingPhaseState();
}

class _RollingPhaseState extends State<_RollingPhase>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: QingluanMotion.standard,
    value: 1,
  );
  String? _previous;

  @override
  void didUpdateWidget(_RollingPhase oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.label == oldWidget.label) return;
    // 连续事件只保留当前主要可见的一行，避免叠加过期阶段。
    if (_previous == null ||
        QingluanMotion.easing.transform(_motion.value) >= 0.5) {
      _previous = oldWidget.label;
    }
    _motion.forward(from: 0);
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRect(
    child: AnimatedBuilder(
      animation: _motion,
      child: Text(widget.label),
      builder: (context, child) {
        final progress = QingluanMotion.easing.transform(_motion.value);
        return Stack(
          alignment: Alignment.centerLeft,
          children: [
            if (progress < 1 && _previous != null)
              ExcludeSemantics(
                child: FractionalTranslation(
                  translation: Offset(0, -progress),
                  child: Text(_previous!),
                ),
              ),
            FractionalTranslation(
              translation: Offset(0, 1 - progress),
              child: child,
            ),
          ],
        );
      },
    ),
  );
}
