import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PhysicalKeyboardKey;
import 'package:flutter/widgets.dart' show IconData;
import 'package:meta/meta.dart' show experimental;

import '../devices/gamepad_button.dart';
import '../devices/engines/hat_switch_composer.dart';
import 'keyboard_action.dart';
import 'radial_menu_item.dart';
import 'touchpad_options.dart';

part 'touchpad_binding.dart';

/// What a sensor does on a layer.
///
/// A keymap installs its sensors in `Keymap.sensors`, and each layer
/// says what they do in `KeyboardLayer.sensorBindings`, by sensor id. A sensor
/// that the top layer does not bind does what the next lower active layer
/// says, as a transparent key does. A sensor that no active layer binds is
/// still drawn and reports to the app, but drives nothing.
///
/// ```dart
/// Keymap(
///   sensors: const {'volume': RotaryEncoderSensor()},
///   layers: [
///     KeyboardLayer.rows('base', rows, sensorBindings: const {
///       'volume': StepBinding(
///         increase: KeyboardAction.deviceKey(ConsumerKeys.volumeUp),
///         decrease: KeyboardAction.deviceKey(ConsumerKeys.volumeDown),
///       ),
///     }),
///     KeyboardLayer.rows('fn', fnRows, sensorBindings: const {
///       'volume': StepBinding(
///         increase: KeyboardAction.deviceKey(ConsumerKeys.scanNext),
///         decrease: KeyboardAction.deviceKey(ConsumerKeys.scanPrevious),
///       ),
///     }),
///   ],
///   ...
/// );
/// ```
///
/// Pressing a sensor is not part of its binding: the sensor names a key with
/// its `pressKeyId`, and layers bind that key like any other.
///
/// A minor release may add subtypes: end a `switch` with a default case.
@immutable
sealed class SensorBinding {
  /// Creates a binding.
  const SensorBinding({this.label});

  /// Stops a sensor from doing what a lower layer says, and does nothing.
  const factory SensorBinding.none() = NoSensorBinding;

  /// A short text on the sensor while this binding is active, or null for the
  /// sensor's own label.
  ///
  /// Only sensors that draw a label show it.
  final String? label;

  /// Every action this binding can run.
  Iterable<KeyboardAction> get actions => const [];

  /// Throws an [ArgumentError] when an option is out of range.
  void validate() {}

  /// This binding with what it leaves open filled in from [lower].
  ///
  /// Only bindings with several independent parts leave something open, and
  /// only to a binding of their own kind. The others return themselves.
  SensorBinding over(SensorBinding lower) => this;
}

/// Stands for every [SensorBinding] a later minor release may add.
///
/// It is never made and not exported, so a `switch` outside this package
/// can't name it and the compiler asks for a default case there. Inside the
/// package a `switch` names it, and the compiler goes on listing the places
/// that a new binding has to be handled in.
@internal
abstract final class UnlistedSensorBinding extends SensorBinding {
  const UnlistedSensorBinding._();
}

/// A sensor's binding and the layer that gives it, both null without one.
@internal
typedef LayerSensorBinding = ({SensorBinding? binding, String? layerName});

/// A binding that does nothing and hides those of lower layers.
final class NoSensorBinding extends SensorBinding {
  /// Creates a binding that does nothing.
  const NoSensorBinding();

  @override
  bool operator ==(Object other) => other is NoSensorBinding;

  @override
  int get hashCode => (NoSensorBinding).hashCode;

  @override
  String toString() => 'SensorBinding.none()';
}

/// Runs an action for every step: a detent of a wheel or a rotary encoder, or
/// a step of a knob or a slider that has steps.
final class StepBinding extends SensorBinding {
  /// Creates a binding that runs [increase] and [decrease].
  const StepBinding({
    required this.increase,
    required this.decrease,
    super.label,
  });

  /// The action for a step up, right or clockwise.
  final KeyboardAction increase;

  /// The action for a step down, left or counterclockwise.
  final KeyboardAction decrease;

  @override
  Iterable<KeyboardAction> get actions => [increase, decrease];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StepBinding &&
          other.increase == increase &&
          other.decrease == decrease &&
          other.label == label;

  @override
  int get hashCode => Object.hash(StepBinding, increase, decrease, label);

  @override
  String toString() =>
      'StepBinding(increase: $increase, decrease: $decrease, label: $label)';
}

