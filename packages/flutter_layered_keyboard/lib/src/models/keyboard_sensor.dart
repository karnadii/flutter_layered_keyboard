import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/widgets.dart' show Axis, BuildContext, IconData, Widget;
import 'package:meta/meta.dart' show experimental;

import '../devices/device_output.dart';
import '../devices/engines/hat_switch_composer.dart';
import '../devices/engines/pointing_stick_transfer.dart';
import '../devices/engines/stick_response.dart';
import '../devices/engines/trigger_threshold.dart';
import '../devices/engines/wheel_detents.dart';
import '../gestures/sensor_engines/sensor_engine.dart';
import '../gestures/sensor_engines/sensor_engine_context.dart';
import '../gestures/sensor_engines/sensor_face_details.dart';
import 'sensor_binding.dart';
import 'touchpad_options.dart';

/// A control other than a key that a keymap installs: a touchpad, a stick, a
/// wheel, a knob and so on.
///
/// `Keymap.sensors` names the sensors, as the devicetree of a ZMK
/// keyboard does. A sensor sits in every sensor slot with its name, and says
/// how the control feels: its detents, its dead zone, its curve. What it does
/// is up to the layers, see [SensorBinding].
///
/// A sensor slot without a sensor is inert: it draws nothing and takes no
/// touches.
///
/// Some sensors can be pressed, like the switch under a rotary encoder. They
/// have a [pressKeyId], the id of a key that layers bind in
/// `KeyboardLayer.bindings` like any other. It needs no slot in the layout, and
/// a layer that does not bind it does what the next lower active layer says.
///
/// A minor release may add subtypes: end a `switch` with a default case.
@immutable
sealed class KeyboardSensor {
  /// Creates a sensor with an optional spoken [semanticLabel].
  const KeyboardSensor({this.semanticLabel});

  /// The spoken label of the sensor, or null to use the kind's default.
  final String? semanticLabel;

  /// The spoken label used when [semanticLabel] is null.
  String get defaultSemanticLabel;

  /// The key that pressing the sensor presses, or null for none.
  String? get pressKeyId => null;

  /// A short text on the sensor, or null for none.
  ///
  /// Screen readers speak [semanticLabel] instead. A layer's binding can show
  /// another one with [SensorBinding.label].
  String? get label => null;

  /// Whether this sensor can do what [binding] says.
  ///
  /// Every sensor takes [SensorBinding.none]. A keymap rejects a binding that
  /// its sensor does not support.
  bool supports(SensorBinding binding);

  /// Throws an [ArgumentError] when an option is out of range.
  ///
  /// A keymap validates every sensor it installs.
  void validate() {}

  /// The options of the sensor, for equality and the description.
  Map<String, Object?> get _options;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardSensor &&
          other.runtimeType == runtimeType &&
          other.semanticLabel == semanticLabel &&
          mapEquals(other._options, _options);

  @override
  int get hashCode =>
      Object.hash(runtimeType, semanticLabel, Object.hashAll(_options.values));

  @override
  String toString() {
    final options = {..._options, 'semanticLabel': semanticLabel}
      ..removeWhere((_, value) => value == null);
    return '$runtimeType('
        '${options.entries.map((o) => '${o.key}: ${o.value}').join(', ')})';
  }
}

/// Stands for every [KeyboardSensor] a later minor release may add.
///
/// It is never made and not exported, so a `switch` outside this package
/// can't name it and the compiler asks for a default case there. Inside the
/// package a `switch` names it, and the compiler goes on listing the places
/// that a new sensor has to be handled in.
@internal
abstract final class UnlistedKeyboardSensor extends KeyboardSensor {
  const UnlistedKeyboardSensor._();
}

void _check(bool isValid, Object? value, String name, String message) {
  if (!isValid) throw ArgumentError.value(value, name, message);
}

