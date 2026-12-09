import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Manual layout changes should not be mistaken for streamed new content.
class TimelineFoldNotification extends Notification {
  const TimelineFoldNotification();
}

void toggleTimelineFold(BuildContext context, VoidCallback toggle) {
  const TimelineFoldNotification().dispatch(context);
  toggle();
}

/// Keep the control reachable when collapsing removes content above it.
class TimelineFoldButton extends StatelessWidget {
  const TimelineFoldButton({
    super.key,
    required this.expanded,
    required this.label,
    required this.onToggle,
  });

  final bool expanded;
  final String label;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () {
        toggleTimelineFold(context, onToggle);
        if (expanded) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted && Scrollable.maybeOf(context) != null) {
              unawaited(
                Scrollable.ensureVisible(
                  context,
                  alignmentPolicy:
                      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
                ),
              );
            }
          });
        }
      },
      child: Text(label),
    );
  }
}
