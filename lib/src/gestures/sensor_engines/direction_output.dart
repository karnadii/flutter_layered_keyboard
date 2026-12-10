import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../controller/layered_keyboard_controller.dart';
import '../../devices/emulation_time.dart';
import '../../feedback/keyboard_feedback.dart';
import '../../models/key_binding.dart';
import '../../models/keyboard_action.dart';
import '../../models/keyboard_output.dart';
import '../../models/sensor_binding.dart';
import '../key_repeat_scheduler.dart';
import '../region_direction.dart';

/// One key that a held direction pressed.
class _DirectionKey {
  _DirectionKey(this.key, {required this.isHeld, required this.repeats});

  /// The instance that went down, which is the one that has to come up.
  final KeyBinding key;

  /// Whether the key stays down, instead of being tapped.
  final bool isHeld;

  /// Whether this side repeats it.
  final bool repeats;
}

/// Presses the keys of the directions that a stick or a D-pad holds.
///
/// - With [DirectionRepeat.hold], a key that drives the emulated devices stays
///   down and the host repeats it. A key that types is tapped and repeated with
///   the keyboard's key repeat timing.
/// - With [DirectionRepeat.pulsed], every key is tapped and repeated.
///
/// With [KeyboardOutput.both] a held key that also types is tapped and repeated
/// as text.
///
/// A direction that is held keeps the key it pressed when the layer changes.
/// The next direction takes its key from the new layer.
class DirectionOutput {
  /// Creates an output that repeats with [defaultRepeat] when a binding leaves
  /// it open.
  ///
  /// [pulseInterval] is the wait before the next pulse. Without it pulses use
  /// the keyboard's key repeat timing.
  DirectionOutput({
    required this.controller,
    required this.defaultRepeat,
    this.pulseInterval,
  });

  /// The controller the keys go through.
  final LayeredKeyboardController controller;

  /// How directions repeat when the binding does not say.
  final DirectionRepeat defaultRepeat;

  /// The wait before the next pulse, asked again before each one.
  final Duration Function()? pulseInterval;

  Set<RegionDirection> _directions = const {};

  // Two directions with a diagonal key of their own share one entry.
  final Map<Set<RegionDirection>, _DirectionKey?> _keys = {};

  KeyRepeatScheduler? _scheduler;
  EmulationTimer? _pulseTimer;
  int _pulseCount = 0;

  // Times are those of pointer events, as a keyboard without devices has no
  // other clock that tests can control.
  Duration _pulseStart = Duration.zero;
  Duration _pulseWait = Duration.zero;
  bool _usesPulseInterval = false;

  /// The directions held now.
  Set<RegionDirection> get directions => _directions;

  /// Replaces the held directions, pressing the new ones' keys of [binding].
  ///
  /// [timeStamp] is the time of the pointer event behind it. The same
  /// directions again only shorten or stretch the wait for the next pulse to
  /// what [pulseInterval] says now.
  void update(
    Set<RegionDirection> directions,
    DirectionBinding? binding,
    KeyboardFeedback feedback, {
    Duration timeStamp = Duration.zero,
  }) {
    if (setEquals(directions, _directions)) {
      _retimePulse(feedback, timeStamp);
      return;
    }
    _pulseStart = timeStamp;
    _directions = Set.of(directions);
    final wanted = _partsOf(directions, binding);
    for (final part in _keys.keys.toList()) {
      if (!wanted.any((other) => setEquals(other, part))) {
        _release(_keys.remove(part));
      }
    }
    _stopRepeat();
    final repeat = binding?.repeat ?? defaultRepeat;
    _usesPulseInterval =
        repeat == DirectionRepeat.pulsed && pulseInterval != null;
    KeyBinding? pressed;
    for (final part in wanted) {
      if (_keys.keys.any((other) => setEquals(other, part))) continue;
      final action = _actionOf(part, binding);
      final key = action == null || action is NoopAction
          ? null
          : _press(keyForDirection(action), repeat);
      _keys[part] = key;
      pressed ??= key?.key;
    }
    // A diagonal adds two directions with one push, which answers once.
    if (pressed != null) {
      feedback.perform(
        KeyboardFeedbackEvent(KeyboardFeedbackType.press, key: pressed),
      );
    }
    _startRepeat(feedback);
  }

  static List<Set<RegionDirection>> _partsOf(
    Set<RegionDirection> directions,
    DirectionBinding? binding,
  ) => directions.length == 2 && _actionOf(directions, binding) != null
      ? [directions]
      : [
          for (final direction in directions) {direction},
        ];

  static KeyboardAction? _actionOf(
    Set<RegionDirection> part,
    DirectionBinding? binding,
  ) {
    if (binding == null) return null;
    final isUp = part.contains(RegionDirection.up);
    final isDown = part.contains(RegionDirection.down);
    final isLeft = part.contains(RegionDirection.left);
    if (part.length == 1) {
      return isUp
          ? binding.up
          : isDown
          ? binding.down
          : isLeft
          ? binding.left
          : binding.right;
    }
    if (isUp) return isLeft ? binding.upLeft : binding.upRight;
    return isLeft ? binding.downLeft : binding.downRight;
  }