/// A touchpad.
///
/// It takes a [TouchpadBinding], which needs a mouse in the controller's
/// [DeviceOutput], or a touchpad for [TouchpadMotion.multiTouch].
final class TouchpadSensor extends KeyboardSensor {
  /// Creates a touchpad.
  const TouchpadSensor({
    this.sensitivity = 1,
    this.acceleration,
    this.tapTimeout = const Duration(milliseconds: 180),
    this.tapSlop = kTouchSlop,
    this.landingGrace = const Duration(milliseconds: 35),
    this.enableTapAndDrag = false,
    this.enableDragLock = false,
    this.enableThreeFingerDrag = false,
    this.scrolling = const TouchpadScrolling(),
    this.edgeScrolling,
    this.clickpadZone,
    this.rotationStep = 30,
    super.semanticLabel,
  });

  /// The multiplier of finger travel before the mouse moves.
  final double sensitivity;

  /// The optional speed-dependent gain, or null for none.
  ///
  /// It is off by default because the other side accelerates a real pointer
  /// already.
  final PointerAcceleration? acceleration;

  /// The longest touch that counts as a tap.
  final Duration tapTimeout;

  /// How far a finger may move and still count as a tap, in logical pixels.
  final double tapSlop;

  /// How long fingers may land apart and still count as one touch.
  final Duration landingGrace;

  /// Whether a quick second touch turns into a drag.
  ///
  /// It delays every one-finger tap by [tapTimeout], because the tap waits
  /// that long to see whether a drag follows.
  final bool enableTapAndDrag;

  /// Whether a drag keeps its button held after the finger lifts.
  ///
  /// Only used with [enableTapAndDrag]. The next tap releases it.
  final bool enableDragLock;

  /// Whether three fingers move the pointer with the left button held.
  ///
  /// It takes the place of the three-finger swipes. Four fingers still swipe.
  final bool enableThreeFingerDrag;

  /// The scroll settings.
  final TouchpadScrolling scrolling;

  /// The optional one-finger edge scrolling, or null for none.
  final EdgeScrolling? edgeScrolling;

  /// The optional soft zone where a click is a right click.
  final ClickpadZone? clickpadZone;

  /// The turn of two fingers that runs a rotate action, in degrees.
  final double rotationStep;

  @override
  String get defaultSemanticLabel => 'Touchpad';

  @override
  bool supports(SensorBinding binding) =>
      binding is TouchpadBinding ||
      binding is NoSensorBinding ||
      binding is CustomSensorBinding;

  @override
  void validate() {
    _check(
      sensitivity > 0 && sensitivity.isFinite,
      sensitivity,
      'TouchpadSensor.sensitivity',
      'must be finite and greater than 0',
    );
    acceleration?.validate();
    _check(
      tapTimeout >= Duration.zero,
      tapTimeout,
      'TouchpadSensor.tapTimeout',
      'must not be negative',
    );
    _check(
      tapSlop >= 0 && tapSlop.isFinite,
      tapSlop,
      'TouchpadSensor.tapSlop',
      'must be finite and not negative',
    );
    _check(
      landingGrace >= Duration.zero,
      landingGrace,
      'TouchpadSensor.landingGrace',
      'must not be negative',
    );
    scrolling.validate();
    edgeScrolling?.validate();
    clickpadZone?.validate();
    _check(
      rotationStep > 0 && rotationStep.isFinite,
      rotationStep,
      'TouchpadSensor.rotationStep',
      'must be finite and greater than 0',
    );
  }

  @override
  Map<String, Object?> get _options => {
    'sensitivity': sensitivity,
    'acceleration': acceleration,
    'tapTimeout': tapTimeout,
    'tapSlop': tapSlop,
    'landingGrace': landingGrace,
    'enableTapAndDrag': enableTapAndDrag,
    'enableDragLock': enableDragLock,
    'enableThreeFingerDrag': enableThreeFingerDrag,
    'scrolling': scrolling,
    'edgeScrolling': edgeScrolling,
    'clickpadZone': clickpadZone,
    'rotationStep': rotationStep,
  };
}

/// Where a stick takes its centre.
///
/// A minor release may add values: end a `switch` with a default case.
enum StickOrigin {
  /// The centre of the sensor.
  fixed,

  /// The point where the finger went down.
  floating,
}

