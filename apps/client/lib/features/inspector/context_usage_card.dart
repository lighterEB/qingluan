import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

import '../../l10n/generated/app_localizations.dart';
import 'context_breakdown.dart';
import 'context_breakdown_list.dart';
import 'context_timeline_chart.dart';
import 'inspector_models.dart';

Color contextUsageColor(ColorScheme scheme, double ratio) {
  if (ratio >= 0.95) return scheme.error;
  if (ratio >= 0.85) return Color.lerp(scheme.tertiary, scheme.error, 0.55)!;
  if (ratio >= 0.7) return scheme.tertiary;
  return scheme.primary;
}

class ContextUsageCard extends StatefulWidget {
  const ContextUsageCard({super.key, required this.data});
  final SessionContextData data;
  @override
  State<ContextUsageCard> createState() => _ContextUsageCardState();
}

class _ContextUsageCardState extends State<ContextUsageCard> {
  Timer? _leave;
  UsageMode _mode = UsageMode.delta;
  final _showAll = <String>{};
  void _hover(Set<String> ids) {
    _leave?.cancel();
    if (ids.isNotEmpty) {
      setState(() => _hovered = ids);
      return;
    }
    _leave = Timer(
      const Duration(milliseconds: 115),
      () => setState(() => _hovered = const {}),
    );
  }

  @override
  void dispose() {
    _leave?.cancel();
    super.dispose();
  }

  Set<String> _hovered = const {};
  Set<String> _expanded = const {};
  SessionContextData get data => widget.data;
  @override
  void didUpdateWidget(ContextUsageCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data.sessionId != data.sessionId ||
        data.contextBreakdown == null) {
      _leave?.cancel();
      _showAll.clear();
      _mode = UsageMode.delta;
      _hovered = const {};
      _expanded = const {};
    }
  }

  String? _cacheLabel(AppLocalizations l, SessionContextBreakdown? breakdown) {
    var input = 0, read = 0;
    for (final p
        in breakdown?.timeline ?? const <SessionContextTimelinePoint>[]) {
      if (p.reset) {
        input = 0;
        read = 0;
      }
      input += p.input;
      read += p.cache;
    }
    if (input <= 0) return null;
    return l.contextCacheHit('${(100 * read / input).toStringAsFixed(2)}%');
  }

  void _select(List<SessionContextBreakdownItem> items) {
    final ids = items.map((i) => i.id).toSet();
    final close = ids.length == _expanded.length && ids.containsAll(_expanded);
    setState(() => _expanded = close ? const {} : ids);
    _leave?.cancel();
    _hovered = const {};
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final s = context.surfaces;
    final b = data.contextBreakdown;
    final selection = (
      focus: _hovered.isEmpty ? _expanded : _hovered,
      expanded: _expanded,
      onSelect: _select,
      onHover: _hover,
      showAll: _showAll,
      onMore: (String id) => setState(() => _showAll.add(id)),
    );
    final mismatch = b?.accuracy == 'mismatch';
    final ratio = data.percent == null
        ? null
        : (data.percent! / 100).clamp(0.0, 1.0);
    final color = ratio == null
        ? s.inkMuted
        : contextUsageColor(Theme.of(context).colorScheme, ratio);
    final cache = _cacheLabel(l, b);
    final style = TextStyle(fontSize: 12, color: s.inkSecondary);
    return Column(
      key: const Key('context_usage_card'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [
                  SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(
                      value: ratio ?? 0,
                      color: color,
                      backgroundColor: s.borderStrong,
                      strokeWidth: 2,
                    ),
                  ),
                  Text(
                    ratio == null ? '—' : '${data.percent!.round()}%',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: s.ink,
                    ),
                  ),
                  if (data.tokens != null && data.contextWindow != null)
                    Text(
                      ' · ${formatCompactTokens(data.tokens!)} / ${formatCompactTokens(data.contextWindow!)}',
                      style: style,
                    ),
                  if (cache != null)
                    InkWell(
                      onTap: b?.timeline.isNotEmpty == true
                          ? () => setState(
                              () => _mode = _mode == UsageMode.cache
                                  ? UsageMode.delta
                                  : UsageMode.cache,
                            )
                          : null,
                      child: Text(
                        cache,
                        style: style.copyWith(
                          fontSize: 11,
                          color: _mode == UsageMode.cache ? color : s.inkMuted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            _UsageActions(data: data),
          ],
        ),
        const SizedBox(height: 8),
        if (ratio != null)
          ContextSegmentedBar(
            items: mismatch ? const [] : b?.items ?? const [],
            selection: selection,
            compactAt: b?.compactAt,
            usedTokens: data.tokens,
            windowTokens: data.contextWindow,
            fallbackColor: color,
          )
        else
          Text(l.contextUsageUnknown, style: style),
        if (b != null) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: Text(l.contextUsedBlockTitle, style: style)),
              Text(
                b.accuracy == 'adjusted'
                    ? l.contextAdjusted
                    : l.contextBreakdownEstimated,
                style: style.copyWith(fontSize: 10, color: s.inkMuted),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (mismatch)
            Text(l.contextMismatch, style: style)
          else
            ContextBreakdownBlocks(
              items: b.items,
              total: b.total,
              selection: selection,
            ),
          if (b.timeline.isNotEmpty) ...[
            const SizedBox(height: 8),
            ContextTimelineChart(
              key: ValueKey(data.sessionId),
              points: b.timeline,
              focus: selection.focus,
              mode: _mode,
              onMode: (v) => setState(() => _mode = v),
              window: data.contextWindow,
              compactAt: b.compactAt,
            ),
          ],
          for (final group in ['session', 'config'])
            if (b.items.any((e) => e.group == group)) ...[
              const SizedBox(height: 14),
              ContextBreakdownGroupList(
                sessionId: data.sessionId,
                selection: selection,

                title: group == 'session'
                    ? l.contextGroupSession
                    : l.contextGroupConfig,
                items: b.items.where((e) => e.group == group).toList(),
                total: mismatch ? 0 : b.total,
              ),
            ],
        ],
      ],
    );
  }
}

