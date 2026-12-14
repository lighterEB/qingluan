import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const _discreteWheelThreshold = 16.0;
const _wheelMinDurationMs = 90;
const _wheelMaxDurationMs = 150;
const _nearbyMinDurationMs = 130;
const _nearbyMaxDurationMs = 220;

/// 桌面离散滚轮线性平滑滚动控制器：
/// 在 `ScrollPositionWithSingleContext.pointerScroll` 层接管离散鼠标滚轮，
/// 为单次与连续滚轮做短时 `Curves.linear` 匀速插值；精密触控板小步幅、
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

class _LinearWheelScrollPosition extends ScrollPositionWithSingleContext {
  _LinearWheelScrollPosition({
    required super.physics,
    required super.context,
    super.oldPosition,
    super.keepScrollOffset,
    this.onWheelDelta,
  });

  final ValueChanged<double>? onWheelDelta;
  double? _wheelTarget;
  bool _startingWheel = false;

  void cancelWheel() {
    if (_wheelTarget == null) return;
    _wheelTarget = null;
    if (hasPixels) jumpTo(pixels);
  }

  @override
  void beginActivity(ScrollActivity? newActivity) {
    if (!_startingWheel) _wheelTarget = null;
    super.beginActivity(newActivity);
  }

  @override
  void pointerScroll(double delta) {
    if (delta == 0 || !hasPixels) return;
    onWheelDelta?.call(delta);
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context.storageContext) ?? false;
    final keyboard = HardwareKeyboard.instance;
    if (disableAnimations ||
        delta.abs() < _discreteWheelThreshold ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed) {
      _wheelTarget = null;
      super.pointerScroll(delta);
      return;
    }
    if (maxScrollExtent <= minScrollExtent) return;
    final current = pixels;
    final existing = _wheelTarget;
    final reversing =
        existing != null && (existing - current).sign != delta.sign;
    final base = (existing == null || reversing) ? current : existing;
    final nextTarget = (base + delta).clamp(minScrollExtent, maxScrollExtent);
    if ((nextTarget - current).abs() < 0.5) return;
    final remaining = (nextTarget - current).abs();
    final ms = math.min(
      _wheelMaxDurationMs,
      math.max(_wheelMinDurationMs, (remaining * 0.45).round()),
    );
    _startingWheel = true;
    _wheelTarget = nextTarget;
    try {
      unawaited(
        animateTo(
          nextTarget,
          duration: Duration(milliseconds: ms),
          curve: Curves.linear,
        ).whenComplete(() {
          if (_wheelTarget == nextTarget &&
              (pixels - nextTarget).abs() <= 0.5) {
            _wheelTarget = null;
          }
        }),
      );
    } finally {
      _startingWheel = false;
    }
  }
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
