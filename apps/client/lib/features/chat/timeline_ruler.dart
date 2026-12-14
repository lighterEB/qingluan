import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import 'chat_models.dart';
import 'timeline_ruler_callout.dart';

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

/// Raised-cosine wave attenuation in [0, 1] for Dock-like hover magnification.
double timelineRulerWaveFactor(double distance, double radius) {
  if (radius <= 0 || distance.abs() >= radius) return 0;
  final t = 1.0 - distance.abs() / radius;
  return 0.5 * (1.0 - math.cos(math.pi * t));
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
  static const _minimumRulerHeight = 144.0;
  static const _arrowHeight = 22.0;
  static const _markPitch = 10.0;
  static const _waveRadius = 42.0;
  static const _maxHeightFraction = 0.78;
  static const _waveDuration = Duration(milliseconds: 90);
  static const _calloutDuration = Duration(milliseconds: 70);

  bool _hovered = false;
  bool _focused = false;
  double? _hoverY;
  double? _dragY;
  int? _dragIndex;

  void _go(int index) => widget.onNavigate(widget.anchors[index]);

  TimelineRulerSlot _resolveSlot(int slot, int slots, int selected) {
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
    return (
      start: start,
      end: end,
      index: index,
      anchor: anchors[index],
      active: active,
      pending: pending,
      failed: failed,
      matched: matched,
    );
  }

  void _updateDrag(double y, int slots, int count) {
    final trackHeight = slots * _markPitch;
    final clampedY = y.clamp(0.0, trackHeight);
    final position = (clampedY / _markPitch).clamp(0.0, slots.toDouble());
    final slot = math.min(position.floor(), slots - 1);
    final start = slot * count ~/ slots;
    final end = (slot + 1) * count ~/ slots;
    final index = start + ((position - slot) * (end - start)).floor();
    setState(() {
      _dragY = clampedY;
      _dragIndex = math.min(index, end - 1);
    });
  }

  void _finishDrag({required bool commit}) {
    final target = _dragIndex;
    setState(() {
      _dragY = null;
      _dragIndex = null;
    });
    if (commit && target != null) _go(target);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final count = widget.anchors.length;
    final active = widget.active.clamp(0, count - 1);
    final reduced = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxHeight < _minimumRulerHeight) {
          return const SizedBox.shrink();
        }
        final availableHeight = constraints.maxHeight - 2 * _arrowHeight;
        final maxTrack = math.max(96.0, availableHeight * _maxHeightFraction);
        final slots = math.max(
          1,
          math.min(count, (maxTrack / _markPitch).floor()),
        );
        final railWidth = constraints.maxWidth;
        final totalHeight = slots * _markPitch + 2 * _arrowHeight;
        final selected = (_dragIndex ?? active).clamp(0, count - 1);
        final pointerY = _dragY ?? _hoverY;
        final showChrome = _hovered || _focused || _dragY != null;
        final focusedSlotIndex = pointerY == null
            ? null
            : (pointerY / _markPitch).floor().clamp(0, slots - 1);
        final focusedSlot = focusedSlotIndex == null
            ? null
            : _resolveSlot(focusedSlotIndex, slots, selected);
        return Align(
          alignment: Alignment.centerRight,
          child: MouseRegion(
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() {
              _hovered = false;
              _hoverY = null;
            }),
            child: Focus(
              canRequestFocus: false,
              onFocusChange: (value) => setState(() => _focused = value),
              child: SizedBox(
                width: railWidth,
                height: totalHeight,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Column(
                      key: const Key('timeline_ruler'),
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        _arrow(
                          l10n.timelinePreviousTurn,
                          LucideIcons.chevronUp,
                          showChrome,
                          reduced,
                          active > 0 ? () => _go(active - 1) : null,
                        ),
                        _track(
                          slots: slots,
                          count: count,
                          selected: selected,
                          railWidth: railWidth,
                          pointerY: pointerY,
                          focusedSlotIndex: focusedSlotIndex,
                          reduced: reduced,
                        ),
                        _arrow(
                          l10n.timelineNextTurn,
                          LucideIcons.chevronDown,
                          showChrome,
                          reduced,
                          active + 1 < count ? () => _go(active + 1) : null,
                        ),
                      ],
                    ),
                    if (focusedSlot != null && focusedSlotIndex != null)
                      AnimatedPositioned(
                        duration: reduced ? Duration.zero : _calloutDuration,
                        curve: Curves.easeOutCubic,
                        right: railWidth + 8,
                        top:
                            (_arrowHeight +
                                    (focusedSlotIndex + 0.5) * _markPitch -
                                    26)
                                .clamp(0.0, math.max(0.0, totalHeight - 52)),
                        child: IgnorePointer(
                          child: TimelineRulerPreviewCallout(
                            slot: focusedSlot,
                            dragging: _dragIndex != null,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _track({
    required int slots,
    required int count,
    required int selected,
    required double railWidth,
    required double? pointerY,
    required int? focusedSlotIndex,
    required bool reduced,
  }) {
    final maxBar = math.max(12.0, railWidth - 4);
    final restBar = (maxBar * 0.28).clamp(5.5, 8.0);
    final activeBar = (maxBar * 0.50).clamp(10.0, 14.0);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (event) => setState(() {
        _hovered = true;
        _hoverY = event.localPosition.dy;
      }),
      onHover: (event) => setState(() => _hoverY = event.localPosition.dy),
      onExit: (_) => setState(() => _hoverY = null),
      child: GestureDetector(
        key: const Key('timeline_ruler_track'),
        behavior: HitTestBehavior.opaque,
        onVerticalDragStart: (d) =>
            _updateDrag(d.localPosition.dy, slots, count),
        onVerticalDragUpdate: (d) =>
            _updateDrag(d.localPosition.dy, slots, count),
        onVerticalDragCancel: () => _finishDrag(commit: false),
        onVerticalDragEnd: (_) => _finishDrag(commit: true),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var slot = 0; slot < slots; slot++)
              _buildMark(
                data: _resolveSlot(slot, slots, selected),
                wave: pointerY == null || reduced
                    ? 0.0
                    : timelineRulerWaveFactor(
                        (slot + 0.5) * _markPitch - pointerY,
                        _waveRadius,
                      ),
                focused: slot == focusedSlotIndex,
                restBar: restBar,
                activeBar: activeBar,
                maxBar: maxBar,
                reduced: reduced,
              ),
          ],
        ),
      ),
    );
  }

  Widget _arrow(
    String label,
    IconData icon,
    bool visible,
    bool reduced,
    VoidCallback? onTap,
  ) => AnimatedOpacity(
    opacity: visible ? 1 : 0,
    duration: reduced ? Duration.zero : QingluanMotion.fast,
    child: Tooltip(
      message: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(QingluanRadius.sm),
        onTap: onTap,
        child: SizedBox(
          height: _arrowHeight,
          width: double.infinity,
          child: Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 2),
              child: Icon(
                icon,
                size: 13,
                color: onTap == null
                    ? context.surfaces.border
                    : context.surfaces.inkSecondary,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _buildMark({
    required TimelineRulerSlot data,
    required double wave,
    required bool focused,
    required double restBar,
    required double activeBar,
    required double maxBar,
    required bool reduced,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final surfaces = context.surfaces;
    final hasSemanticColor = data.pending || data.failed || data.matched;
    final baseColor = data.pending
        ? scheme.tertiary
        : data.failed
        ? scheme.error
        : data.matched
        ? scheme.primary
        : data.active
        ? surfaces.ink
        : surfaces.inkMuted.withValues(alpha: 0.45);
    final peakColor = hasSemanticColor
        ? baseColor
        : (focused ? scheme.primary : surfaces.ink);
    final color = focused && reduced
        ? peakColor
        : Color.lerp(baseColor, peakColor, wave * 0.9) ?? baseColor;
    final baseWidth = data.active ? activeBar : restBar;
    final width = focused && reduced
        ? maxBar
        : baseWidth + (maxBar - baseWidth) * wave;
    final baseHeight = data.active ? 2.5 : 2.0;
    final height = focused && reduced
        ? 3.2
        : math.max(baseHeight, 2.0 + 1.4 * wave);
    final semanticLabel = formatTimelineRulerSlotMeta(
      l10n,
      data,
      _dragIndex != null,
    ).full;
    return Semantics(
      label: semanticLabel,
      selected: data.active,
      button: true,
      child: GestureDetector(
        key: ValueKey('timeline_anchor-${data.anchor.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _go(data.index),
        child: SizedBox(
          height: _markPitch,
          width: double.infinity,
          child: Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 2),
              child: AnimatedContainer(
                key: ValueKey('timeline_bar-${data.anchor.id}'),
                duration: reduced ? Duration.zero : _waveDuration,
                curve: Curves.easeOutCubic,
                width: width,
                height: height,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(height / 2),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
