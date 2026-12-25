import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import 'chat_event_reducer.dart';
import 'chat_models.dart';

/// 同一个入口显示实时阶段，结束后保留可展开的操作摘要。
class TurnActivityBar extends StatelessWidget {
  const TurnActivityBar({
    super.key,
    this.status,
    this.chatState,
    this.messages = const [],
    this.summary = '',
    this.expanded = false,
    this.onToggle,
  });

  final SessionRunStatus? status;
  final SessionChatState? chatState;
  final List<TimelineMessageItem> messages;
  final String summary;
  final bool expanded;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final isActive = status != null;
    final waiting = status == SessionRunStatus.waitingApproval;
    final attention = waiting || chatState?.retryAttempt != null;
    final label = isActive ? _activityLabel(l10n) : summary;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final row = Padding(
      key: isActive ? const Key('turn_activity_bar') : null,
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
      child: Row(
        children: [
          if (isActive) ...[
            SizedBox(
              width: 14,
              child: waiting
                  ? Icon(LucideIcons.bellRing, size: 13, color: scheme.tertiary)
                  : Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: attention ? scheme.tertiary : scheme.primary,
                        ),
                        child: const SizedBox.square(dimension: 6),
                      ),
                    ),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: DefaultTextStyle.merge(
              style: TextStyle(fontSize: 12, color: surfaces.inkSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              child: reduced || !isActive ? Text(label) : _RollingPhase(label),
            ),
          ),
          if (onToggle != null) ...[
            const SizedBox(width: 6),
            Icon(
              expanded ? LucideIcons.chevronDown : LucideIcons.chevronRight,
              size: 13,
              color: surfaces.inkMuted,
            ),
          ],
        ],
      ),
    );
    return Semantics(
      expanded: onToggle == null ? null : expanded,
      child: InkWell(
        key: const Key('assistant_turn_toggle'),
        borderRadius: BorderRadius.circular(QingluanRadius.sm),
        hoverColor: surfaces.hover,
        onTap: onToggle,
        child: row,
      ),
    );
  }

  String _activityLabel(AppLocalizations l10n) {
    if (status == SessionRunStatus.stopping) return l10n.activityStopping;
    final approval = chatState?.pendingApprovals.firstOrNull;
    if (status == SessionRunStatus.waitingApproval || approval != null) {
      return approval != null && approval.toolName.isNotEmpty
          ? l10n.activityWaitingApproval(approval.toolName)
          : l10n.statusWaitingApproval;
    }
    if (chatState?.compacting == true) return l10n.compactingContextNotice;
    if (chatState?.retryAttempt case final retry?) {
      return l10n.retryAttemptNotice(retry.attempt, retry.maxAttempts);
    }
    final runningTools = [
      for (final message in messages)
        for (final call in message.toolCalls)
          if (call.status == 'running') call.name,
    ];
    if (runningTools.length == 1) {
      return l10n.activityRunningTool(runningTools.single);
    }
    if (runningTools.length > 1) {
      return l10n.activityRunningTools(runningTools.length);
    }
    final activity = chatState?.activity;
    final toolName = activity?.toolName;
    return switch (activity?.phase) {
      'requesting' => l10n.activityRequesting,
      'thinking' => l10n.activityThinking,
      'responding' => l10n.activityResponding,
      'preparing_tool' when toolName != null && toolName.isNotEmpty =>
        l10n.activityPreparingTool(toolName),
      _ => l10n.statusRunning,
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
    // 快速切换时只保留目前最清晰的一行，不堆叠过期阶段。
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
                  translation: Offset(0, progress),
                  child: Opacity(
                    opacity: 1 - progress,
                    child: Text(_previous!),
                  ),
                ),
              ),
            FractionalTranslation(
              translation: Offset(0, progress - 1),
              child: Opacity(opacity: progress, child: child),
            ),
          ],
        );
      },
    ),
  );
}
