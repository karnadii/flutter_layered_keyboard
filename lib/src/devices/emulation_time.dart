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
/// Production uses [SystemEmulationScheduler]; tests use
/// [FakeEmulationScheduler] and move time by hand.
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

/// A clock and scheduler that only move when a test says so.
///
/// Meant for tests: pass one as both the clock and the scheduler of an
/// `EmulatedDevices`, then call [advance] to fire due callbacks. Production
/// uses [SystemEmulationClock] and [SystemEmulationScheduler].
final class FakeEmulationScheduler
    implements EmulationClock, EmulationScheduler {
  /// Creates a fake at [start], which defaults to zero.
  FakeEmulationScheduler({Duration start = Duration.zero}) : _now = start;

  final List<_FakeTimer> _timers = [];
  Duration _now;
  int _sequence = 0;

  @override
  Duration get now => _now;

  @override
  EmulationTimer schedule(Duration delay, void Function() callback) {
    final timer = _FakeTimer(
      due: _now + (delay < Duration.zero ? Duration.zero : delay),
      sequence: _sequence++,
      callback: callback,
    );
    _timers.add(timer);
    return timer;
  }

  /// Moves time forward by [duration], firing due callbacks in time order.
  ///
  /// Callbacks scheduled while advancing fire in the same call when they are
  /// due before the end. `now` is a callback's due time while it runs, so a
  /// callback scheduling another sees the right start. Timers due at the same
  /// moment fire in the order they were scheduled.
  void advance(Duration duration) {
    if (duration < Duration.zero) {
      throw ArgumentError.value(duration, 'duration', 'must not be negative');
    }
    final target = _now + duration;
    while (true) {
      _FakeTimer? next;
      for (final timer in _timers) {
        if (!timer._isActive || timer.due > target) continue;
        if (next == null ||
            timer.due < next.due ||
            (timer.due == next.due && timer.sequence < next.sequence)) {
          next = timer;
        }
      }
      if (next == null) break;
      _now = next.due;
      _timers.remove(next);
      next._fire();
    }
    _now = target;
  }
}

class _FakeTimer implements EmulationTimer {
  _FakeTimer({
    required this.due,
    required this.sequence,
    required this.callback,
  });

  final Duration due;
  final int sequence;
  final void Function() callback;
  bool _isActive = true;

  @override
  bool get isActive => _isActive;

  @override
  void cancel() => _isActive = false;

  void _fire() {
    if (!_isActive) return;
    _isActive = false;
    callback();
  }
}
