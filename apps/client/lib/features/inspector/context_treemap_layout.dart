import 'dart:math' as math;
import 'dart:ui';

import 'inspector_models.dart';

const _minorShare = 0.018;
typedef _Cell = ({List<SessionContextBreakdownItem> items, double area});

/// 每次沿短边排一列或一行；新增项会使最差长宽比变大时换行。
void layoutContextMap(
  List<SessionContextBreakdownItem> items,
  int total,
  Size size,
  void Function(List<SessionContextBreakdownItem>, Rect) place,
) {
  if (total <= 0 || size.isEmpty) return;
  final sorted = [...items]..sort((a, b) => b.tokens.compareTo(a.tokens));
  final minor = sorted.where((i) => i.tokens / total < _minorShare).toList();
  final unit = size.width * size.height / total;
  final cells = <_Cell>[
    for (final i in sorted)
      if (i.tokens / total >= _minorShare) (items: [i], area: i.tokens * unit),
    if (minor.isNotEmpty)
      (
        items: minor,
        area: minor.fold<double>(0, (n, i) => n + i.tokens * unit),
      ),
  ]..sort((a, b) => b.area.compareTo(a.area));
  var box = Offset.zero & size;
  for (var start = 0; start < cells.length;) {
    final side = box.shortestSide;
    if (side <= 0) break;
    var end = start;
    var area = 0.0;
    var worst = double.infinity;
    while (end < cells.length) {
      final next = area + cells[end].area;
      final width = next / side;
      final aspect = math.max(
        cells[start].area / (width * width),
        width * width / cells[end].area,
      );
      if (aspect > worst) break;
      area = next;
      worst = aspect;
      end++;
    }
    final vertical = box.width >= box.height;
    final thickness = area / side;
    var offset = 0.0;
    for (final cell in cells.getRange(start, end)) {
      final length = cell.area / thickness;
      place(
        cell.items,
        vertical
            ? Rect.fromLTWH(box.left, box.top + offset, thickness, length)
            : Rect.fromLTWH(box.left + offset, box.top, length, thickness),
      );
      offset += length;
    }
    box = Rect.fromLTRB(
      box.left + (vertical ? thickness : 0),
      box.top + (vertical ? 0 : thickness),
      box.right,
      box.bottom,
    );
    start = end;
  }
}
