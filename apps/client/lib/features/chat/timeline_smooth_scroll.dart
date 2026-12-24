import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const _discreteWheelThreshold = 16.0;
const _wheelMinDurationMs = 90;
const _wheelMaxDurationMs = 150;
const _nearbyMinDurationMs = 130;
const _nearbyMaxDurationMs = 220;
// 普通换行也应经历多帧；按实际帧间隔计算，不因低帧率累计滞后。
const _followOmega = 46.0;
const _followRestOffset = 0.5;
const _followRestVelocity = 5.0;
const _followSettleSeconds = 0.3;

/// 桌面离散滚轮线性平滑滚动控制器：
/// 在 `ScrollPositionWithSingleContext.pointerScroll` 层接管离散鼠标滚轮，
/// 为单次与连续滚轮做短时线性插值；精密触控板小步幅、
/// Ctrl/Meta 组合键与系统减少动效全部直通原生逻辑，拖动、反向滚轮与程序跳转立即打断。
class LinearWheelScrollController extends ScrollController {
  LinearWheelScrollController({super.keepScrollOffset, this.onWheelDelta});

  final ValueChanged<double>? onWheelDelta;

  void cancelWheel() {
    for (final position in positions) {
      if (position is _LinearWheelScrollPosition) {
        position.cancelWheel();
      }
    }
  }

  /// 当前是否由自动跟随活动驱动。
  bool get isFollowingEnd => positions.any(
    (position) =>
        position is _LinearWheelScrollPosition && position.isFollowingEnd,
  );

  /// 持续追随最新底部位置；活动存续期间内容继续增长无需重启动画。
  void followToEnd() {
    for (final position in positions) {
      if (position is _LinearWheelScrollPosition) position.followToEnd();
    }
  }

  /// 用户主动滚动时立即停止自动跟随。
  void cancelFollow() {
    for (final position in positions) {
      if (position is _LinearWheelScrollPosition) position.cancelFollow();
    }
  }

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _LinearWheelScrollPosition(
    physics: physics,
    context: context,
    oldPosition: oldPosition,
    keepScrollOffset: keepScrollOffset,
    onWheelDelta: onWheelDelta,
  );
}

bool isReadingTimeline(ScrollPosition? position) =>
    position is _LinearWheelScrollPosition && position.isReading;

class _LinearWheelScrollPosition extends ScrollPositionWithSingleContext {
  _LinearWheelScrollPosition({
    required super.physics,
    required super.context,
    super.oldPosition,
    super.keepScrollOffset,
    this.onWheelDelta,
  });

  final ValueChanged<double>? onWheelDelta;

  bool get isFollowingEnd => activity is _FollowEndActivity;

  // 精密触控板的 pointerScroll 在单次事件内就会回到 idle。
  Timer? _wheelQuietPeriod;
  bool get isReading =>
      !isFollowingEnd &&
      (isScrollingNotifier.value || _wheelQuietPeriod != null);

  @override
  void dispose() {
    _wheelQuietPeriod?.cancel();
    super.dispose();
  }

  void cancelWheel() {
    if (activity is _WheelActivity) goIdle();
  }

  void cancelFollow() {
    if (activity is _FollowEndActivity) goIdle();
  }

  void followToEnd() {
    if (!hasPixels || activity is _FollowEndActivity) return;
    final target = math.max(minScrollExtent, maxScrollExtent);
    if (pixels >= target - _followRestOffset) return;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context.storageContext) ?? false;
    if (disableAnimations) {
      jumpTo(target);
      return;
    }
    final motion = _FollowEndMotion(this, pixels);
    beginActivity(_FollowEndActivity(this, motion, vsync: context.vsync));
  }

  @override
  void pointerScroll(double delta) {
    if (delta == 0 || !hasPixels) return;
    onWheelDelta?.call(delta);
    _wheelQuietPeriod?.cancel();
    _wheelQuietPeriod = Timer(const Duration(milliseconds: 96), () {
      _wheelQuietPeriod = null;
    });
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context.storageContext) ?? false;
    final keyboard = HardwareKeyboard.instance;
    if (disableAnimations ||
        delta.abs() < _discreteWheelThreshold ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed) {
      super.pointerScroll(delta);
      return;
    }
    if (maxScrollExtent <= minScrollExtent) return;
    final current = pixels;
    final active = activity;
    final wheel = active is _WheelActivity ? active.motion : null;
    final existing = wheel?.target ?? current;
    final base = (existing - current).sign == delta.sign ? existing : current;
    final nextTarget = (base + delta).clamp(minScrollExtent, maxScrollExtent);
    if ((nextTarget - current).abs() < 0.5) {
      cancelWheel();
      return;
    }
    if (wheel != null) {
      if (nextTarget != existing) wheel.retarget(current, nextTarget);
      return;
    }
    final motion = _WheelMotion()..retarget(current, nextTarget);
    beginActivity(_WheelActivity(this, motion));
  }
}

