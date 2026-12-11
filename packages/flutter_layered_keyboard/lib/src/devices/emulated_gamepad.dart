import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import 'emulation_time.dart';
import 'engines/hat_switch_composer.dart';

/// A button of an emulated gamepad, named by position.
///
/// The names follow SDL and the W3C standard gamepad, not brand letters:
/// [south] is the bottom button, [east] the right one, and so on.
enum GamepadButton {
  /// The bottom face button (A on an Xbox pad, cross on a PlayStation pad).
  south,

  /// The right face button (B, circle).
  east,

  /// The left face button (X, square).
  west,

  /// The top face button (Y, triangle).
  north,

  /// The shoulder bumper above the left trigger.
  leftShoulder,

  /// The shoulder bumper above the right trigger.
  rightShoulder,

  /// The left stick pressed in.
  leftStickPress,

  /// The right stick pressed in.
  rightStickPress,

  /// Select, back or share.
  select,

  /// Start, forward or options.
  start,

  /// The guide or home button.
  home,

  /// The first extra button.
  misc1,

  /// The second extra button.
  misc2,

  /// The third extra button.
  misc3,

  /// The fourth extra button.
  misc4,
}

/// One of the six fixed analog axes of a gamepad.
enum GamepadAxis {
  /// The horizontal axis of the left stick.
  leftStickX,

  /// The vertical axis of the left stick, positive down.
  leftStickY,

  /// The horizontal axis of the right stick.
  rightStickX,

  /// The vertical axis of the right stick, positive down.
  rightStickY,

  /// The left trigger, from 0 to 1.
  leftTrigger,

  /// The right trigger, from 0 to 1.
  rightTrigger,
}

/// An analog axis of a gamepad beyond the two sticks and triggers.
enum AuxiliaryAxis {
  /// Throttle, usually unipolar.
  throttle,

  /// Rudder, usually bipolar.
  rudder,

  /// Twist of the stick, usually bipolar.
  twist,

  /// A slider, usually unipolar.
  slider,

  /// A dial, usually bipolar.
  dial,
}

/// The range and resting value of an [AuxiliaryAxis].
@immutable
class AuxiliaryAxisConfig {
  /// Creates a range for an axis.
  ///
  /// [isBipolar] means the axis goes from -1 to 1, otherwise from 0 to 1.
  /// [restingValue] must lie in that range; it is where the axis returns on
  /// `releaseAll` and `detach`.
  const AuxiliaryAxisConfig({required this.isBipolar, this.restingValue = 0})
    : assert(restingValue >= (isBipolar ? -1 : 0), 'restingValue is too low.'),
      assert(restingValue <= 1, 'restingValue is too high.');

  /// Whether the axis goes from -1 to 1 instead of 0 to 1.
  final bool isBipolar;

  /// The value the axis has when nothing touches it.
  final double restingValue;

  /// The lowest value of the axis: -1 when bipolar, 0 otherwise.
  double get min => isBipolar ? -1 : 0;

  /// The highest value of the axis: always 1.
  double get max => 1;

  /// [value] clamped to the range of the axis.
  double clamp(double value) => value.clamp(min, max);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuxiliaryAxisConfig &&
          other.isBipolar == isBipolar &&
          other.restingValue == restingValue;

  @override
  int get hashCode => Object.hash(isBipolar, restingValue);
}

/// Settings for the emulated gamepad.
@immutable
class EmulatedGamepadConfig {
  /// Creates gamepad settings.
  ///
  /// Only the auxiliary axes are declared here. An axis that is not in
  /// [auxiliaryAxes] cannot be moved.
  const EmulatedGamepadConfig({this.auxiliaryAxes = const {}});

  /// The declared auxiliary axes and their ranges.
  final Map<AuxiliaryAxis, AuxiliaryAxisConfig> auxiliaryAxes;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmulatedGamepadConfig &&
          const MapEquality<AuxiliaryAxis, AuxiliaryAxisConfig>().equals(
            other.auxiliaryAxes,
            auxiliaryAxes,
          );

  @override
  int get hashCode => const MapEquality<AuxiliaryAxis, AuxiliaryAxisConfig>()
      .hash(auxiliaryAxes);
}

