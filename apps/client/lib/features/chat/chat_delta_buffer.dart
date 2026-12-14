import 'dart:async';

typedef CoalescedDelta = ({
  String sessionId,
  String messageId,
  String kind,
  String delta,
});

class _PendingDelta {
  _PendingDelta(this.sessionId, this.messageId, this.kind, String initial)
    : buffer = StringBuffer(initial);

  final String sessionId;
  final String messageId;
  final String kind;
  final StringBuffer buffer;
}

/// 高频流式增量合批器：首包立即下发以保持首字低延迟，冷却窗口内的连续增量按序合并并在窗口结束或边界事件前 flush。
class ChatDeltaBuffer {
  ChatDeltaBuffer({
    required this.onFlush,
    this.interval = const Duration(milliseconds: 24),
  });

  final void Function(List<CoalescedDelta> batch) onFlush;
  final Duration interval;
  final _pending = <_PendingDelta>[];
  Timer? _timer;

  bool get hasPending => _pending.isNotEmpty;

  void add({
    required String sessionId,
    required String messageId,
    required String kind,
    required String delta,
  }) {
    if (delta.isEmpty) return;
    if (_timer == null && _pending.isEmpty) {
      onFlush([
        (sessionId: sessionId, messageId: messageId, kind: kind, delta: delta),
      ]);
      _timer = Timer(interval, _onTimer);
      return;
    }
    final last = _pending.lastOrNull;
    if (last != null &&
        last.sessionId == sessionId &&
        last.messageId == messageId &&
        last.kind == kind) {
      last.buffer.write(delta);
    } else {
      _pending.add(_PendingDelta(sessionId, messageId, kind, delta));
    }
    _timer ??= Timer(interval, _onTimer);
  }

  void _onTimer() {
    _timer = null;
    if (_pending.isEmpty) return;
    flush();
    _timer = Timer(interval, _onTimer);
  }

  void flush() {
    if (_pending.isEmpty) return;
    final batch = _pending
        .map(
          (entry) => (
            sessionId: entry.sessionId,
            messageId: entry.messageId,
            kind: entry.kind,
            delta: entry.buffer.toString(),
          ),
        )
        .toList(growable: false);
    _pending.clear();
    onFlush(batch);
  }

  void discardSession(String sessionId) {
    _pending.removeWhere((entry) => entry.sessionId == sessionId);
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
    _pending.clear();
  }
}
