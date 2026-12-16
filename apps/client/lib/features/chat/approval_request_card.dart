import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import '../settings/settings_provider.dart';
import 'approval_param_view.dart';
import 'chat_models.dart';
import 'chat_provider.dart';
import 'timeline_scroll_state.dart';

/// 不可折叠的工具执行审批卡片（对齐 v5.9 原型，仅展示真实会话与 Runtime 数据）。
class ApprovalRequestCard extends ConsumerStatefulWidget {
  const ApprovalRequestCard({
    super.key,
    required this.approval,
    required this.enabled,
    this.session,
  });

  final PendingApprovalItem approval;
  final SessionSummary? session;
  final bool enabled;

  @override
  ConsumerState<ApprovalRequestCard> createState() =>
      _ApprovalRequestCardState();
}

class _ApprovalRequestCardState extends ConsumerState<ApprovalRequestCard> {
  final _reasonController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _decide(String decision, {bool addToWhitelist = false}) async {
    setState(() => _submitting = true);
    final approval = widget.approval;
    final scroll = ref.read(timelineScrollCommandProvider.notifier);
    try {
      await ref
          .read(chatProvider.notifier)
          .resolveApproval(
            approval.sessionId,
            approval.approvalId,
            decision,
            reason: _reasonController.text,
            addToWhitelist: addToWhitelist,
          );
      scroll.trigger(approval.sessionId);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _stopTask() async {
    setState(() => _submitting = true);
    try {
      await ref
          .read(chatProvider.notifier)
          .stopSession(widget.approval.sessionId);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final surfaces = context.surfaces;
    final item = widget.approval;
    final session = widget.session;
    final isStopping = session?.status == SessionRunStatus.stopping;
    final canAct = widget.enabled && !_submitting && !isStopping;
    final fallbackPolicy = ref.watch(
      settingsBundleProvider.select((b) => b.settings.approvalPolicy),
    );
    final effectivePolicy =
        item.approvalPolicy ?? session?.approvalPolicy ?? fallbackPolicy;
    final statusText = isStopping
        ? l10n.statusStopping
        : (_submitting ? l10n.approvalSubmitting : l10n.statusWaitingApproval);
    final workingDir = _resolveWorkingDir(item, session);

    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: surfaces.sheet,
        borderRadius: BorderRadius.circular(QingluanRadius.md),
        border: Border.all(color: scheme.tertiary),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ApprovalHeader(
            toolName: item.toolName,
            statusText: statusText,
            showHighRisk:
                item.isHighRisk &&
                (effectivePolicy == 'high_risk' ||
                    effectivePolicy == 'lead_auto'),
            isRedline: item.isRedline,
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ApprovalParamView(
                  approval: item,
                  workingDir: workingDir,
                  effectivePolicy: effectivePolicy,
                ),
                const SizedBox(height: 10),
                _ApprovalActionsRow(
                  reasonController: _reasonController,
                  canAct: canAct,
                  whitelistPattern: item.isRedline
                      ? null
                      : item.suggestedWhitelistPattern,
                  onStop: _stopTask,
                  onDeny: () => _decide('deny'),
                  onAllow: () => _decide('allow'),
                  onAllowAndWhitelist: () =>
                      _decide('allow', addToWhitelist: true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String? _resolveWorkingDir(
    PendingApprovalItem item,
    SessionSummary? session,
  ) {
    final fromApproval = item.cwd?.trim();
    if (fromApproval != null && fromApproval.isNotEmpty) return fromApproval;
    final fromSession = session?.cwd.trim();
    if (fromSession != null && fromSession.isNotEmpty) return fromSession;
    return null;
  }
}

class _ApprovalHeader extends StatelessWidget {
  const _ApprovalHeader({
    required this.toolName,
    required this.statusText,
    required this.showHighRisk,
    this.isRedline = false,
  });

  final String toolName;
  final String statusText;
  final bool showHighRisk;
  final bool isRedline;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: scheme.tertiaryContainer,
      child: Row(
        children: [
          QingluanIcon(
            QingluanIcons.toolApproval,
            size: 16,
            color: scheme.onTertiaryContainer,
            semanticsLabel: l10n.approvalRequiredTitle,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    l10n.approvalCardTitle(toolName),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.onTertiaryContainer,
                    ),
                  ),
                ),
                if (isRedline || showHighRisk) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: isRedline ? scheme.errorContainer : null,
                      borderRadius: BorderRadius.circular(QingluanRadius.xs),
                      border: Border.all(
                        color: (isRedline ? scheme.error : scheme.tertiary)
                            .withValues(alpha: 0.6),
                      ),
                    ),
                    child: Text(
                      isRedline
                          ? l10n.approvalRedlineBadge
                          : l10n.approvalHighRiskBadge,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: isRedline
                            ? scheme.onErrorContainer
                            : scheme.onTertiaryContainer,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            statusText,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: scheme.onTertiaryContainer,
            ),
          ),
        ],
      ),
    );
  }
}

class _ApprovalActionsRow extends StatelessWidget {
  const _ApprovalActionsRow({
    required this.reasonController,
    required this.canAct,
    this.whitelistPattern,
    required this.onStop,
    required this.onDeny,
    required this.onAllow,
    required this.onAllowAndWhitelist,
  });

  final TextEditingController reasonController;
  final bool canAct;
  final String? whitelistPattern;
  final VoidCallback onStop;
  final VoidCallback onDeny;
  final VoidCallback onAllow;
  final VoidCallback onAllowAndWhitelist;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(QingluanRadius.sm),
    );
    final outlinedStyle = OutlinedButton.styleFrom(
      minimumSize: const Size(0, 32),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: shape,
      side: BorderSide(color: surfaces.borderStrong),
      foregroundColor: surfaces.ink,
    );
    final filledStyle = FilledButton.styleFrom(
      minimumSize: const Size(0, 32),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: shape,
    );
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(QingluanRadius.sm),
      borderSide: BorderSide(color: color),
    );
    final reasonField = TextField(
      controller: reasonController,
      enabled: canAct,
      style: TextStyle(fontSize: 12.5, color: surfaces.ink),
      decoration: InputDecoration(
        hintText: l10n.approvalDenyHint,
        hintStyle: TextStyle(fontSize: 12, color: surfaces.inkMuted),
        isDense: true,
        filled: true,
        fillColor: surfaces.subtle,
        enabledBorder: border(surfaces.border),
        focusedBorder: border(scheme.primary),
        disabledBorder: border(surfaces.borderSubtle),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      ),
    );
    final buttons = Wrap(
      spacing: 8,
      runSpacing: 6,
      alignment: WrapAlignment.end,
      children: [
        OutlinedButton(
          style: outlinedStyle,
          onPressed: canAct ? onStop : null,
          child: Text(l10n.approvalStopTask),
        ),
        OutlinedButton(
          style: outlinedStyle,
          onPressed: canAct ? onDeny : null,
          child: Text(l10n.approvalDeny),
        ),
        if (whitelistPattern != null)
          Tooltip(
            message: whitelistPattern!,
            child: OutlinedButton(
              style: outlinedStyle,
              onPressed: canAct ? onAllowAndWhitelist : null,
              child: Text(l10n.approvalAllowAndWhitelist),
            ),
          ),
        FilledButton(
          style: filledStyle,
          onPressed: canAct ? onAllow : null,
          child: Text(l10n.approvalAllow),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 500) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              reasonField,
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerRight, child: buttons),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: reasonField),
            const SizedBox(width: 8),
            buttons,
          ],
        );
      },
    );
  }
}