/// A rumble command for a gamepad.
///
/// Values are strengths from 0 to 1. The trigger motors are optional because
/// many pads have only the two handle motors. A [duration] stops the rumble
/// when it runs out; null keeps it on until it is changed.
@immutable
class RumbleState {
  /// Creates a rumble command.
  const RumbleState({
    this.lowFrequency = 0,
    this.highFrequency = 0,
    this.leftTrigger,
    this.rightTrigger,
    this.duration,
  }) : assert(
         lowFrequency >= 0 && lowFrequency <= 1,
         'lowFrequency must be from 0 to 1.',
       ),
       assert(
         highFrequency >= 0 && highFrequency <= 1,
         'highFrequency must be from 0 to 1.',
       ),
       assert(
         leftTrigger == null || (leftTrigger >= 0 && leftTrigger <= 1),
         'leftTrigger must be from 0 to 1.',
       ),
       assert(
         rightTrigger == null || (rightTrigger >= 0 && rightTrigger <= 1),
         'rightTrigger must be from 0 to 1.',
       );

  /// Rumble that is fully off.
  static const RumbleState off = RumbleState();

  /// The strength of the low-frequency (left) motor.
  final double lowFrequency;

  /// The strength of the high-frequency (right) motor.
  final double highFrequency;

  /// The strength of the left trigger motor, if the pad has one.
  final double? leftTrigger;

  /// The strength of the right trigger motor, if the pad has one.
  final double? rightTrigger;

  /// How long the rumble lasts, or null to keep it on.
  final Duration? duration;

  /// Whether every motor is off.
  bool get isOff =>
      lowFrequency == 0 &&
      highFrequency == 0 &&
      (leftTrigger ?? 0) == 0 &&
      (rightTrigger ?? 0) == 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RumbleState &&
          other.lowFrequency == lowFrequency &&
          other.highFrequency == highFrequency &&
          other.leftTrigger == leftTrigger &&
          other.rightTrigger == rightTrigger &&
          other.duration == duration;

  @override
  int get hashCode => Object.hash(
    lowFrequency,
    highFrequency,
    leftTrigger,
    rightTrigger,
    duration,
  );

  @override
  String toString() =>
      'RumbleState(low: $lowFrequency, high: $highFrequency, '
      'leftTrigger: $leftTrigger, rightTrigger: $rightTrigger, '
      'duration: $duration)';
}

/// A sink for rumble, such as a phone's vibration motor.
abstract interface class RumbleFeedback {
  /// Feedback that does nothing.
  static const RumbleFeedback none = _NoRumbleFeedback();

  /// Applies [state], including [RumbleState.off] to stop.
  void rumble(RumbleState state);
}

class _NoRumbleFeedback implements RumbleFeedback {
  const _NoRumbleFeedback();

  @override
  void rumble(RumbleState state) {}
}

/// An immutable snapshot of the emulated gamepad.
@immutable
class EmulatedGamepadState {
  /// Creates a snapshot.
  const EmulatedGamepadState({
    required this.buttons,
    required this.leftStick,
    required this.rightStick,
    required this.leftTrigger,
    required this.rightTrigger,
    required this.auxiliaryAxes,
    required this.hat,
  });

  /// The held buttons in press order, without duplicates.
  final List<GamepadButton> buttons;

  /// The left stick, each axis from -1 to 1, clamped to the unit circle.
  ///
  /// Y is positive down, as in HID.
  final ({double x, double y}) leftStick;

  /// The right stick, each axis from -1 to 1, clamped to the unit circle.
  ///
  /// Y is positive down, as in HID.
  final ({double x, double y}) rightStick;

  /// The left trigger, from 0 to 1.
  final double leftTrigger;

  /// The right trigger, from 0 to 1.
  final double rightTrigger;

  /// The values of the declared auxiliary axes.
  final Map<AuxiliaryAxis, double> auxiliaryAxes;

  /// The composed D-pad direction.
  final HatSwitchPosition hat;

