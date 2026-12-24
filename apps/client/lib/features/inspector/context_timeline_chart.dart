import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'context_breakdown.dart';
import 'inspector_models.dart';

enum UsageMode { delta, total, cache }

class ContextTimelineChart extends StatelessWidget {
  const ContextTimelineChart({
    super.key,
    required this.points,
    required this.focus,
    required this.mode,
    required this.onMode,
    required this.window,
    required this.compactAt,
  });
  final List<SessionContextTimelinePoint> points;
  final Set<String> focus;
  final UsageMode mode;
  final ValueChanged<UsageMode> onMode;
  final int? window, compactAt;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final s = context.surfaces;
    final small = TextStyle(fontSize: 11, color: s.inkMuted);
    final labels = [l.chartDelta, l.chartTotal, l.chartCache];
    final title = [l.contextTimelineTitle, l.chartHistory, l.contextCacheRate];
    final values = points
        .map(
          (p) => switch (mode) {
            UsageMode.delta => p.tokens,
            UsageMode.total => p.cumulative,
            UsageMode.cache =>
              p.input > 0 ? (100 * p.cache / p.input).round() : null,
          },
        )
        .whereType<int>();
    final peak = values.isEmpty ? null : values.reduce(math.max);
    final peakText = peak == null
        ? '—'
        : mode == UsageMode.cache
        ? '$peak%'
        : formatCompactTokens(peak);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title[mode.index],
                style: TextStyle(fontSize: 12, color: s.inkSecondary),
              ),
            ),
            for (final m in UsageMode.values)
              Semantics(
                selected: m == mode,
                child: InkWell(
                  onTap: () => onMode(m),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 6,
                    ),
                    child: Text(
                      labels[m.index],
                      style: small.copyWith(
                        color: m == mode ? s.ink : s.inkMuted,
                        fontWeight: m == mode ? FontWeight.w600 : null,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        Container(
          key: const Key('context_timeline_chart'),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: s.subtle,
            border: Border.all(color: s.border),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Column(
            children: [
              SizedBox(
                height: 56,
                child: LayoutBuilder(
                  builder: (context, bounds) {
                    final bins = _bins(
                      points,
                      math.max(1, (bounds.maxWidth / 6).floor()),
                      mode,
                    );
                    return CustomPaint(
                      painter: _Plot(
                        bins,
                        mode,
                        focus,
                        window,
                        compactAt,
                        context,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final bin in bins)
                            Expanded(
                              child: Tooltip(
                                message:
                                    '${bin.range} · ${labels[mode.index]} ${bin.value == null
                                        ? '—'
                                        : mode == UsageMode.cache
                                        ? '${bin.value!.toStringAsFixed(1)}%'
                                        : bin.value!.round()}${bin.reset ? ' · ${l.chartReset}' : ''}',
                                child: const SizedBox.expand(),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '#${points.first.index} · ${formatCompactTokens(points.first.cumulative)}      ${l.chartPeak(peakText)}      #${points.last.index} · ${formatCompactTokens(points.last.cumulative)}',
                  style: small,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

typedef _Bin = ({
  String range,
  double? value,
  String category,
  Set<String> ids,
  bool reset,
});
List<_Bin> _bins(
  List<SessionContextTimelinePoint> points,
  int maxCols,
  UsageMode mode,
) {
  final cols = mode == UsageMode.total
      ? points.length
      : math.min(points.length, maxCols);
  final result = <_Bin>[];
  for (var i = 0; i < cols; i++) {
    final group = points.sublist(
      i * points.length ~/ cols,
      (i + 1) * points.length ~/ cols,
    );
    final ids = <String>{};
    int input = 0, cache = 0;
    double? delta;
    var largest = group.first;
    for (final p in group) {
      ids.addAll(p.categories.isEmpty ? {p.category} : p.categories);
      input += p.input;
      cache += p.cache;
      if (p.tokens != null) {
        delta = (delta ?? 0.0) + p.tokens!;
      }
      if ((p.tokens ?? 0).abs() > (largest.tokens ?? 0).abs()) largest = p;
    }
    final value = switch (mode) {
      UsageMode.delta => delta,
      UsageMode.cache => input > 0 ? 100 * cache / input : null,
      UsageMode.total => group.last.cumulative.toDouble(),
    };
    result.add((
      range: group.length == 1
          ? '#${group.first.index}'
          : '#${group.first.index}–${group.last.index}',
      value: value,
      category: largest.category,
      ids: ids,
      reset: group.any((p) => p.reset),
    ));
  }
  return result;
}

class _Plot extends CustomPainter {
  _Plot(
    this.bins,
    this.mode,
    this.focus,
    this.window,
    this.compactAt,
    BuildContext context,
  ) : scheme = Theme.of(context).colorScheme,
      s = context.surfaces,
      l = AppLocalizations.of(context)!;
  final List<_Bin> bins;
  final UsageMode mode;
  final Set<String> focus;
  final int? window, compactAt;
  final ColorScheme scheme;
  final QingluanSurfaceColors s;
  final AppLocalizations l;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = s.border;
    for (double x = 3; x < size.width; x += 6) {
      for (double y = 3; y < size.height; y += 6) {
        canvas.drawCircle(Offset(x, y), 0.65, paint);
      }
    }
    final values = bins.map((p) => p.value).whereType<double>();
    final low = values.fold<double>(0, math.min);
    final high = mode == UsageMode.cache
        ? 100.0
        : values.fold<double>(
            mode == UsageMode.total ? (window ?? 1).toDouble() : 1,
            math.max,
          );
    double y(double v) =>
        size.height - 3 - (v - low) / (high - low) * (size.height - 6);
    final width = size.width / bins.length;
    if (mode == UsageMode.total && compactAt != null) {
      paint.color = scheme.tertiary;
      final top = y(compactAt!.toDouble());
      canvas.drawLine(Offset(0, top), Offset(size.width, top), paint);
    }
    Offset? previous;
    for (final (i, bin) in bins.indexed) {
      final n = bin.value;
      if (n == null) continue;
      if (mode == UsageMode.total) {
        final point = Offset((i + 0.5) * width, y(n));
        paint.color = scheme.primary;
        paint.strokeWidth = 1.6;
        if (previous != null && !bin.reset) {
          canvas.drawLine(previous, point, paint);
        } else {
          canvas.drawCircle(point, 1.6, paint);
        }
        previous = point;
        continue;
      }
      final dim =
          mode == UsageMode.delta &&
          focus.isNotEmpty &&
          !bin.ids.any(focus.contains);
      final color = mode == UsageMode.cache
          ? (n < 50 && i > 0 ? scheme.tertiary : s.success)
          : contextCategoryStyle(bin.category, l, scheme, s).color;
      paint.color = color.withValues(alpha: dim ? 0.18 : 0.84);
      if (n != 0) {
        canvas.drawRect(
          Rect.fromLTWH(
            i * width + 0.6,
            math.min(y(0), y(n)),
            math.max(0.5, width - 1.2),
            math.max(1, (y(n) - y(0)).abs()),
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Plot old) => true;
}