/// A joystick: a thumb cap that leans towards the finger.
///
/// The lean points from the sensor's centre, or from the finger's down point
/// when [origin] is [StickOrigin.floating], to the finger. The edge of the
/// sensor's inscribed circle is a lean of 1. [response] shapes it, including
/// its dead zone.
///
/// It takes a [DirectionBinding], or a [MotionBinding] of a gamepad stick,
/// auxiliary axes, the mouse pointer or the mouse wheel. A leaning stick
/// moves the pointer and the wheel at a speed, as it would on a games console.
final class JoystickSensor extends KeyboardSensor {
  /// Creates a joystick.
  const JoystickSensor({
    this.response = const StickResponse(),
    this.origin = StickOrigin.fixed,
    this.isSelfCentering = true,
    this.directions = 8,
    this.pressKeyId,
    this.label,
    super.semanticLabel,
  });

  /// The shaping of the lean, including its dead zone.
  final StickResponse response;

  /// Where the stick takes its centre.
  final StickOrigin origin;

  /// Whether the stick returns to its centre when the finger lifts.
  ///
  /// False keeps it where the finger left it, which suits a throttle.
  final bool isSelfCentering;

  /// How many directions a [DirectionBinding] tells apart: 4 or 8.
  final int directions;

  /// The key of a short tap that does not move the stick, such as L3.
  @override
  final String? pressKeyId;

  @override
  final String? label;

  @override
  String get defaultSemanticLabel => 'Joystick';

  @override
  bool supports(SensorBinding binding) => switch (binding) {
    DirectionBinding() ||
    LeftStickMotionBinding() ||
    RightStickMotionBinding() ||
    AxesMotionBinding() ||
    MouseMotionBinding() ||
    ScrollMotionBinding() ||
    CustomSensorBinding() ||
    NoSensorBinding() => true,
    _ => false,
  };

  @override
  void validate() {
    response.validate();
    DPadSectors(directions: directions).validate();
  }

  @override
  Map<String, Object?> get _options => {
    'response': response,
    'origin': origin,
    'isSelfCentering': isSelfCentering,
    'directions': directions,
    'pressKeyId': pressKeyId,
    'label': label,
  };
}

/// What a middle-button press does while a pointing stick moves the mouse.
///
/// A minor release may add values: end a `switch` with a default case.
enum MiddleButtonScrolling {
  /// The stick scrolls while the middle button is held, and a middle click
  /// without stick motion is sent on release.
  ///
  /// The button reaches the target only on release, so a click waits for the
  /// release, and a middle-button drag is not possible. The stick's motion
  /// becomes wheel and pan detents instead of pointer motion.
  onDevice,

  /// The middle button goes straight to the target, which may do its
  /// own on-button scrolling, as libinput and TPMiddle do.
  byTarget,
}

/// A small stick between the keys, like a ThinkPad's pointing stick.
///
/// The force is the finger's displacement from its down position, in unscaled
/// logical pixels, so the same finger travel behaves the same at any keyboard
/// width. Pressure is never used.
///
/// It takes [MotionBinding.mouse] and [MotionBinding.scroll], which follow
/// [curve], and a [DirectionBinding]. While it runs directions the keyboard
/// dims and a round arrow pad is drawn around the finger; the pad never takes
/// touches.
final class PointingStickSensor extends KeyboardSensor {
  /// Creates a pointing stick.
  const PointingStickSensor({
    this.curve = PointingStickCurve.standard,
    this.negativeInertia = 0,
    this.middleButton = MiddleButtonScrolling.onDevice,
    this.scrollPixelsPerDetent = 40,
    this.directions = 4,
    this.directionDeadZone = 4,
    this.slowRepeatInterval = const Duration(milliseconds: 350),
    this.fastRepeatInterval = const Duration(milliseconds: 40),
    this.slowRepeatDistance = 8,
    this.fastRepeatDistance = 60,
    this.pressKeyId,
    super.semanticLabel,
  });

  /// The force-to-speed curve of the pointer and the wheel.
  final PointingStickCurve curve;

  /// The strength of the negative-inertia effect, 0 for none.
  ///
  /// It sharpens starts and stops.
  final double negativeInertia;

  /// Whether the middle button scrolls on the device or on the host.
  final MiddleButtonScrolling middleButton;

