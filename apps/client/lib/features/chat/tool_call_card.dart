import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../app/icons.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'chat_models.dart';
import 'chat_provider.dart';
import 'timeline_scroll_state.dart';

class ToolCallAccordion extends StatefulWidget {
  const ToolCallAccordion({super.key, required this.call});

  final ToolCallItem call;

  @override
  State<ToolCallAccordion> createState() => _ToolCallAccordionState();
}

class _ToolCallAccordionState extends State<ToolCallAccordion> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final call = widget.call;
    final statusColor = switch (call.status) {
      'failed' || 'denied' => scheme.error,
      'completed' => surfaces.success,
      _ => scheme.primary,
    };
    final l10n = AppLocalizations.of(context)!;
    final statusLabel = switch (call.status) {
      'failed' => l10n.toolStatusFailed,
      'denied' => l10n.toolStatusDenied,
      'completed' => l10n.toolStatusCompleted,
      _ => l10n.toolStatusRunning,
    };

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Material(
        color: surfaces.subtle,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(QingluanRadius.md),
          side: BorderSide(color: surfaces.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(QingluanRadius.md),
              hoverColor: surfaces.hover,
              splashColor: surfaces.pressed,
              highlightColor: surfaces.pressed,
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                child: Row(
                  children: [
                    Icon(
                      _expanded
                          ? LucideIcons.chevronDown
                          : LucideIcons.chevronRight,
                      size: 16,
                      color: surfaces.inkMuted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      call.name,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: surfaces.ink,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      statusLabel,
                      style: TextStyle(fontSize: 11, color: statusColor),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        call.input['path']?.toString() ??
                            call.input['command']?.toString() ??
                            '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: surfaces.inkMuted,
                          fontFamily: QingluanFonts.mono,
                          fontFamilyFallback: QingluanFonts.monoFallback,
                        ),
                      ),
                    ),
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_expanded)
              Container(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SelectableText(
                      const JsonEncoder.withIndent('  ').convert(call.input),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontFamily: QingluanFonts.mono,
                        fontFamilyFallback: QingluanFonts.monoFallback,
                        color: surfaces.inkSecondary,
                      ),
                    ),
                    if (call.output != null && call.output!.isNotEmpty) ...[
                      const Divider(height: 12),
                      SelectableText(
                        call.output!,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontFamily: QingluanFonts.mono,
                          fontFamilyFallback: QingluanFonts.monoFallback,
                          color: call.isError ? scheme.error : surfaces.ink,
                        ),
                      ),
                      if (call.truncated)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            l10n.toolOutputTruncated,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: surfaces.inkMuted,
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ApprovalRequestCard extends ConsumerStatefulWidget {
  const ApprovalRequestCard({
    super.key,
    required this.approval,
    required this.enabled,
  });

  final PendingApprovalItem approval;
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

  Future<void> _decide(String decision) async {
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
    final canAct = widget.enabled && !_submitting;

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(QingluanRadius.lg),
        border: Border.all(color: scheme.tertiary.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              QingluanIcon(
                QingluanIcons.toolApproval,
                size: 17,
                color: scheme.onTertiaryContainer,
                semanticsLabel: l10n.approvalRequiredTitle,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${l10n.approvalRequiredTitle} · ${item.summary}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: scheme.onTertiaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: surfaces.sheet,
              borderRadius: BorderRadius.circular(QingluanRadius.sm),
              border: Border.all(color: surfaces.border),
            ),
            child: SelectableText(
              '${item.toolName}: ${const JsonEncoder.withIndent('  ').convert(item.input)}',
              style: TextStyle(
                fontSize: 11.5,
                fontFamily: QingluanFonts.mono,
                fontFamilyFallback: QingluanFonts.monoFallback,
                color: surfaces.ink,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _reasonController,
                  enabled: canAct,
                  decoration: InputDecoration(
                    hintText: l10n.approvalDenyHint,
                    isDense: true,
                    filled: true,
                    fillColor: surfaces.sheet,
                    border: const OutlineInputBorder(),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: canAct ? _stopTask : null,
                child: Text(l10n.approvalStopTask),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: canAct ? () => _decide('deny') : null,
                child: Text(l10n.approvalDeny),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: canAct ? () => _decide('allow') : null,
                child: Text(l10n.approvalAllow),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