  /// Whether [button] is held.
  bool isHeld(GamepadButton button) => buttons.contains(button);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmulatedGamepadState &&
          const ListEquality<GamepadButton>().equals(other.buttons, buttons) &&
          other.leftStick == leftStick &&
          other.rightStick == rightStick &&
          other.leftTrigger == leftTrigger &&
          other.rightTrigger == rightTrigger &&
          const MapEquality<AuxiliaryAxis, double>().equals(
            other.auxiliaryAxes,
            auxiliaryAxes,
          ) &&
          other.hat == hat;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(buttons),
    leftStick,
    rightStick,
    leftTrigger,
    rightTrigger,
    const MapEquality<AuxiliaryAxis, double>().hash(auxiliaryAxes),
    hat,
  );

  @override
  String toString() =>
      'EmulatedGamepadState(buttons: $buttons, '
      'leftStick: $leftStick, rightStick: $rightStick, '
      'leftTrigger: $leftTrigger, rightTrigger: $rightTrigger, '
      'auxiliaryAxes: $auxiliaryAxes, hat: $hat)';
}

/// The emulated gamepad device.
///
/// Read the current snapshot through [state]. Presses and axes come from an
/// `EmulatedInputSource`; rumble is set with [setRumble].
class EmulatedGamepad {
  /// Creates the gamepad for an `EmulatedDevices`.
  @internal
  EmulatedGamepad({
    required this.scheduler,
    this.config = const EmulatedGamepadConfig(),
    this.rumble = RumbleFeedback.none,
  }) {
    if (config.auxiliaryAxes.isNotEmpty) {
      _state.value = EmulatedGamepadState(
        buttons: const [],
        leftStick: (x: 0, y: 0),
        rightStick: (x: 0, y: 0),
        leftTrigger: 0,
        rightTrigger: 0,
        auxiliaryAxes: Map<AuxiliaryAxis, double>.unmodifiable({
          for (final axis in config.auxiliaryAxes.entries)
            axis.key: axis.value.restingValue,
        }),
        hat: HatSwitchPosition.neutral,
      );
    }
  }

  /// The settings of this gamepad.
  final EmulatedGamepadConfig config;

  /// Where [setRumble] sends its commands.
  final RumbleFeedback rumble;

  /// The scheduler that stops a timed rumble.
  final EmulationScheduler scheduler;

  final ValueNotifier<EmulatedGamepadState> _state = ValueNotifier(
    const EmulatedGamepadState(
      buttons: [],
      leftStick: (x: 0, y: 0),
      rightStick: (x: 0, y: 0),
      leftTrigger: 0,
      rightTrigger: 0,
      auxiliaryAxes: {},
      hat: HatSwitchPosition.neutral,
    ),
  );

  EmulationTimer? _rumbleTimer;

  /// The current snapshot, which notifies listeners when it changes.
  ValueListenable<EmulatedGamepadState> get state => _state;

  /// Starts or stops rumble, and forwards it to [rumble].
  ///
  /// A state with a [RumbleState.duration] is stopped with
  /// [RumbleState.off] through [scheduler] when the duration ends. A state
  /// without one stays on until the next call or [stopRumble].
  void setRumble(RumbleState state) {
    _rumbleTimer?.cancel();
    _rumbleTimer = null;
    rumble.rumble(state);
    final duration = state.duration;
    if (duration != null) {
      _rumbleTimer = scheduler.schedule(duration, () {
        _rumbleTimer = null;
        rumble.rumble(RumbleState.off);
      });
    }
  }

  /// Stops any rumble, including a pending timed stop.
  void stopRumble() {
    _rumbleTimer?.cancel();
    _rumbleTimer = null;
    rumble.rumble(RumbleState.off);
  }

  /// Replaces the held buttons, in press order.
  @internal
  void updateButtons(List<GamepadButton> buttons) {
    final current = _state.value;
    if (const ListEquality<GamepadButton>().equals(current.buttons, buttons)) {
      return;
    }
    _state.value = EmulatedGamepadState(
      buttons: List<GamepadButton>.unmodifiable(buttons),
      leftStick: current.leftStick,
      rightStick: current.rightStick,
      leftTrigger: current.leftTrigger,
      rightTrigger: current.rightTrigger,
      auxiliaryAxes: current.auxiliaryAxes,
      hat: current.hat,
    );
  }