  /// The pointer travel of one wheel detent, in logical pixels.
  final double scrollPixelsPerDetent;

  /// How many directions a [DirectionBinding] tells apart: 4 or 8.
  final int directions;

  /// The displacement where a direction starts, in logical pixels.
  final double directionDeadZone;

  /// The gap between [DirectionRepeat.pulsed] repeats up to
  /// [slowRepeatDistance].
  final Duration slowRepeatInterval;

  /// The shortest gap between repeats, at [fastRepeatDistance] and beyond.
  final Duration fastRepeatInterval;

  /// The displacement where repeats start speeding up.
  final double slowRepeatDistance;

  /// The displacement where repeats reach [fastRepeatInterval].
  final double fastRepeatDistance;

  /// The key of a short tap that does not move the stick, such as a left
  /// mouse click.
  @override
  final String? pressKeyId;

  @override
  String get defaultSemanticLabel => 'Pointing stick';

  @override
  bool supports(SensorBinding binding) => switch (binding) {
    DirectionBinding() ||
    MouseMotionBinding() ||
    ScrollMotionBinding() ||
    CustomSensorBinding() ||
    NoSensorBinding() => true,
    _ => false,
  };

  @override
  void validate() {
    curve.validate();
    NegativeInertiaFilter(factor: negativeInertia).validate();
    DPadSectors(directions: directions).validate();
    _check(
      scrollPixelsPerDetent > 0 && scrollPixelsPerDetent.isFinite,
      scrollPixelsPerDetent,
      'PointingStickSensor.scrollPixelsPerDetent',
      'must be finite and greater than 0',
    );
    _check(
      directionDeadZone >= 0 && directionDeadZone.isFinite,
      directionDeadZone,
      'PointingStickSensor.directionDeadZone',
      'must be finite and not negative',
    );
    _check(
      slowRepeatInterval >= Duration.zero,
      slowRepeatInterval,
      'PointingStickSensor.slowRepeatInterval',
      'must not be negative',
    );
    _check(
      fastRepeatInterval >= Duration.zero,
      fastRepeatInterval,
      'PointingStickSensor.fastRepeatInterval',
      'must not be negative',
    );
    _check(
      slowRepeatDistance >= 0 && slowRepeatDistance.isFinite,
      slowRepeatDistance,
      'PointingStickSensor.slowRepeatDistance',
      'must be finite and not negative',
    );
    _check(
      fastRepeatDistance > slowRepeatDistance && fastRepeatDistance.isFinite,
      fastRepeatDistance,
      'PointingStickSensor.fastRepeatDistance',
      'must be finite and greater than slowRepeatDistance',
    );
  }

  @override
  Map<String, Object?> get _options => {
    'curve': curve,
    'negativeInertia': negativeInertia,
    'middleButton': middleButton,
    'scrollPixelsPerDetent': scrollPixelsPerDetent,
    'directions': directions,
    'directionDeadZone': directionDeadZone,
    'slowRepeatInterval': slowRepeatInterval,
    'fastRepeatInterval': fastRepeatInterval,
    'slowRepeatDistance': slowRepeatDistance,
    'fastRepeatDistance': fastRepeatDistance,
    'pressKeyId': pressKeyId,
  };
}

/// A D-pad: a cross split into directions, with an optional centre button.
///
/// Sliding into another direction switches at once, and sliding into the
/// centre stops. It takes a [DirectionBinding].
///
/// Use this sensor when the output is one hat value for an emulated
/// gamepad, with the sensor's exact composition and repeat. When the
/// directions are keys instead — arrows, game buttons, anything bound
/// per layer, selected in an editor or given a behaviour — use
/// `KeyGroups.dPad`, a key group whose arms are ordinary keys. Members
/// bound to the gamepad's D-pad buttons still compose into a hat through
/// the devices package either way.
final class DPadSensor extends KeyboardSensor {
  /// Creates a D-pad.
  const DPadSensor({
    this.directions = 4,
    this.diagonalAngle = 30,
    this.centerRadius = 0.3,
    this.pressKeyId,
    super.semanticLabel,
  });

  /// The number of sectors: 4 or 8.
  final int directions;

