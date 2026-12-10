import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import 'timeline_fold.dart';
import 'timeline_ruler.dart';

/// Owns the visual arrangement of the message list and reading ruler.
/// Navigation and reading intent remain in MessageTimeline.
class TimelineViewport extends StatelessWidget {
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
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final contentInset =
          inset ?? conversationContentInset(constraints.maxWidth);
      final canShowRuler =
          anchors.length >= 3 && constraints.maxHeight - 24 >= 144;
      return ValueListenableBuilder<bool>(
        valueListenable: scrollable,
        builder: (context, canScroll, _) {
          final showRuler = canShowRuler && canScroll;
          return Stack(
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
                  right: 2,
                  top: 12,
                  bottom: 12,
                  width: contentInset - 2,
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
