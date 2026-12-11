import '../../controller/layered_keyboard_controller.dart';
import '../../devices/emulation_time.dart';

/// Calls back at a steady pace while a stick leans, so that a held lean keeps
/// moving the pointer or the wheel.
class MotionTicker {
  /// Creates a ticker on the emulation time of [controller]'s devices.
  MotionTicker(this.controller, this.onTick);

  static const Duration _interval = Duration(milliseconds: 8);

  /// The longest step passed on at once, so a stalled clock cannot jump.
  static const Duration _maxStep = Duration(milliseconds: 50);

  /// The controller whose devices are moved.
  final LayeredKeyboardController controller;

  /// Moves things by the time that went by since the last call.
  final void Function(Duration elapsed) onTick;

  EmulationTimer? _timer;
  Duration _lastTime = Duration.zero;

  /// Starts ticking from now, unless it ticks already.
  void start() {
    final devices = controller.devices;
    if (_timer != null || devices == null) return;
    _lastTime = devices.clock.now;
    _schedule();
  }

  /// Stops ticking.
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  void _schedule() =>
      _timer = controller.devices?.scheduler.schedule(_interval, _tick);

  void _tick() {
    _timer = null;
    final now = controller.devices?.clock.now ?? _lastTime;
    final elapsed = now - _lastTime;
    _lastTime = now;
    _schedule();
    if (elapsed > Duration.zero) {
      onTick(elapsed > _maxStep ? _maxStep : elapsed);
    }
  }
}