  /// The full angular width of a diagonal sector in degrees, from 1 to 45.
  final double diagonalAngle;

  /// The fraction of the inscribed radius that belongs to the centre button,
  /// from 0 to 1.
  final double centerRadius;

  /// The key of the centre button, or null for no centre button.
  ///
  /// A touch that starts in the centre presses the key until it lifts or
  /// slides out. A touch that slides into the centre taps it when it lifts
  /// there.
  @override
  final String? pressKeyId;

  @override
  String get defaultSemanticLabel => 'D-pad';

  @override
  bool supports(SensorBinding binding) =>
      binding is DirectionBinding ||
      binding is NoSensorBinding ||
      binding is CustomSensorBinding;

  @override
  void validate() {
    DPadSectors(
      directions: directions,
      diagonalAngle: diagonalAngle,
    ).validate();
    _check(
      centerRadius >= 0 && centerRadius <= 1,
      centerRadius,
      'DPadSensor.centerRadius',
      'must be from 0 to 1',
    );
  }

  @override
  Map<String, Object?> get _options => {
    'directions': directions,
    'diagonalAngle': diagonalAngle,
    'centerRadius': centerRadius,
    'pressKeyId': pressKeyId,
  };
}

/// A trigger, whose value follows the finger along one axis.
///
/// The value runs from 0 to 1: bottom to top when vertical, left to right when
/// horizontal. It takes [MotionBinding.leftTrigger],
/// [MotionBinding.rightTrigger] and [MotionBinding.axis]. Past
/// [pressThreshold] it presses [pressKeyId], which works without a binding too.
final class TriggerSensor extends KeyboardSensor {
  /// Creates a trigger.
  const TriggerSensor({
    this.axis = Axis.vertical,
    this.pressThreshold = 0.5,
    this.hysteresis = 0.05,
    this.usesPressure = false,
    this.isSelfCentering = true,
    this.pressKeyId,
    this.label,
    super.semanticLabel,
  });

  /// The direction the finger travels.
  final Axis axis;

  /// The value where [pressKeyId] goes down.
  final double pressThreshold;

  /// How far below [pressThreshold] the key comes up again.
  final double hysteresis;

  /// Whether the value comes from pressure instead of position.
  ///
  /// It only does when the device reports a real pressure range.
  final bool usesPressure;

  /// Whether the value returns to zero when the finger lifts.
  ///
  /// False keeps it, as a throttle does.
  final bool isSelfCentering;

  /// The key that is down while the value is past [pressThreshold].
  @override
  final String? pressKeyId;

  @override
  final String? label;

  @override
  String get defaultSemanticLabel => 'Trigger';

  @override
  bool supports(SensorBinding binding) => switch (binding) {
    LeftTriggerMotionBinding() ||
    RightTriggerMotionBinding() ||
    AxisMotionBinding() ||
    CustomSensorBinding() ||
    NoSensorBinding() => true,
    _ => false,
  };

  @override
  void validate() => TriggerThreshold(
    threshold: pressThreshold,
    hysteresis: hysteresis,
  ).validate();

  @override
  Map<String, Object?> get _options => {
    'axis': axis,
    'pressThreshold': pressThreshold,
    'hysteresis': hysteresis,
    'usesPressure': usesPressure,
    'isSelfCentering': isSelfCentering,
    'pressKeyId': pressKeyId,
    'label': label,
  };
}

/// A wheel that turns with the finger in detents.
///
/// [detentPixels] is in unscaled logical pixels, so the same finger travel
/// gives the same detents at any keyboard width.
///
/// It takes a [StepBinding], which runs an action per whole detent, and
/// [MotionBinding.scroll], which scrolls smoothly, or by whole detents when
/// [isNotched]. Each whole detent also reports a `SensorStepEvent`.
final class WheelSensor extends KeyboardSensor {
  /// Creates a wheel.
  const WheelSensor({
    this.axis = Axis.vertical,
    this.detentPixels = 12,
    this.isNotched = false,
    super.semanticLabel,
  });

  /// The direction of the travel, with up and right positive.
  ///
  /// A horizontal wheel pans, which needs a mouse with a horizontal wheel.
  final Axis axis;

