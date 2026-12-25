import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'message_markdown.dart';
import 'timeline_smooth_scroll.dart';

/// 只平滑已经挂载的正文追加。首包、切回会话和历史快照不重播。
class StreamingMarkdown extends StatefulWidget {
  const StreamingMarkdown({
    super.key,
    required this.text,
    required this.animate,
    required this.onOpenHtml,
  });

  final String text;
  final bool animate;
  final ValueChanged<String> onOpenHtml;

  // 增量恰好落在代理对中间时，等待低代理到达再交给 Markdown。
  String get _target {
    if (!animate || text.isEmpty) return text;
    final last = text.codeUnitAt(text.length - 1);
    return last >= 0xd800 && last <= 0xdbff
        ? text.substring(0, text.length - 1)
        : text;
  }

  @override
  State<StreamingMarkdown> createState() => _StreamingMarkdownState();
}

class _StreamingMarkdownState extends State<StreamingMarkdown> {
  // MarkdownBody 在 data 变化时整篇解析；合并相邻增量，不逐帧重建。
  static const _interval = Duration(milliseconds: 48);
  static const _catchUpSteps = 3;
  late String _visible = widget._target;
  Timer? _timer;
  int _step = 0;
  int _deferredTicks = 0;

  @override
  void didUpdateWidget(StreamingMarkdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    final text = widget._target;
    final previous = oldWidget._target;
    if (widget.animate && text == previous) return;
    if (!widget.animate || !text.startsWith(previous)) {
      _timer?.cancel();
      _timer = null;
      _visible = text;
      _deferredTicks = 0;
      _step = 0;
      return;
    }
    final pending = text.length - _visible.length;
    _step = math.max(_step, (pending / _catchUpSteps).ceil());
    _timer ??= Timer(_interval, _advance);
  }

  void _advance() {
    _timer = null;
    final text = widget._target;
    // 滚动手势优先。只合并视图更新，不延迟接收；最迟五个周期显示最新内容。
    final reading = isReadingTimeline(Scrollable.maybeOf(context)?.position);
    if (reading && _deferredTicks < 4) {
      _deferredTicks++;
      _timer = Timer(_interval, _advance);
      return;
    }
    final target = _deferredTicks > 0
        ? text.length
        : math.min(text.length, _visible.length + _step);
    _deferredTicks = 0;
    // 按 UTF-16 长度估算追赶速度，实际截断点向后对齐到完整字素。
    final boundary = CharacterRange.at(text, target);
    final end = text.length - boundary.stringAfterLength;
    setState(() => _visible = text.substring(0, end));
    if (end < text.length) {
      _timer = Timer(_interval, _advance);
    } else {
      _step = 0;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MessageMarkdown(
    text: _visible,
    onOpenHtml: widget.onOpenHtml,
    animateNewBlocks: widget.animate,
  );
}
