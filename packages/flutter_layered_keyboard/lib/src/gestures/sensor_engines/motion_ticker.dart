import 'dart:async';

import 'package:meta/meta.dart' show experimental;

import 'sensor_engine_context.dart';

/// Calls back at a steady pace while a stick leans, so that a held lean keeps
/// moving the pointer or the wheel.
@experimental
final class MotionTicker {
  /// Creates a ticker reading [context]'s clock, calling [onTick] every
  /// interval.
  MotionTicker(this.context, this.onTick);

  static const Duration _interval = Duration(milliseconds: 8);

  /// The longest step passed on at once, so a stalled timer cannot jump.
  static const Duration _maxStep = Duration(milliseconds: 50);

  /// The context whose clock measures the steps.
  final SensorEngineContext context;

  /// Moves things by the time that went by since the last call.
  final void Function(Duration elapsed) onTick;

  Timer? _timer;
  DateTime? _lastTime;

  /// Starts ticking from now, unless it ticks already.
  void start() {
    if (_timer != null) return;
    _lastTime = context.clock();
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
    // Timers fire late on a busy device, so the step is the time that went
    // by, not the interval: motion keeps its speed under load.
    final now = context.clock();
    final elapsed = now.difference(_lastTime ?? now);
    _lastTime = now;
    _schedule();
    if (elapsed > Duration.zero) {
      onTick(elapsed > _maxStep ? _maxStep : elapsed);
    }
  }
}