  /// The logical pixels of one detent.
  final double detentPixels;

  /// Whether scrolling sends whole detents only.
  final bool isNotched;

  @override
  String get defaultSemanticLabel => 'Wheel';

  @override
  bool supports(SensorBinding binding) => _supportsSteps(binding);

  @override
  void validate() => WheelDetents(detentPixels: detentPixels).validate();

  @override
  Map<String, Object?> get _options => {
    'axis': axis,
    'detentPixels': detentPixels,
    'isNotched': isNotched,
  };
}

bool _supportsSteps(SensorBinding binding) => switch (binding) {
  StepBinding() ||
  ScrollMotionBinding() ||
  CustomSensorBinding() ||
  NoSensorBinding() => true,
  _ => false,
};

/// How a finger turns a knob.
///
/// A minor release may add values: end a `switch` with a default case.
enum KnobMotion {
  /// [drag] on a small knob, such as one the size of a key, and [turn] on a
  /// larger one.
  ///
  /// A finger covers a small knob, so there is no room to go around it.
  automatic,

  /// The finger goes around the middle of the knob.
  turn,

  /// The finger moves up or right to turn clockwise, and down or left to turn
  /// back.
  drag,
}

/// A knob that turns without an end, clicks in detents and can be pressed, as
/// the EC11 on many keyboards does.
///
/// It only knows how far it turned, not where it stands. A [KnobSensor] has a
/// value instead.
///
/// It takes a [StepBinding], which runs an action per detent, and
/// [MotionBinding.scroll], which scrolls down when turned clockwise. Each
/// detent also reports a `SensorStepEvent`.
///
/// A tap on the knob taps [pressKeyId]. A finger that rests on it holds the
/// key, and can turn the knob meanwhile: with a key that holds a layer,
/// pressing and turning does something else than turning.
final class RotaryEncoderSensor extends KeyboardSensor {
  /// Creates a rotary encoder.
  const RotaryEncoderSensor({
    this.detentsPerTurn = 24,
    this.motion = KnobMotion.automatic,
    this.pressKeyId,
    this.label,
    super.semanticLabel,
  });

  /// The detents of a full turn.
  final int detentsPerTurn;

  /// How the finger turns the knob.
  final KnobMotion motion;

  @override
  final String? pressKeyId;

  @override
  final String? label;

  @override
  String get defaultSemanticLabel => 'Rotary encoder';

  @override
  bool supports(SensorBinding binding) => _supportsSteps(binding);

  @override
  void validate() => _check(
    detentsPerTurn >= 1,
    detentsPerTurn,
    'RotaryEncoderSensor.detentsPerTurn',
    'must be at least 1',
  );

  @override
  Map<String, Object?> get _options => {
    'detentsPerTurn': detentsPerTurn,
    'motion': motion,
    'pressKeyId': pressKeyId,
    'label': label,
  };
}

/// A control that stands at a value from 0 to 1 and stays there, as a
/// potentiometer does: a [KnobSensor] or a [SliderSensor].
///
/// It takes [MotionBinding.axis], and a [StepBinding] when it has [steps].
///
/// The value belongs to what the control does: on a layer that gives it
/// another binding it stands at another value, and goes back when the layer
/// does. An app reads and sets it with `LayeredKeyboardController.sensorValue`
/// and `setSensorValue`, and hears of changes as `SensorValueEvent`s.
///
/// Closed on purpose: a valued control of your own is a `CustomSensor`
/// with its own engine instead.
///
/// A minor release may add subtypes: end a `switch` with a default case.
sealed class ValueSensor extends KeyboardSensor {
  /// Creates a sensor with a value.
  const ValueSensor({
    this.steps,
    this.initialValue = 0,
    this.originValue = 0,
    this.label,
    super.semanticLabel,
  });

  /// How many steps the value snaps to, or null for a smooth one.
  ///
  /// Ten steps have eleven positions, from 0 to 10 tenths.
  final int? steps;

  /// The value before anything moved the control.
  final double initialValue;

  /// Where the drawn bar starts, such as 0.5 for a balance control.
  final double originValue;

  @override
  final String? label;