/// How a held direction repeats.
///
/// A minor release may add values: end a `switch` with a default case.
enum DirectionRepeat {
  /// Holds a key that drives the emulated devices and lets the other side
  /// repeat it. A key that only types repeats as a held key of the keyboard
  /// does.
  hold,

  /// Taps the key again and again instead of holding it.
  pulsed,
}

/// Runs an action for each direction of a D-pad, a joystick or a pointing
/// stick.
///
/// A direction without an action does what a lower layer's [DirectionBinding]
/// says, or nothing. Use [KeyboardAction.noop] to switch one off.
///
/// A sensor with eight directions holds two of the four main ones on a
/// diagonal, so up and right together go up and right. A diagonal with an
/// action of its own, such as [upRight], runs only that.
final class DirectionBinding extends SensorBinding {
  /// Creates a binding from an action per direction.
  const DirectionBinding({
    this.up,
    this.down,
    this.left,
    this.right,
    this.upLeft,
    this.upRight,
    this.downLeft,
    this.downRight,
    this.repeat,
    super.label,
  });

  /// The arrow keys.
  const DirectionBinding.arrows({DirectionRepeat? repeat, String? label})
    : this(
        up: const KeyboardAction.arrowUp(),
        down: const KeyboardAction.arrowDown(),
        left: const KeyboardAction.arrowLeft(),
        right: const KeyboardAction.arrowRight(),
        repeat: repeat,
        label: label,
      );

  /// The W, A, S and D keys of the emulated keyboard, as games use them.
  const DirectionBinding.wasd({DirectionRepeat? repeat, String? label})
    : this(
        up: const KeyboardAction.deviceKey(PhysicalKeyboardKey.keyW),
        down: const KeyboardAction.deviceKey(PhysicalKeyboardKey.keyS),
        left: const KeyboardAction.deviceKey(PhysicalKeyboardKey.keyA),
        right: const KeyboardAction.deviceKey(PhysicalKeyboardKey.keyD),
        repeat: repeat,
        label: label,
      );

  /// The D-pad of the emulated gamepad, which it reports as a hat switch.
  const DirectionBinding.hat({String? label})
    : this(
        up: const KeyboardAction.gamepadDPad(DPadDirection.up),
        down: const KeyboardAction.gamepadDPad(DPadDirection.down),
        left: const KeyboardAction.gamepadDPad(DPadDirection.left),
        right: const KeyboardAction.gamepadDPad(DPadDirection.right),
        repeat: DirectionRepeat.hold,
        label: label,
      );

  /// The action for up, or null.
  final KeyboardAction? up;

  /// The action for down, or null.
  final KeyboardAction? down;

  /// The action for left, or null.
  final KeyboardAction? left;

  /// The action for right, or null.
  final KeyboardAction? right;

  /// The action for up and left, or null to hold [up] and [left].
  final KeyboardAction? upLeft;

  /// The action for up and right, or null to hold [up] and [right].
  final KeyboardAction? upRight;

  /// The action for down and left, or null to hold [down] and [left].
  final KeyboardAction? downLeft;

  /// The action for down and right, or null to hold [down] and [right].
  final KeyboardAction? downRight;

  /// How a held direction repeats, or null for the sensor's own way.
  ///
  /// A pointing stick pulses, faster the further it leans. The others hold.
  final DirectionRepeat? repeat;

  @override
  Iterable<KeyboardAction> get actions => [
    ?up,
    ?down,
    ?left,
    ?right,
    ?upLeft,
    ?upRight,
    ?downLeft,
    ?downRight,
  ];

  @override
  DirectionBinding over(SensorBinding lower) => lower is! DirectionBinding
      ? this
      : DirectionBinding(
          up: up ?? lower.up,
          down: down ?? lower.down,
          left: left ?? lower.left,
          right: right ?? lower.right,
          upLeft: upLeft ?? lower.upLeft,
          upRight: upRight ?? lower.upRight,
          downLeft: downLeft ?? lower.downLeft,
          downRight: downRight ?? lower.downRight,
          repeat: repeat ?? lower.repeat,
          label: label ?? lower.label,
        );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DirectionBinding &&
          other.up == up &&
          other.down == down &&
          other.left == left &&
          other.right == right &&
          other.upLeft == upLeft &&
          other.upRight == upRight &&
          other.downLeft == downLeft &&
          other.downRight == downRight &&
          other.repeat == repeat &&
          other.label == label;