class _UsageActions extends StatelessWidget {
  const _UsageActions({required this.data});
  final SessionContextData data;
  String get json => const JsonEncoder.withIndent('  ').convert({
    'tokens': data.tokens,
    'contextWindow': data.contextWindow,
    'percent': data.percent,
    'stats': {
      'input': data.inputTokens,
      'output': data.outputTokens,
      'cacheRead': data.cacheReadTokens,
      'cacheWrite': data.cacheWriteTokens,
    },
    'accuracy': data.contextBreakdown?.accuracy,
    'estimated': data.contextBreakdown?.estimated,
    'compactAt': data.contextBreakdown?.compactAt,
    'estimatedTokens': {
      for (final i
          in data.contextBreakdown?.items ??
              const <SessionContextBreakdownItem>[])
        i.id: i.tokens,
    },
    'requests': [
      for (final p
          in data.contextBreakdown?.timeline ??
              const <SessionContextTimelinePoint>[])
        {
          'index': p.index,
          'delta': p.tokens,
          'total': p.cumulative,
          'cacheRead': p.cache,
          'reset': p.reset,
          'category': p.category,
          'categories': p.categories.toList(),
          'input': p.input,
        },
    ],
  });
  Future<void> save(BuildContext context) async {
    final snapshot = json;
    try {
      final location = await getSaveLocation(
        suggestedName: 'context-usage.json',
      );
      if (location != null) await File(location.path).writeAsString(snapshot);
    } on FileSystemException {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.contextSavedError),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: () => showDialog<void>(
            context: context,
            builder: (dialog) => AlertDialog(
              title: Text(l.contextUsageTitle),
              content: SingleChildScrollView(child: SelectableText(json)),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialog),
                  child: Text(
                    MaterialLocalizations.of(context).closeButtonLabel,
                  ),
                ),
              ],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Text(
              l.contextRaw,
              style: TextStyle(color: context.surfaces.inkMuted, fontSize: 11),
            ),
          ),
        ),
        IconButton(
          tooltip: l.contextSave,
          onPressed: () => save(context),
          icon: const Icon(LucideIcons.download, size: 14),
          constraints: const BoxConstraints.tightFor(width: 28, height: 28),
          padding: EdgeInsets.zero,
        ),
      ],
    );
  }
}