  @override
  bool supports(SensorBinding binding) => switch (binding) {
    StepBinding() => steps != null,
    AxisMotionBinding() || CustomSensorBinding() || NoSensorBinding() => true,
    _ => false,
  };

  @override
  void validate() {
    for (final (name, value) in [
      ('initialValue', initialValue),
      ('originValue', originValue),
    ]) {
      _check(
        value >= 0 && value <= 1,
        value,
        '$runtimeType.$name',
        'must be from 0 to 1',
      );
    }
    _check(
      (steps ?? 1) >= 1,
      steps,
      '$runtimeType.steps',
      'must be at least 1',
    );
  }

  @override
  Map<String, Object?> get _options => {
    'steps': steps,
    'initialValue': initialValue,
    'originValue': originValue,
    'label': label,
  };
}

/// Stands for every [ValueSensor] a later minor release may add.
///
/// It is never made and not exported, so a `switch` outside this package
/// can't name it and the compiler asks for a default case there. Inside the
/// package a `switch` names it, and the compiler goes on listing the places
/// that a new sensor has to be handled in.
@internal
abstract final class UnlistedValueSensor extends ValueSensor {
  const UnlistedValueSensor._();
}

/// A knob with a first and a last position: a rotary potentiometer.
///
/// For a knob that turns on without an end, see [RotaryEncoderSensor].
final class KnobSensor extends ValueSensor {
  /// Creates a knob that turns by [sweepAngle] degrees from 0 to 1.
  const KnobSensor({
    this.sweepAngle = 270,
    this.motion = KnobMotion.automatic,
    super.steps,
    super.initialValue,
    super.originValue,
    super.label,
    super.semanticLabel,
  });

  /// The turn from 0 to 1 in degrees. The gap faces down.
  final double sweepAngle;

  /// How the finger turns the knob.
  final KnobMotion motion;

  @override
  String get defaultSemanticLabel => 'Knob';

  @override
  void validate() {
    super.validate();
    _check(
      sweepAngle >= 30 && sweepAngle <= 360,
      sweepAngle,
      'KnobSensor.sweepAngle',
      'must be from 30 to 360',
    );
  }

  @override
  Map<String, Object?> get _options => {
    'sweepAngle': sweepAngle,
    'motion': motion,
    ...super._options,
  };
}

/// A cap on a track: a linear potentiometer, or fader.
///
/// The cap moves with the finger from wherever the finger lands, so a touch
/// never makes the value jump unless [shouldJumpToTouch] is set.
final class SliderSensor extends ValueSensor {
  /// Creates a slider along [axis], with 0 at the bottom or the left.
  const SliderSensor({
    this.axis = Axis.vertical,
    this.shouldJumpToTouch = false,
    super.steps,
    super.initialValue,
    super.originValue,
    super.label,
    super.semanticLabel,
  });

  /// The direction the cap slides.
  final Axis axis;

  /// Whether the cap goes to where the finger lands.
  final bool shouldJumpToTouch;

  @override
  String get defaultSemanticLabel => 'Slider';

  @override
  Map<String, Object?> get _options => {
    'axis': axis,
    'shouldJumpToTouch': shouldJumpToTouch,
    ...super._options,
  };
}

/// A button whose flick, drag or hold opens an arc of actions.
///
/// It takes a [RadialMenuBinding], which holds the items, and does not open
/// without one.
///
/// A finger that moves past [openThreshold] from its down position, or that
/// stays for the keyboard's long-press duration, opens the menu. Its items are
/// placed on an arc around the down position, spanning [sweepAngle] and
/// [radius] away. The arc opens upward by default, so it fits above a
/// bottom-edge keyboard, and flips down when there is more room below.
///
/// Sliding toward an item highlights it by angle, once the finger is farther
/// than [deadZone] from the centre. Lifting on a highlighted item runs its
/// action through the controller exactly like a key tap; lifting in the centre
/// or with nothing highlighted cancels. While the menu is open the keyboard
/// dims, and the menu draws above the keys without taking touches.
///
/// The button shows an [icon] or a [label], or else three dots. Between keys it
/// is a round button, in a key's place it looks like the keys beside it, and a
/// large sensor fans out a dot for each item.
///
/// Distances are in logical pixels and are multiplied by the keyboard's scale
/// factor. A screen reader can trigger every item through custom actions, and
/// the sensor takes no focus.
final class RadialMenuSensor extends KeyboardSensor {
  /// Creates a radial menu.
  const RadialMenuSensor({
    this.sweepAngle = 180,
    this.radius = 96,
    this.deadZone = 16,
    this.openThreshold = 12,
    this.icon,
    this.label,
    super.semanticLabel,
  });