  @override
  int get hashCode => Object.hash(
    DirectionBinding,
    up,
    down,
    left,
    right,
    upLeft,
    upRight,
    downLeft,
    downRight,
    repeat,
    label,
  );

  @override
  String toString() =>
      'DirectionBinding(up: $up, down: $down, left: $left, right: $right, '
      'upLeft: $upLeft, upRight: $upRight, downLeft: $downLeft, '
      'downRight: $downRight, repeat: $repeat, label: $label)';
}

/// Moves something continuously: the mouse pointer, the mouse wheel or an axis
/// of the gamepad.
///
/// Which sensor can drive what is up to the sensor, see
/// `KeyboardSensor.supports`.
///
/// Closed on purpose: a continuous motion of your own is a
/// `CustomSensorBinding` on a sensor that accepts it, driven by the
/// sensor's own engine instead.
///
/// A minor release may add subtypes: end a `switch` with a default case.
sealed class MotionBinding extends SensorBinding {
  /// Creates a motion binding.
  const MotionBinding({super.label});

  /// The mouse pointer, [speed] times as fast as the sensor's own speed.
  const factory MotionBinding.mouse({double speed, String? label}) =
      MouseMotionBinding;

  /// The mouse wheel, [speed] times as fast as the sensor's own speed.
  const factory MotionBinding.scroll({double speed, String? label}) =
      ScrollMotionBinding;

  /// The left stick of the gamepad.
  const factory MotionBinding.leftStick({String? label}) =
      LeftStickMotionBinding;

  /// The right stick of the gamepad.
  const factory MotionBinding.rightStick({String? label}) =
      RightStickMotionBinding;

  /// One auxiliary axis per direction of a joystick. A null axis is left
  /// alone.
  ///
  /// A value follows its axis's configured range around the resting value: a
  /// centred stick gives the resting value, and a unipolar axis uses its
  /// minimum for the negative half.
  const factory MotionBinding.axes({
    AuxiliaryAxis? x,
    AuxiliaryAxis? y,
    String? label,
  }) = AxesMotionBinding;

  /// The left trigger of the gamepad.
  const factory MotionBinding.leftTrigger({String? label}) =
      LeftTriggerMotionBinding;

  /// The right trigger of the gamepad.
  const factory MotionBinding.rightTrigger({String? label}) =
      RightTriggerMotionBinding;

  /// An auxiliary axis of the gamepad.
  ///
  /// A trigger moves it from its resting value to its maximum, a knob or a
  /// slider over its whole range.
  const factory MotionBinding.axis(AuxiliaryAxis axis, {String? label}) =
      AxisMotionBinding;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MotionBinding &&
          other.runtimeType == runtimeType &&
          other.label == label;

  @override
  int get hashCode => Object.hash(runtimeType, label);

  @override
  String toString() => '$runtimeType(label: $label)';
}

/// Stands for every [MotionBinding] a later minor release may add.
///
/// It is never made and not exported, so a `switch` outside this package
/// can't name it and the compiler asks for a default case there. Inside the
/// package a `switch` names it, and the compiler goes on listing the places
/// that a new binding has to be handled in.
@internal
abstract final class UnlistedMotionBinding extends MotionBinding {
  const UnlistedMotionBinding._();
}

void _validateSpeed(double speed, String name) {
  if (!(speed > 0) || !speed.isFinite) {
    throw ArgumentError.value(speed, name, 'must be finite and greater than 0');
  }
}

/// A motion binding that moves the mouse pointer.
final class MouseMotionBinding extends MotionBinding {
  /// Creates a pointer binding.
  const MouseMotionBinding({this.speed = 1, super.label});

  /// How many times as fast as the sensor's own speed the pointer moves.
  final double speed;

  @override
  void validate() => _validateSpeed(speed, 'MotionBinding.mouse.speed');

  @override
  bool operator ==(Object other) =>
      super == other && other is MouseMotionBinding && other.speed == speed;

  @override
  int get hashCode => Object.hash(super.hashCode, speed);

  @override
  String toString() => 'MotionBinding.mouse(speed: $speed, label: $label)';
}

/// A motion binding that turns the mouse wheel.
final class ScrollMotionBinding extends MotionBinding {
  /// Creates a scroll binding.
  const ScrollMotionBinding({this.speed = 1, super.label});

  /// How many times as fast as the sensor's own speed it scrolls.
  final double speed;

  @override
  void validate() => _validateSpeed(speed, 'MotionBinding.scroll.speed');

