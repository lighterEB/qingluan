import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'chat_models.dart';

class TimelineTurnAnchor {
  const TimelineTurnAnchor({
    required this.row,
    required this.id,
    required this.preview,
    required this.failed,
    required this.matched,
    required this.pending,
  });

  final int row;
  final String id;
  final String preview;
  final bool failed;
  final bool matched;
  final bool pending;
}

/// One mark per actual user request, including outcomes within that turn.
List<TimelineTurnAnchor> timelineTurnAnchors(
  List<List<TimelineMessageItem>> rows,
  Set<String> matchedIds,
  Set<String> pendingCalls,
) {
  final anchors = <TimelineTurnAnchor>[];
  TimelineMessageItem? user;
  var start = 0;
  var failed = false;
  var matched = false;
  var pending = false;
  void finish() {
    final message = user;
    if (message == null) return;
    final text = (message.displayText ?? message.text).trim();
    final preview = String.fromCharCodes(text.runes.take(100))
        .replaceAll(RegExp(r'\s+'), ' ');
    anchors.add(
      TimelineTurnAnchor(
        row: start,
        id: message.id,
        preview: preview,
        failed: failed,
        matched: matched,
        pending: pending,
      ),
    );
  }

  for (var index = 0; index < rows.length; index++) {
    final row = rows[index];
    if (row.first.role == 'user') {
      finish();
      user = row.first;
      start = index;
      failed = false;
      matched = false;
      pending = false;
    }
    for (final message in row) {
      failed |=
          message.hasError ||
          message.toolCalls.any((call) => call.status == 'failed');
      matched |= matchedIds.contains(message.id);
      pending |= message.toolCalls.any(
        (call) =>
            pendingCalls.contains(call.id) || call.status == 'pending_approval',
      );
    }
  }
  finish();
  return anchors;
}

int activeTimelineTurn(List<TimelineTurnAnchor> anchors, int row) {
  var low = 0;
  var high = anchors.length;
  while (low < high) {
    final mid = (low + high) ~/ 2;
    if (anchors[mid].row <= row) {
      low = mid + 1;
    } else {
      high = mid;
    }
  }
  return math.max(0, low - 1);
}

class TimelineRuler extends StatefulWidget {
  const TimelineRuler({
    super.key,
    required this.anchors,
    required this.active,
    required this.onNavigate,
  });

  final List<TimelineTurnAnchor> anchors;
  final int active;
  final ValueChanged<TimelineTurnAnchor> onNavigate;

  @override
  State<TimelineRuler> createState() => _TimelineRulerState();
}

class _TimelineRulerState extends State<TimelineRuler> {
  int? _dragIndex;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final active = widget.active.clamp(0, widget.anchors.length - 1);
    final count = widget.anchors.length;
    return Column(
      key: const Key('timeline_ruler'),
      children: [
        _arrow(
          l10n.timelinePreviousTurn,
          LucideIcons.chevronUp,
          active > 0 ? () => _go(active - 1) : null,
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final height = constraints.maxHeight;
              final slots = math.min(count, math.max(1, (height / 16).floor()));
              final selected = (_dragIndex ?? active).clamp(0, count - 1);
              int indexAt(double y) =>
                  ((y / height).clamp(0, 1) * (count - 1)).round();
              void drag(double y) => setState(() => _dragIndex = indexAt(y));
              return GestureDetector(
                key: const Key('timeline_ruler_track'),
                behavior: HitTestBehavior.opaque,
                onVerticalDragStart: (details) =>
                    drag(details.localPosition.dy),
                onVerticalDragUpdate: (details) =>
                    drag(details.localPosition.dy),
                onVerticalDragCancel: () => setState(() => _dragIndex = null),
                onVerticalDragEnd: (_) {
                  final target = _dragIndex;
                  setState(() => _dragIndex = null);
                  if (target != null) _go(target);
                },
                child: Column(
                  children: [
                    for (var slot = 0; slot < slots; slot++)
                      Expanded(child: _mark(slot, slots, selected)),
                  ],
                ),
              );
            },
          ),
        ),
        _arrow(
          l10n.timelineNextTurn,
          LucideIcons.chevronDown,
          active + 1 < count ? () => _go(active + 1) : null,
        ),
      ],
    );
  }

  void _go(int index) => widget.onNavigate(widget.anchors[index]);

  Widget _arrow(String label, IconData icon, VoidCallback? onTap) {
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 24,
          width: double.infinity,
          child: Icon(
            icon,
            size: 13,
            color: onTap == null
                ? context.surfaces.border
                : context.surfaces.inkSecondary,
          ),
        ),
      ),
    );
  }

  Widget _mark(int slot, int slots, int selected) {
    final anchors = widget.anchors;
    final start = slot * anchors.length ~/ slots;
    final end = (slot + 1) * anchors.length ~/ slots;
    final active = start <= selected && selected < end;
    final group = anchors.getRange(start, end);
    final pending = group.any((a) => a.pending);
    final failed = group.any((a) => a.failed);
    final matched = group.any((a) => a.matched);
    final index = active
        ? selected
        : pending
        ? anchors.indexWhere((a) => a.pending, start)
        : failed
        ? anchors.indexWhere((a) => a.failed, start)
        : matched
        ? anchors.indexWhere((a) => a.matched, start)
        : (start + end - 1) ~/ 2;
    final anchor = anchors[index];
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final surfaces = context.surfaces;
    final color = pending
        ? scheme.tertiary
        : failed
        ? scheme.error
        : active || matched
        ? scheme.primary
        : surfaces.inkMuted;
    final grouped = end - start > 1;
    final label = [
      if (grouped) l10n.timelineTurnRange(start + 1, end),
      if (grouped)
        l10n.timelineJumpTurn(index + 1)
      else
        l10n.timelineTurnNumber(index + 1),
      if (anchor.preview.isNotEmpty) anchor.preview,
      if (active && _dragIndex == null) l10n.timelineCurrentTurn,
      if (anchor.failed) l10n.toolStatusFailed,
      if (anchor.pending) l10n.statusWaitingApproval,
      if (anchor.matched) l10n.timelineSearchMatch,
      if (grouped && failed && !anchor.failed)
        l10n.timelineGroupContains(l10n.toolStatusFailed),
      if (grouped && pending && !anchor.pending)
        l10n.timelineGroupContains(l10n.statusWaitingApproval),
      if (grouped && matched && !anchor.matched)
        l10n.timelineGroupContains(l10n.timelineSearchMatch),
    ].join(' · ');
    return Tooltip(
      message: label,
      child: Semantics(
        selected: active,
        button: true,
        child: InkWell(
          key: ValueKey('timeline_anchor-${anchor.id}'),
          onTap: () => _go(index),
          child: Center(
            child: Container(
              width: active ? 12 : 7,
              height: active ? 4 : 2,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
