import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import 'chat_models.dart';
import 'message_timestamp.dart';
import 'timeline_fold.dart';
import 'tool_call_details.dart';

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
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final call = widget.call;
    final (statusColor, statusLabel) = switch (call.status) {
      'pending_approval' => (scheme.tertiary, l10n.statusWaitingApproval),
      'denied' => (scheme.tertiary, l10n.toolStatusDenied),
      'cancelled' => (surfaces.inkMuted, l10n.toolStatusCancelled),
      'failed' => (scheme.error, l10n.toolStatusFailed),
      'completed' => (surfaces.success, l10n.toolStatusCompleted),
      _ => (scheme.primary, l10n.toolStatusRunning),
    };
    final preview = toolCallPreview(call, l10n);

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
              onTap: () => toggleTimelineFold(
                context,
                () => setState(() => _expanded = !_expanded),
              ),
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
                    Icon(preview.icon, size: 14, color: surfaces.inkMuted),
                    const SizedBox(width: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 112),
                      child: Text(
                        call.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: surfaces.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      statusLabel,
                      style: TextStyle(fontSize: 11, color: statusColor),
                    ),
                    if (call.autoApproved) ...[
                      const SizedBox(width: 6),
                      Tooltip(
                        message:
                            call.autoApprovalReason ??
                            l10n.toolAutoApprovedBadge,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(
                              QingluanRadius.xs,
                            ),
                          ),
                          child: Text(
                            l10n.toolAutoApprovedBadge,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        preview.summary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: surfaces.inkMuted,
                        ),
                      ),
                    ),
                    if (call.durationMs != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        formatDurationMs(call.durationMs!),
                        style: TextStyle(
                          fontSize: 11,
                          fontFamily: QingluanFonts.mono,
                          fontFamilyFallback: QingluanFonts.monoFallback,
                          color: surfaces.inkMuted,
                        ),
                      ),
                    ],
                    const SizedBox(width: 8),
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
            AnimatedSize(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : QingluanMotion.standard,
              curve: QingluanMotion.easing,
              alignment: Alignment.topCenter,
              child: _expanded
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Divider(height: 1, color: surfaces.borderSubtle),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                          child: ToolCallDetails(call: call, preview: preview),
                        ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