  @override
  bool operator ==(Object other) =>
      super == other && other is ScrollMotionBinding && other.speed == speed;

  @override
  int get hashCode => Object.hash(super.hashCode, speed);

  @override
  String toString() => 'MotionBinding.scroll(speed: $speed, label: $label)';
}

/// A motion binding that moves the left gamepad stick.
final class LeftStickMotionBinding extends MotionBinding {
  /// Creates a left-stick binding.
  const LeftStickMotionBinding({super.label});
}

/// A motion binding that moves the right gamepad stick.
final class RightStickMotionBinding extends MotionBinding {
  /// Creates a right-stick binding.
  const RightStickMotionBinding({super.label});
}

/// A motion binding that moves auxiliary axes.
final class AxesMotionBinding extends MotionBinding {
  /// Creates a binding of two axes.
  const AxesMotionBinding({this.x, this.y, super.label});

  /// The axis that takes the horizontal value, or null.
  final AuxiliaryAxis? x;

  /// The axis that takes the vertical value, or null.
  final AuxiliaryAxis? y;

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is AxesMotionBinding &&
      other.x == x &&
      other.y == y;

  @override
  int get hashCode => Object.hash(super.hashCode, x, y);

  @override
  String toString() =>
      'MotionBinding.axes(x: ${x?.name}, y: ${y?.name}, label: $label)';
}

/// A motion binding that moves the left gamepad trigger.
final class LeftTriggerMotionBinding extends MotionBinding {
  /// Creates a left-trigger binding.
  const LeftTriggerMotionBinding({super.label});
}

/// A motion binding that moves the right gamepad trigger.
final class RightTriggerMotionBinding extends MotionBinding {
  /// Creates a right-trigger binding.
  const RightTriggerMotionBinding({super.label});
}

/// A motion binding that moves one auxiliary axis.
final class AxisMotionBinding extends MotionBinding {
  /// Creates a binding of [axis].
  const AxisMotionBinding(this.axis, {super.label});

  /// The axis that is moved.
  final AuxiliaryAxis axis;

  @override
  bool operator ==(Object other) =>
      super == other && other is AxisMotionBinding && other.axis == axis;

  @override
  int get hashCode => Object.hash(super.hashCode, axis);

  @override
  String toString() => 'MotionBinding.axis(${axis.name}, label: $label)';
}

/// The choices of a radial menu.
///
/// A layer replaces the whole menu. A menu that is open keeps its items.
final class RadialMenuBinding extends SensorBinding {
  /// Creates a menu with [items], from one to [maxItems] in arc order.
  ///
  /// [icon] and [label] are drawn on the resting button, the icon when both are
  /// given. Without either, the button shows what the sensor says.
  const RadialMenuBinding(this.items, {super.label, this.icon});

  /// The most items one radial menu holds.
  static const int maxItems = 8;

  /// The choices of the menu, in arc order.
  final List<RadialMenuItem> items;

  /// An icon on the resting button, drawn in place of [label].
  final IconData? icon;

  @override
  Iterable<KeyboardAction> get actions => [
    for (final item in items) item.action,
  ];

  @override
  void validate() {
    if (items.isEmpty || items.length > maxItems) {
      throw ArgumentError.value(
        items.length,
        'RadialMenuBinding.items',
        'A radial menu needs 1 to $maxItems items',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RadialMenuBinding &&
          listEquals(other.items, items) &&
          other.label == label &&
          other.icon == icon;

  @override
  int get hashCode =>
      Object.hash(RadialMenuBinding, Object.hashAll(items), label, icon);

  @override
  String toString() => 'RadialMenuBinding($items)';
}

/// A binding of a host's own making, for a sensor of its own.
///
/// It may bind any sensor: a built-in engine treats it as no binding,
/// and a `CustomSensor`'s engine reads it from its context's
/// `currentBinding` and decides what [id] and [data] mean, so it changes
/// with the layers like any other binding.
@experimental
final class CustomSensorBinding extends SensorBinding {
  /// Creates a binding named [id], carrying [data] for the engine.
  const CustomSensorBinding({required this.id, this.data});

  /// The name of the binding, for the engine to match on.
  final String id;

  /// Whatever the engine needs, which the package never reads.
  final Object? data;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CustomSensorBinding && other.id == id && other.data == data;

  @override
  int get hashCode => Object.hash(CustomSensorBinding, id, data);

  @override
  String toString() => 'CustomSensorBinding($id, data: $data)';
}
