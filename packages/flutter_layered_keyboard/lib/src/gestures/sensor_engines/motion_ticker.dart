import 'dart:async';

import '../../controller/layered_keyboard_controller.dart';

/// Calls back at a steady pace while a stick leans, so that a held lean keeps
/// moving the pointer or the wheel.
class MotionTicker {
  /// Creates a ticker for [controller], calling [onTick] every interval.
  MotionTicker(this.controller, this.onTick);

  static const Duration _interval = Duration(milliseconds: 8);

  /// The controller whose devices are moved.
  final LayeredKeyboardController controller;

  /// Moves things by the time that went by since the last call.
  final void Function(Duration elapsed) onTick;

  Timer? _timer;

  /// Starts ticking from now, unless it ticks already.
  void start() {
    if (_timer != null) return;
    _schedule();
  }

  /// Stops ticking.
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  void _schedule() => _timer = Timer(_interval, _tick);

  void _tick() {
    _timer = null;
    // The timer is the clock: one tick counts one interval, so a stalled
    // frame slows the motion instead of making it jump.
    _schedule();
    onTick(_interval);
  }
}
