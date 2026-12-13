import 'dart:async';

/// A monotonic clock for the emulation.
///
/// Time is counted from an arbitrary origin and never goes backwards, even
/// when the system clock changes. Implementations use a monotonic source such
/// as [Stopwatch], never wall-clock time.
abstract interface class EmulationClock {
  /// The monotonic time since the emulation started.
  Duration get now;
}

/// Runs callbacks after a delay for the emulation.
///
/// Production uses [SystemEmulationScheduler].
abstract interface class EmulationScheduler {
  /// Runs [callback] once after [delay].
  ///
  /// A negative [delay] counts as zero.
  EmulationTimer schedule(Duration delay, void Function() callback);
}

/// A callback scheduled with an [EmulationScheduler].
abstract interface class EmulationTimer {
  /// Whether the callback is still going to run.
  ///
  /// False after it ran or after [cancel].
  bool get isActive;

  /// Stops the callback from running.
  ///
  /// Does nothing when it already ran or was already cancelled.
  void cancel();
}

/// The [EmulationClock] of production: a [Stopwatch] started on construction.
final class SystemEmulationClock implements EmulationClock {
  /// Creates a clock and starts it.
  SystemEmulationClock() : _stopwatch = Stopwatch()..start();

  final Stopwatch _stopwatch;

  @override
  Duration get now => _stopwatch.elapsed;
}

/// The [EmulationScheduler] of production, backed by [Timer].
final class SystemEmulationScheduler implements EmulationScheduler {
  /// Creates a scheduler.
  const SystemEmulationScheduler();

  @override
  EmulationTimer schedule(Duration delay, void Function() callback) =>
      _SystemEmulationTimer(Timer(delay, callback));
}

class _SystemEmulationTimer implements EmulationTimer {
  _SystemEmulationTimer(this._timer);

  final Timer _timer;

  @override
  bool get isActive => _timer.isActive;

  @override
  void cancel() => _timer.cancel();
}
