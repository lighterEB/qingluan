import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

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

/// Locate a lazy, variable-height sliver item using the children actually
/// laid out by Flutter. Offsets estimated from an unseen item's height are
/// never treated as a successful result.
Future<bool> revealTimelineItem({
  required GlobalKey sliverKey,
  required ScrollController controller,
  required int Function() targetIndex,
  required bool Function() isCurrent,
  required double topPadding,
  required int itemCount,
  double rowOffset = 0,
}) async {
  // Each unsuccessful step advances past at least one laid-out row or exits.
  for (var step = 0; step <= itemCount * 2; step++) {
    await WidgetsBinding.instance.endOfFrame;
    if (!isCurrent() || !controller.hasClients) return false;
    final render = sliverKey.currentContext?.findRenderObject();
    if (render is! RenderSliverMultiBoxAdaptor || render.firstChild == null) {
      return false;
    }
    final target = targetIndex() * 2; // SliverList.separated interleaves gaps.
    if (target < 0) return false;
    final first = render.firstChild!;
    final last = render.lastChild!;
    final position = controller.position;
    if (render.indexOf(first) <= target && target <= render.indexOf(last)) {
      RenderBox? child = first;
      while (child != null && render.indexOf(child) < target) {
        child = render.childAfter(child);
      }
      if (child == null || render.indexOf(child) != target) return false;
      final viewport = RenderAbstractViewport.of(child);
      final offset =
          viewport.getOffsetToReveal(child, 0).offset +
          rowOffset.clamp(-topPadding, child.size.height - 1);
      position.jumpTo(
        offset.clamp(position.minScrollExtent, position.maxScrollExtent),
      );
      return true;
    }
    final before = target < render.indexOf(first);
    final edge = before ? first : last;
    final offset = render.childScrollOffset(edge)! + topPadding;
    final next = before
        ? offset - position.viewportDimension * .8
        : offset + edge.size.height - position.viewportDimension * .2;
    final clamped = next.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((clamped - position.pixels).abs() < 1) return false;
    position.jumpTo(clamped);
  }
  return false;
}