  /// The angle of the arc in degrees, from 15 to 360, a half circle by default.
  final double sweepAngle;

  /// The distance of the item centres from the down position, before scaling.
  final double radius;

  /// The distance from the centre within which nothing is highlighted, before
  /// scaling.
  final double deadZone;

  /// How far the finger must move to open the menu, before scaling.
  final double openThreshold;

  /// An icon on the resting button, drawn in place of [label].
  ///
  /// A layer's binding can show another one with [RadialMenuBinding.icon].
  final IconData? icon;

  @override
  final String? label;

  @override
  String get defaultSemanticLabel => 'Radial menu';

  @override
  bool supports(SensorBinding binding) =>
      binding is RadialMenuBinding ||
      binding is NoSensorBinding ||
      binding is CustomSensorBinding;

  @override
  void validate() {
    _check(
      sweepAngle >= 15 && sweepAngle <= 360,
      sweepAngle,
      'RadialMenuSensor.sweepAngle',
      'must be from 15 to 360 degrees',
    );
    _check(
      radius > 0 && radius.isFinite,
      radius,
      'RadialMenuSensor.radius',
      'must be finite and greater than 0',
    );
    for (final (name, value) in [
      ('deadZone', deadZone),
      ('openThreshold', openThreshold),
    ]) {
      _check(
        value >= 0 && value.isFinite,
        value,
        'RadialMenuSensor.$name',
        'must be finite and not negative',
      );
    }
  }

  @override
  Map<String, Object?> get _options => {
    'sweepAngle': sweepAngle,
    'radius': radius,
    'deadZone': deadZone,
    'openThreshold': openThreshold,
    'icon': icon,
    'label': label,
  };
}

/// A sensor of a host's own making, with its own engine and face.
///
/// [createEngine] makes its engine from the context the keyboard hands
/// it, and [buildFace] builds its face from the details of its slot.
/// It is placed with `SensorSlot`, `RowSensor` and `FloatingSensor` like
/// any built-in sensor, layers bind it in `sensorBindings` with any
/// binding at all — a keymap accepts every binding on it, and the engine
/// decides what it understands — and its presses go through its
/// [pressKeyId] like any sensor's.
///
/// Gesture routing, the cutouts around a floating one, D-pad focus (when
/// [enableFocus] is set) and screen-reader semantics work as they do for
/// built-in sensors.
///
/// It is experimental, as `sensor_kit.dart` is: a minor release may change it.
@experimental
final class CustomSensor extends KeyboardSensor {
  /// Creates a custom sensor.
  const CustomSensor({
    required this.createEngine,
    required this.buildFace,
    this.pressKeyId,
    super.semanticLabel,
    this.enableFocus = true,
  });

  /// Makes the sensor's engine from its context.
  ///
  /// The host calls it in place of a built-in engine, with a context
  /// that works through the public sensor API alone.
  final SensorEngine Function(SensorEngineContext context) createEngine;

  /// Builds the sensor's face from its details.
  ///
  /// The sensor's widget calls it in place of a built-in painter.
  final Widget Function(BuildContext context, SensorFaceDetails details)
  buildFace;

  /// The key that pressing the sensor presses, or null for none.
  @override
  final String? pressKeyId;

  /// Whether the sensor takes part in D-pad and remote focus traversal.
  final bool enableFocus;

  @override
  String get defaultSemanticLabel => 'Custom sensor';

  @override
  bool supports(SensorBinding binding) => true;

  @override
  Map<String, Object?> get _options => {
    'createEngine': createEngine,
    'buildFace': buildFace,
    'pressKeyId': pressKeyId,
    'enableFocus': enableFocus,
  };
}
