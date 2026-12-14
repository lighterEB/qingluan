/// 解析 ISO 8601 时间戳并格式化为简洁的本地展示文本与完整悬停文本。
({String label, String tooltip})? formatMessageTimestamp(
  String raw, {
  DateTime? now,
}) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final parsed = DateTime.tryParse(trimmed)?.toLocal();
  if (parsed == null) return null;
  final reference = (now ?? DateTime.now()).toLocal();
  final time = '${_two(parsed.hour)}:${_two(parsed.minute)}';
  final full =
      '${parsed.year}-${_two(parsed.month)}-${_two(parsed.day)} $time:${_two(parsed.second)}';
  final sameYear = parsed.year == reference.year;
  final sameDay =
      sameYear &&
      parsed.month == reference.month &&
      parsed.day == reference.day;
  final label = sameDay
      ? time
      : sameYear
      ? '${_two(parsed.month)}-${_two(parsed.day)} $time'
      : '${parsed.year}-${_two(parsed.month)}-${_two(parsed.day)} $time';
  return (label: label, tooltip: full);
}

/// 将单调时钟测得的毫秒耗时格式化为紧凑文本。
String formatDurationMs(int durationMs) {
  if (durationMs < 1000) return '${durationMs}ms';
  final seconds = durationMs / 1000;
  if (seconds < 60) {
    final fixed = seconds >= 10
        ? seconds.toStringAsFixed(0)
        : seconds.toStringAsFixed(1);
    return '${fixed.endsWith('.0') ? fixed.substring(0, fixed.length - 2) : fixed}s';
  }
  final totalSeconds = seconds.round();
  final minutes = totalSeconds ~/ 60;
  final rem = totalSeconds % 60;
  return rem == 0 ? '${minutes}m' : '${minutes}m ${rem}s';
}

String _two(int value) => value.toString().padLeft(2, '0');