  bool get _typesText => controller.output != KeyboardOutput.emulatedDevices;

  _DirectionKey _press(KeyBinding key, DirectionRepeat repeat) {
    final isDevice = controller.isDeviceKey(key);
    final isLayerKey = key.action is LayerMomentaryAction;
    // Text waits for the lift, so it is tapped like a text key.
    final isText = controller.typesOnHost(key.action);
    if (repeat == DirectionRepeat.hold &&
        ((isDevice && !isText) || isLayerKey)) {
      controller.pressKey(key);
      final types =
          !isLayerKey &&
          _typesText &&
          !controller.isExplicitDeviceAction(key.action);
      // The device holds the key and the host repeats it; the text side still
      // needs its own tap and repeat.
      if (types) controller.tapKey(key);
      return _DirectionKey(key, isHeld: true, repeats: types);
    }
    controller.tapKeyForOutput(key);
    return _DirectionKey(key, isHeld: false, repeats: true);
  }

  void _release(_DirectionKey? pressed) {
    if (pressed == null || !pressed.isHeld) return;
    if (controller.isDeviceKey(pressed.key)) {
      controller.completeDevicePress(pressed.key);
    }
    controller.releaseKey(pressed.key);
  }

  /// Stops repeating while the surface is away, keeping what is held.
  void pause() => _stopRepeat();

  /// Starts repeating again when the surface comes back.
  void resume(KeyboardFeedback feedback) {
    if (_scheduler != null || _pulseTimer != null) return;
    _startRepeat(feedback);
  }

  /// Releases what is held and forgets the directions.
  void stop() {
    _stopRepeat();
    final keys = _keys.values.toList();
    _keys.clear();
    _directions = const {};
    keys.forEach(_release);
  }

  Iterable<_DirectionKey> get _repeating =>
      _keys.values.nonNulls.where((key) => key.repeats);

  void _startRepeat(KeyboardFeedback feedback) {
    if (_repeating.isEmpty) return;
    if (_usesPulseInterval) {
      _pulseCount = 0;
      _schedulePulse(feedback);
      return;
    }
    late final KeyRepeatScheduler scheduler;
    scheduler = KeyRepeatScheduler(
      controller.repeatConfig,
      () => _repeatAll(scheduler.tickCount, feedback),
    );
    _scheduler = scheduler;
    scheduler.start();
  }

  void _schedulePulse(KeyboardFeedback feedback) {
    _pulseWait = pulseInterval!();
    _startPulseTimer(_pulseWait, feedback);
  }

  void _startPulseTimer(Duration wait, KeyboardFeedback feedback) {
    void pulse() {
      _pulseStart += _pulseWait;
      _pulse(feedback);
    }

    _pulseTimer?.cancel();
    // Without devices there is no emulation time, so an ordinary timer does.
    _pulseTimer =
        controller.devices?.scheduler.schedule(wait, pulse) ??
        _PlainTimer(Timer(wait, pulse));
  }

  void _pulse(KeyboardFeedback feedback) {
    _pulseTimer?.cancel();
    _pulseTimer = null;
    _pulseCount++;
    _repeatAll(_pulseCount, feedback);
    _schedulePulse(feedback);
  }

  /// Fits the running wait to how far the stick leans now.
  ///
  /// The wait began when the finger had barely left the middle, so a quick
  /// push would otherwise sit out the slowest one.
  void _retimePulse(KeyboardFeedback feedback, Duration now) {
    if (_pulseTimer == null) return;
    final wait = pulseInterval!();
    if (wait == _pulseWait) return;
    final elapsed = now - _pulseStart;
    final remaining = elapsed.isNegative ? wait : wait - elapsed;
    if (remaining <= Duration.zero) {
      _pulseStart = now;
      _pulse(feedback);
      return;
    }
    _pulseWait = wait;
    _startPulseTimer(remaining, feedback);
  }

  void _repeatAll(int tickCount, KeyboardFeedback feedback) {
    for (final pressed in _repeating.toList()) {
      controller.repeatKey(pressed.key);
      if (!pressed.isHeld && controller.isDeviceKey(pressed.key)) {
        controller.tapDeviceAction(pressed.key.action);
      }
      if (tickCount % 3 == 0) {
        feedback.perform(
          KeyboardFeedbackEvent(KeyboardFeedbackType.repeat, key: pressed.key),
        );
      }
    }
  }

  void _stopRepeat() {
    _scheduler?.stop();
    _scheduler = null;
    _pulseTimer?.cancel();
    _pulseTimer = null;
  }
}

/// The key that a direction with [action] presses.
KeyBinding keyForDirection(KeyboardAction action) {
  for (final direction in RegionDirection.values) {
    // The arrows keep the key that the keyboard's own arrow keys use.
    if (direction.binding.action == action) return direction.binding;
  }
  return KeyBinding(action: action, label: action.defaultLabel);
}

/// An [EmulationTimer] around a plain [Timer], for a keyboard without devices.
class _PlainTimer implements EmulationTimer {
  _PlainTimer(this._timer);

  final Timer _timer;

  @override
  bool get isActive => _timer.isActive;

  @override
  void cancel() => _timer.cancel();
}
