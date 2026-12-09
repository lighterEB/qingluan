enum QueueDelivery {
  steering('steer'),
  followUp('followUp');

  const QueueDelivery(this.wire);
  final String wire;
}

/// The Runtime is authoritative; queue text is not a timeline message until
/// Pi consumes it and emits its ordinary message lifecycle events.
class SessionQueueSnapshot {
  const SessionQueueSnapshot({
    this.steering = const [],
    this.followUp = const [],
    this.returned = const [],
  });

  final List<String> steering;
  final List<String> followUp;
  final List<String> returned;

  int get pendingCount => steering.length + followUp.length;
  bool get isEmpty => pendingCount == 0 && returned.isEmpty;

  factory SessionQueueSnapshot.fromJson(Map<String, dynamic>? json) {
    List<String> messages(String key) =>
        (json?[key] as List<dynamic>? ?? const []).cast<String>().toList(
          growable: false,
        );
    return SessionQueueSnapshot(
      steering: messages('steering'),
      followUp: messages('followUp'),
      returned: messages('returned'),
    );
  }
}
