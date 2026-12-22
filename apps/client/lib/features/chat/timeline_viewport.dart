import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../core/runtime/runtime_providers.dart';
import 'timeline_fold.dart';
import 'timeline_ruler.dart';

/// Owns the visual arrangement of the message list and reading ruler.
/// Navigation and reading intent remain in MessageTimeline.
class TimelineViewport extends ConsumerWidget {
  const TimelineViewport({
    super.key,
    required this.inset,
    required this.anchors,
    required this.scrollable,
    required this.readingRow,
    required this.onMetricsChanged,
    required this.onUserScroll,
    required this.onFold,
    required this.onNavigate,
    required this.listBuilder,
  });

  final double? inset;
  final List<TimelineTurnAnchor> anchors;
  final ValueNotifier<bool> scrollable;
  final ValueNotifier<int> readingRow;
  final NotificationListenerCallback<ScrollMetricsNotification>
  onMetricsChanged;
  final NotificationListenerCallback<UserScrollNotification> onUserScroll;
  final NotificationListenerCallback<TimelineFoldNotification> onFold;
  final ValueChanged<TimelineTurnAnchor> onNavigate;
  final Widget Function(double inset, bool hideScrollbar) listBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rulerEnabled = ref.watch(
      appearanceProvider.select((prefs) => prefs.showRuler),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final contentInset =
            inset ?? conversationContentInset(constraints.maxWidth);
        final sideSpace = math.max(
          contentInset,
          (constraints.maxWidth - conversationContentMaxWidth) / 2,
        );
        final railWidth = sideSpace >= 40
            ? 32.0
            : math.max(20.0, contentInset - 2);
        final canShowRuler =
            rulerEnabled &&
            anchors.length >= 3 &&
            constraints.maxHeight - 24 >= 144;
        return ValueListenableBuilder<bool>(
          valueListenable: scrollable,
          builder: (context, canScroll, _) {
            final showRuler = canShowRuler && canScroll;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: NotificationListener<TimelineFoldNotification>(
                    onNotification: onFold,
                    child: NotificationListener<UserScrollNotification>(
                      onNotification: onUserScroll,
                      child: NotificationListener<ScrollMetricsNotification>(
                        onNotification: onMetricsChanged,
                        child: listBuilder(contentInset, showRuler),
                      ),
                    ),
                  ),
                ),
                if (showRuler)
                  Positioned(
                    right: sideSpace >= 40 ? 6 : 2,
                    top: 12,
                    bottom: 12,
                    width: railWidth,
                    child: ValueListenableBuilder<int>(
                      valueListenable: readingRow,
                      builder: (context, row, _) => TimelineRuler(
                        anchors: anchors,
                        active: activeTimelineTurn(anchors, row),
                        onNavigate: onNavigate,
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}
