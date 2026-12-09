import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 消息时间线是否处于「离开底部」状态。
///
/// 由 MessageTimeline 在滚动时更新，工作台据此在输入区上方显示渐变淡出层
/// （对齐 v5.9 原型的 .away-from-bottom .composer-dock::before）。
/// 同一时刻只有一个时间线可见，故用单一 bool 足够。
class TimelineScrollNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setAwayFromBottom(bool value) => state = value;
}

final timelineAwayFromBottomProvider =
    NotifierProvider<TimelineScrollNotifier, bool>(TimelineScrollNotifier.new);

class TimelineNewContentNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setNewContent(bool value) {
    if (state != value) state = value;
  }
}

final timelineNewContentProvider =
    NotifierProvider<TimelineNewContentNotifier, bool>(
      TimelineNewContentNotifier.new,
    );

typedef TimelineScrollCommand = void Function(String sessionId);

/// 时间线的「回到底部」命令入口。
///
/// 按钮绘制在输入区上方、渐变层之外，避免被渐变淡出层压暗；
/// MessageTimeline 在挂载时注册真实滚动实现。
class TimelineScrollCommandNotifier extends Notifier<void> {
  TimelineScrollCommand? _command;

  @override
  void build() {}

  void register(TimelineScrollCommand command) => _command = command;

  void unregister(TimelineScrollCommand command) {
    if (_command == command) _command = null;
  }

  void trigger(String sessionId) => _command?.call(sessionId);
}

final timelineScrollCommandProvider =
    NotifierProvider<TimelineScrollCommandNotifier, void>(
      TimelineScrollCommandNotifier.new,
    );
