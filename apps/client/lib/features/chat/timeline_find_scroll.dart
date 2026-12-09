import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:super_sliver_list_fork/super_sliver_list_fork.dart';

typedef TimelineRowPosition = ({int row, double top, double height});

/// Read actual visible sliver children, excluding interleaved separators.
TimelineRowPosition? timelineReadingRow(
  GlobalKey key,
  ScrollPosition position,
  int count,
) {
  final render = key.currentContext?.findRenderObject();
  if (render is! RenderSliverMultiBoxAdaptor) return null;
  var child = render.firstChild;
  while (child != null) {
    final index = render.indexOf(child);
    if (index.isEven && index ~/ 2 < count) {
      final top = RenderAbstractViewport.of(child)
          .getOffsetToReveal(child, 0)
          .offset;
      if (top + child.size.height > position.pixels) {
        return (row: index ~/ 2, top: top, height: child.size.height);
      }
    }
    child = render.childAfter(child);
  }
  return null;
}

TimelineRowPosition? laidOutTimelineRow(GlobalKey key, int row) {
  final render = key.currentContext?.findRenderObject();
  if (render is! RenderSliverMultiBoxAdaptor) return null;
  var child = render.firstChild;
  while (child != null) {
    final index = render.indexOf(child);
    if (index == row * 2) {
      return (
        row: row,
        top: RenderAbstractViewport.of(child)
            .getOffsetToReveal(child, 0)
            .offset,
        height: child.size.height,
      );
    }
    if (index > row * 2) return null;
    child = render.childAfter(child);
  }
  return null;
}

/// The indexed list materializes the target directly. Confirm its actual
/// layout before applying the saved intra-row reading offset.
Future<bool> revealTimelineItem({
  required GlobalKey sliverKey,
  required ScrollController controller,
  required ListController listController,
  required int Function() targetIndex,
  required bool Function() isCurrent,
  required double topPadding,
  double rowOffset = 0,
}) async {
  await WidgetsBinding.instance.endOfFrame;
  if (!isCurrent() || !controller.hasClients || !listController.isAttached) {
    return false;
  }
  final target = targetIndex();
  if (target < 0 || target * 2 >= listController.numberOfItems) return false;
  var row = laidOutTimelineRow(sliverKey, target);
  if (row == null) {
    // The separated constructor exposes raw child indexes to the controller.
    listController.jumpToItem(
      index: target * 2,
      scrollController: controller,
      alignment: 0,
    );
    await WidgetsBinding.instance.endOfFrame;
    if (!isCurrent() || !controller.hasClients) return false;
    row = laidOutTimelineRow(sliverKey, targetIndex());
  }
  if (row == null || row.height <= 0) return false;
  listController.cancelPositioning();
  final position = controller.position;
  final offset = row.top + rowOffset.clamp(-topPadding, row.height - 1);
  position.jumpTo(
    offset.clamp(position.minScrollExtent, position.maxScrollExtent),
  );
  return true;
}