  /// Sets the left stick, clamped to the unit circle.
  @internal
  void setLeftStick(double x, double y) {
    final clamped = _clampToUnitCircle(x, y);
    final current = _state.value;
    if (current.leftStick == clamped) return;
    _state.value = EmulatedGamepadState(
      buttons: current.buttons,
      leftStick: clamped,
      rightStick: current.rightStick,
      leftTrigger: current.leftTrigger,
      rightTrigger: current.rightTrigger,
      auxiliaryAxes: current.auxiliaryAxes,
      hat: current.hat,
    );
  }

  /// Sets the right stick, clamped to the unit circle.
  @internal
  void setRightStick(double x, double y) {
    final clamped = _clampToUnitCircle(x, y);
    final current = _state.value;
    if (current.rightStick == clamped) return;
    _state.value = EmulatedGamepadState(
      buttons: current.buttons,
      leftStick: current.leftStick,
      rightStick: clamped,
      leftTrigger: current.leftTrigger,
      rightTrigger: current.rightTrigger,
      auxiliaryAxes: current.auxiliaryAxes,
      hat: current.hat,
    );
  }

  /// Sets the left trigger, clamped from 0 to 1.
  @internal
  void setLeftTrigger(double value) {
    final clamped = value.clamp(0.0, 1.0);
    final current = _state.value;
    if (current.leftTrigger == clamped) return;
    _state.value = EmulatedGamepadState(
      buttons: current.buttons,
      leftStick: current.leftStick,
      rightStick: current.rightStick,
      leftTrigger: clamped,
      rightTrigger: current.rightTrigger,
      auxiliaryAxes: current.auxiliaryAxes,
      hat: current.hat,
    );
  }

  /// Sets the right trigger, clamped from 0 to 1.
  @internal
  void setRightTrigger(double value) {
    final clamped = value.clamp(0.0, 1.0);
    final current = _state.value;
    if (current.rightTrigger == clamped) return;
    _state.value = EmulatedGamepadState(
      buttons: current.buttons,
      leftStick: current.leftStick,
      rightStick: current.rightStick,
      leftTrigger: current.leftTrigger,
      rightTrigger: clamped,
      auxiliaryAxes: current.auxiliaryAxes,
      hat: current.hat,
    );
  }

  /// Sets an auxiliary axis, clamped to its configured range.
  ///
  /// Throws an [ArgumentError] when [axis] is not declared in [config].
  @internal
  void setAuxiliaryAxis(AuxiliaryAxis axis, double value) {
    final axisConfig = config.auxiliaryAxes[axis];
    if (axisConfig == null) {
      throw ArgumentError.value(
        axis,
        'axis',
        'is not configured on this gamepad',
      );
    }
    final clamped = axisConfig.clamp(value);
    final current = _state.value;
    if (current.auxiliaryAxes[axis] == clamped &&
        current.auxiliaryAxes.containsKey(axis)) {
      return;
    }
    _state.value = EmulatedGamepadState(
      buttons: current.buttons,
      leftStick: current.leftStick,
      rightStick: current.rightStick,
      leftTrigger: current.leftTrigger,
      rightTrigger: current.rightTrigger,
      auxiliaryAxes: Map<AuxiliaryAxis, double>.unmodifiable({
        ...current.auxiliaryAxes,
        axis: clamped,
      }),
      hat: current.hat,
    );
  }

  /// Sets the composed hat position.
  @internal
  void setHat(HatSwitchPosition position) {
    final current = _state.value;
    if (current.hat == position) return;
    _state.value = EmulatedGamepadState(
      buttons: current.buttons,
      leftStick: current.leftStick,
      rightStick: current.rightStick,
      leftTrigger: current.leftTrigger,
      rightTrigger: current.rightTrigger,
      auxiliaryAxes: current.auxiliaryAxes,
      hat: position,
    );
  }

  /// Releases the resources of the notifier and the rumble timer.
  @internal
  void dispose() {
    _rumbleTimer?.cancel();
    _rumbleTimer = null;
    _state.dispose();
  }

  static ({double x, double y}) _clampToUnitCircle(double x, double y) {
    final length = math.sqrt(x * x + y * y);
    if (length <= 1) return (x: x, y: y);
    return (x: x / length, y: y / length);
  }
}
