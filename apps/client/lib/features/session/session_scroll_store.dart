import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef SessionReadingAnchor = ({String messageId, double offset});

/// 按会话保存在内存中、不触发 Riverpod 重建的阅读偏移与锚点表。
class SessionScrollStore {
  final _scrollOffsets = <String, double>{};
  final _readingAnchors = <String, SessionReadingAnchor>{};

  Map<String, double> get scrollOffsets => Map.unmodifiable(_scrollOffsets);

  Map<String, SessionReadingAnchor> get readingAnchors =>
      Map.unmodifiable(_readingAnchors);

  double? offsetFor(String sessionId) => _scrollOffsets[sessionId];

  SessionReadingAnchor? anchorFor(String sessionId) =>
      _readingAnchors[sessionId];

  void save(
    String sessionId,
    double offset, {
    SessionReadingAnchor? anchor,
    bool followLatest = false,
  }) {
    if (followLatest) {
      _scrollOffsets.remove(sessionId);
      _readingAnchors.remove(sessionId);
      return;
    }
    _scrollOffsets[sessionId] = offset;
    if (anchor == null) {
      _readingAnchors.remove(sessionId);
    } else {
      _readingAnchors[sessionId] = anchor;
    }
  }

  void remove(String sessionId) {
    _scrollOffsets.remove(sessionId);
    _readingAnchors.remove(sessionId);
  }
}

final sessionScrollStoreProvider = Provider<SessionScrollStore>(
  (ref) => SessionScrollStore(),
);
