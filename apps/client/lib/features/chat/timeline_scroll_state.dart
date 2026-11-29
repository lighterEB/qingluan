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
