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
  bool expanded = false;
  bool hovered = false;
  bool focused = false;

  @override
  Widget build(BuildContext context) {
    final call = widget.call;
    final l = AppLocalizations.of(context)!;
    final s = context.surfaces;
    final preview = toolCallPreview(call, l);
    final label = switch (call.name) {
      'bash' || 'powershell' => l.toolActionCommand,
      'read' => l.toolActionRead,
      'write' => l.toolActionWrite,
      'edit' => l.toolActionEdit,
      'grep' => l.toolActionSearchContent,
      'find' => l.toolActionSearchFiles,
      'ls' => l.toolActionList,
      _ => call.name,
    };
    final status = switch (call.status) {
      'failed' => l.toolStatusFailed,
      'denied' => l.toolStatusDenied,
      'cancelled' => l.toolStatusCancelled,
      'completed' => l.toolStatusCompleted,
      'pending_approval' => l.statusWaitingApproval,
      _ => l.toolStatusRunning,
    };
    return Padding(
      padding: const EdgeInsets.only(left: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onHover: (v) => setState(() => hovered = v),
            onFocusChange: (v) => setState(() => focused = v),
            onTap: () => toggleTimelineFold(
              context,
              () => setState(() => expanded = !expanded),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Flexible(
                    flex: 2,
                    fit: FlexFit.loose,
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: s.inkMuted),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    flex: 5,
                    child: Text(
                      preview.summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: s.inkSecondary,
                        fontFamily: QingluanFonts.mono,
                        fontFamilyFallback: QingluanFonts.monoFallback,
                      ),
                    ),
                  ),
                  if (call.autoApproved)
                    Tooltip(
                      message:
                          call.autoApprovalReason ?? l.toolAutoApprovedBadge,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Text(
                          l.toolAutoApprovedBadge,
                          style: TextStyle(fontSize: 11, color: s.inkMuted),
                        ),
                      ),
                    ),
                  if (!call.isSuccessful)
                    Text(
                      status,
                      style: TextStyle(
                        fontSize: 11,
                        color: call.status == 'failed'
                            ? Theme.of(context).colorScheme.error
                            : s.inkMuted,
                      ),
                    ),
                  SizedBox(
                    width: 16,
                    child: hovered || focused || expanded
                        ? Icon(
                            expanded
                                ? LucideIcons.chevronDown
                                : LucideIcons.chevronRight,
                            size: 13,
                            color: s.inkMuted,
                          )
                        : null,
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : QingluanMotion.standard,
            alignment: Alignment.topLeft,
            child: expanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 4, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          [
                            call.name,
                            if (call.isSuccessful) status,
                            if (call.durationMs case final ms?)
                              formatDurationMs(ms),
                            if (call.autoApproved)
                              call.autoApprovalReason ??
                                  l.toolAutoApprovedBadge,
                          ].join(' · '),
                          style: TextStyle(fontSize: 11, color: s.inkMuted),
                        ),
                        ToolCallDetails(call: call, preview: preview),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