class _WheelActivity extends DrivenScrollActivity {
  _WheelActivity(ScrollPositionWithSingleContext position, this.motion)
    : super.simulation(position, motion, vsync: position.context.vsync);

  final _WheelMotion motion;
}

class _FollowEndActivity extends DrivenScrollActivity {
  _FollowEndActivity(super.delegate, super.simulation, {required super.vsync})
    : super.simulation();

  // 流式跟随期间仍允许选择文本、打开菜单或拖动滚动。
  @override
  bool get shouldIgnorePointer => false;
}

/// 临界阻尼跟随：读取每帧最新底部位置，连续收敛而不重启动画；
/// 到达底部后短暂驻留，流式输出继续增长时平滑接续。
class _FollowEndMotion extends Simulation {
  _FollowEndMotion(this.position, double start) : _offset = start;

  final ScrollPosition position;
  double _offset;
  double _velocity = 0;
  double _lastTime = 0;
  double? _restSince;

  double get _target =>
      math.max(position.minScrollExtent, position.maxScrollExtent);

  @override
  double x(double time) {
    final target = _target;
    final elapsed = time - _lastTime;
    final dt = math.max(0.0, elapsed);
    _lastTime = time;
    if (target < _offset) {
      _offset = target;
      _velocity = 0;
    }
    if ((target - _offset).abs() <= _followRestOffset &&
        _velocity.abs() <= _followRestVelocity) {
      _offset = target;
      _velocity = 0;
      _restSince ??= time;
      return _offset;
    }
    _restSince = null;
    if (dt <= 0) return _offset;
    final offsetFromTarget = _offset - target;
    const omega = _followOmega;
    final temp = (_velocity + omega * offsetFromTarget) * dt;
    final decay = math.exp(-omega * dt);
    final next = target + (offsetFromTarget + temp) * decay;
    final nextVelocity = (_velocity - omega * temp) * decay;
    if ((next - target).abs() <= _followRestOffset &&
        nextVelocity.abs() <= _followRestVelocity) {
      _offset = target;
      _velocity = 0;
      _restSince = time;
      return _offset;
    }
    _offset = math.max(position.minScrollExtent, math.min(next, target));
    _velocity = nextVelocity;
    return _offset;
  }

  @override
  double dx(double time) => _velocity;

  @override
  bool isDone(double time) {
    final restSince = _restSince;
    final done = restSince != null && time - restSince >= _followSettleSeconds;
    return done;
  }
}

// 连续输入从上一帧的位置和时间开始新线段，避免每次重启 ticker 都停在第零帧。
class _WheelMotion extends Simulation {
  late double target;
  late double _from;
  late double _start;
  late double _duration;
  double _lastFrame = 0;

  void retarget(double current, double next) {
    _from = current;
    target = next;
    _start = _lastFrame;
    final ms = ((next - current).abs() * 0.45).round();
    _duration = ms.clamp(_wheelMinDurationMs, _wheelMaxDurationMs) / 1000;
  }

  @override
  double x(double time) {
    _lastFrame = time;
    if (isDone(time)) return target;
    return _from + (target - _from) * ((time - _start) / _duration);
  }

  @override
  double dx(double time) => isDone(time) ? 0 : (target - _from) / _duration;

  @override
  bool isDone(double time) => time >= _start + _duration;
}

/// 附近目标使用短时线性平移动画；距离极小或启用减少动效时直接跳转。
Future<void> animateOrJumpTimeline(
  ScrollController controller,
  double targetOffset, {
  required bool disableAnimations,
}) async {
  if (!controller.hasClients) return;
  final position = controller.position;
  final clamped = targetOffset.clamp(
    position.minScrollExtent,
    position.maxScrollExtent,
  );
  final distance = (clamped - position.pixels).abs();
  if (disableAnimations || distance < 2) {
    position.jumpTo(clamped);
    return;
  }
  final ms = math.min(
    _nearbyMaxDurationMs,
    math.max(_nearbyMinDurationMs, (distance * 0.22).round()),
  );
  await controller.animateTo(
    clamped,
    duration: Duration(milliseconds: ms),
    curve: Curves.linear,
  );
}
