import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import 'timeline_ruler.dart';

typedef TimelineRulerSlot = ({
  int start,
  int end,
  int index,
  TimelineTurnAnchor anchor,
  bool active,
  bool pending,
  bool failed,
  bool matched,
});

({String heading, String? badge, String full}) formatTimelineRulerSlotMeta(
  AppLocalizations l10n,
  TimelineRulerSlot data,
  bool dragging,
) {
  final grouped = data.end - data.start > 1;
  final headingParts = [
    if (grouped) l10n.timelineTurnRange(data.start + 1, data.end),
    if (grouped)
      l10n.timelineJumpTurn(data.index + 1)
    else
      l10n.timelineTurnNumber(data.index + 1),
  ];
  final badgeParts = [
    if (data.active && !dragging) l10n.timelineCurrentTurn,
    if (data.anchor.failed) l10n.toolStatusFailed,
    if (data.anchor.pending) l10n.statusWaitingApproval,
    if (data.anchor.matched) l10n.timelineSearchMatch,
    if (grouped && data.failed && !data.anchor.failed)
      l10n.timelineGroupContains(l10n.toolStatusFailed),
    if (grouped && data.pending && !data.anchor.pending)
      l10n.timelineGroupContains(l10n.statusWaitingApproval),
    if (grouped && data.matched && !data.anchor.matched)
      l10n.timelineGroupContains(l10n.timelineSearchMatch),
  ];
  final heading = headingParts.join(' · ');
  final badge = badgeParts.isEmpty ? null : badgeParts.join(' · ');
  final full = [
    heading,
    if (data.anchor.preview.isNotEmpty) data.anchor.preview,
    ?badge,
  ].join(' · ');
  return (heading: heading, badge: badge, full: full);
}

/// 紧贴波浪峰值左侧显示的轻量提问预览浮标卡片。
class TimelineRulerPreviewCallout extends StatelessWidget {
  const TimelineRulerPreviewCallout({
    super.key,
    required this.slot,
    required this.dragging,
  });

  final TimelineRulerSlot slot;
  final bool dragging;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final meta = formatTimelineRulerSlotMeta(l10n, slot, dragging);
    final badgeColor = slot.pending
        ? scheme.tertiary
        : slot.failed
        ? scheme.error
        : slot.matched
        ? scheme.primary
        : surfaces.inkMuted;
    return DecoratedBox(
      key: const Key('timeline_ruler_callout'),
      decoration: BoxDecoration(
        color: surfaces.raised,
        borderRadius: BorderRadius.circular(QingluanRadius.md),
        border: Border.all(color: surfaces.borderStrong),
        boxShadow: isDark
            ? QingluanElevation.composerDark
            : QingluanElevation.composer,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 112, maxWidth: 236),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      meta.heading,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: surfaces.inkSecondary,
                      ),
                    ),
                  ),
                  if (meta.badge case final badge?) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        badge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: badgeColor),
                      ),
                    ),
                  ],
                ],
              ),
              if (slot.anchor.preview.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  slot.anchor.preview,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: surfaces.ink,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
