import 'package:flutter/foundation.dart';
import 'package:meta/meta.dart' show experimental;

import '../devices/mouse_button.dart';
import '../devices/engines/pointer_acceleration.dart';
import '../devices/engines/wheel_detents.dart';
import 'keyboard_action.dart';

/// A speed-dependent pointer gain.
///
/// It is off by default: a host already accelerates a real pointer. When it is
/// on, the gain stays 1 up to [threshold] and then rises linearly to [maxGain]
/// at twice the threshold.
@experimental
@immutable
final class PointerAcceleration {
  /// Creates a pointer acceleration.
  ///
  /// [threshold] is the speed in logical pixels per second where the gain
  /// starts, and [maxGain] the gain it reaches.
  const PointerAcceleration({this.threshold = 600, this.maxGain = 2});

  /// The speed, in logical pixels per second, below which the gain is 1.
  final double threshold;

  /// The gain at twice [threshold] and beyond.
  final double maxGain;

  /// The multiplier for a pointer moving at [speed] logical pixels per second.
  double gainFor(double speed) => PointerAccelerationCurve(
    threshold: threshold,
    maxGain: maxGain,
  ).gainFor(speed);

  /// Throws an [ArgumentError] when an option is out of range.
  void validate() => PointerAccelerationCurve(
    threshold: threshold,
    maxGain: maxGain,
  ).validate();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PointerAcceleration &&
          other.threshold == threshold &&
          other.maxGain == maxGain;

  @override
  int get hashCode => Object.hash(threshold, maxGain);

  @override
  String toString() =>
      'PointerAcceleration(threshold: $threshold, maxGain: $maxGain)';
}

/// The mouse buttons of one, two and three finger taps.
///
/// A null button disables that tap.
@experimental
@immutable
final class TouchpadTapButtons {
  /// Creates tap buttons.
  const TouchpadTapButtons({
    this.oneFinger,
    this.twoFingers,
    this.threeFingers,
  });

  /// Left for one finger, right for two, middle for three.
  static const TouchpadTapButtons standard = TouchpadTapButtons(
    oneFinger: MouseButton.left,
    twoFingers: MouseButton.right,
    threeFingers: MouseButton.middle,
  );

  /// No tapping at all.
  static const TouchpadTapButtons none = TouchpadTapButtons();

  /// The button of a one-finger tap, or null for none.
  final MouseButton? oneFinger;

  /// The button of a two-finger tap, or null for none.
  final MouseButton? twoFingers;

  /// The button of a three-finger tap, or null for none.
  final MouseButton? threeFingers;

  /// The button of a tap with [fingers] fingers, or null for none.
  MouseButton? buttonFor(int fingers) => switch (fingers) {
    1 => oneFinger,
    2 => twoFingers,
    3 => threeFingers,
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TouchpadTapButtons &&
          other.oneFinger == oneFinger &&
          other.twoFingers == twoFingers &&
          other.threeFingers == threeFingers;

  @override
  int get hashCode => Object.hash(oneFinger, twoFingers, threeFingers);

  @override
  String toString() =>
      'TouchpadTapButtons(oneFinger: $oneFinger, twoFingers: $twoFingers, '
      'threeFingers: $threeFingers)';
}

/// How a touchpad turns finger travel into scroll detents.
///
/// It is shared by two-finger scrolling, edge scrolling and a touchpad that
/// scrolls with one finger.
@experimental
@immutable
final class TouchpadScrolling {
  /// Creates scroll settings.
  ///
  /// [detentPixels] is the finger travel of one detent in unscaled logical
  /// pixels. [isNaturalScrolling] makes the content follow the fingers, as a
  /// touch screen does; without it the fingers move the scrollbar. Coasting
  /// keeps the scroll going after the fingers lift, slowing down each tick.
  const TouchpadScrolling({
    this.detentPixels = 12,
    this.isNaturalScrolling = false,
    this.enableCoasting = false,
  });

  /// The logical pixels of finger travel per detent.
  final double detentPixels;

  /// Whether the content follows the fingers.
  final bool isNaturalScrolling;

  /// Whether the scroll coasts after the fingers lift.
  final bool enableCoasting;

  /// Throws an [ArgumentError] when an option is out of range.
  void validate() => WheelDetents(detentPixels: detentPixels).validate();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TouchpadScrolling &&
          other.detentPixels == detentPixels &&
          other.isNaturalScrolling == isNaturalScrolling &&
          other.enableCoasting == enableCoasting;

  @override
  int get hashCode =>
      Object.hash(detentPixels, isNaturalScrolling, enableCoasting);

  @override
  String toString() =>
      'TouchpadScrolling(detentPixels: $detentPixels, '
      'isNaturalScrolling: $isNaturalScrolling, '
      'enableCoasting: $enableCoasting)';
}

/// One-finger scrolling along the edges of a touchpad.
@experimental
@immutable
final class EdgeScrolling {
  /// Creates edge scrolling with strips of [width] of the sensor.
  ///
  /// A finger that lands in the right strip scrolls vertically and one in the
  /// bottom strip horizontally, when the mouse has a horizontal wheel.
  /// [width] is a fraction of the sensor, greater than 0 and at most 1.
  const EdgeScrolling({this.width = 0.1});

  /// The width of the strips as a fraction of the sensor.
  final double width;

  /// Throws an [ArgumentError] when [width] is out of range.
  void validate() {
    if (!(width > 0 && width <= 1)) {
      throw ArgumentError.value(
        width,
        'EdgeScrolling.width',
        'must be greater than 0 and at most 1',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is EdgeScrolling && other.width == width;

  @override
  int get hashCode => width.hashCode;

  @override
  String toString() => 'EdgeScrolling(width: $width)';
}

/// The bottom-right soft zone of a clickpad.
///
/// A finger resting in it turns a [KeyboardAction.touchpadClick] into a right
/// click, and its motion is suppressed.
@experimental
@immutable
final class ClickpadZone {
  /// Creates a zone of [width] and [height] fractions of the sensor.
  ///
  /// Both are greater than 0 and at most 1, anchored to the bottom-right
  /// corner.
  const ClickpadZone({this.width = 0.5, this.height = 0.2});

  /// The width of the zone as a fraction of the sensor.
  final double width;

  /// The height of the zone as a fraction of the sensor.
  final double height;

  /// Throws an [ArgumentError] when a fraction is out of range.
  void validate() {
    if (!(width > 0 && width <= 1)) {
      throw ArgumentError.value(
        width,
        'ClickpadZone.width',
        'must be greater than 0 and at most 1',
      );
    }
    if (!(height > 0 && height <= 1)) {
      throw ArgumentError.value(
        height,
        'ClickpadZone.height',
        'must be greater than 0 and at most 1',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ClickpadZone && other.width == width && other.height == height;

  @override
  int get hashCode => Object.hash(width, height);

  @override
  String toString() => 'ClickpadZone(width: $width, height: $height)';
}

/// How a pinch of two fingers zooms on the other side.
///
/// A mouse and a keyboard cannot send a pinch itself, so it is translated.
/// [TouchpadMotion.multiTouch] sends the real fingers instead.
///
/// Closed on purpose: a pinch translation of your own replaces the
/// whole touchpad sensor with a `CustomSensor` instead.
///
/// A minor release may add subtypes: end a `switch` with a default case.
@experimental
@immutable
sealed class TouchpadZoom {
  /// Creates a zoom.
  const TouchpadZoom();

  /// Turns the wheel with Control held, as browsers and most apps on Windows
  /// and Linux expect.
  ///
  /// [detentsPerDoubling] is how many detents make the fingers' distance
  /// twice as large. The default follows the fingers when one detent zooms by
  /// a tenth, as it does in a browser.
  const factory TouchpadZoom.controlWheel({double detentsPerDoubling}) =
      ControlWheelTouchpadZoom;

  /// Runs an action for every [scaleStep] the fingers move apart or together.
  const factory TouchpadZoom.actions({
    required KeyboardAction zoomIn,
    required KeyboardAction zoomOut,
    double scaleStep,
  }) = ActionsTouchpadZoom;

  /// No zoom. A pinch is still reported to the app.
  const factory TouchpadZoom.none() = NoTouchpadZoom;

  /// Throws an [ArgumentError] when an option is out of range.
  void validate() {}
}

/// Stands for every [TouchpadZoom] a later minor release may add.
///
/// It is never made and not exported, so a `switch` outside this package
/// can't name it and the compiler asks for a default case there. Inside the
/// package a `switch` names it, and the compiler goes on listing the places
/// that a new zoom has to be handled in.
@internal
abstract final class UnlistedTouchpadZoom extends TouchpadZoom {
  const UnlistedTouchpadZoom._();
}

/// A [TouchpadZoom] that does nothing.
@experimental
final class NoTouchpadZoom extends TouchpadZoom {
  /// Creates a zoom that does nothing.
  const NoTouchpadZoom();

  @override
  bool operator ==(Object other) => other is NoTouchpadZoom;

  @override
  int get hashCode => (NoTouchpadZoom).hashCode;

  @override
  String toString() => 'TouchpadZoom.none()';
}

/// A [TouchpadZoom] that turns the wheel with Control held.
@experimental
final class ControlWheelTouchpadZoom extends TouchpadZoom {
  /// Creates a wheel zoom.
  const ControlWheelTouchpadZoom({this.detentsPerDoubling = 7});

  /// The wheel detents for twice the distance between the fingers.
  final double detentsPerDoubling;

  @override
  void validate() {
    if (!(detentsPerDoubling > 0) || !detentsPerDoubling.isFinite) {
      throw ArgumentError.value(
        detentsPerDoubling,
        'TouchpadZoom.detentsPerDoubling',
        'must be finite and greater than 0',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ControlWheelTouchpadZoom &&
          other.detentsPerDoubling == detentsPerDoubling;

  @override
  int get hashCode => Object.hash(ControlWheelTouchpadZoom, detentsPerDoubling);

  @override
  String toString() =>
      'TouchpadZoom.controlWheel(detentsPerDoubling: $detentsPerDoubling)';
}

/// A [TouchpadZoom] that runs an action per step.
@experimental
final class ActionsTouchpadZoom extends TouchpadZoom {
  /// Creates an action zoom.
  const ActionsTouchpadZoom({
    required this.zoomIn,
    required this.zoomOut,
    this.scaleStep = 1.2,
  });

  /// The action for fingers that move apart.
  final KeyboardAction zoomIn;

  /// The action for fingers that move together.
  final KeyboardAction zoomOut;

  /// The change of the fingers' distance that runs an action, above 1.
  final double scaleStep;

  @override
  void validate() {
    if (!(scaleStep > 1) || !scaleStep.isFinite) {
      throw ArgumentError.value(
        scaleStep,
        'TouchpadZoom.scaleStep',
        'must be finite and greater than 1',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActionsTouchpadZoom &&
          other.zoomIn == zoomIn &&
          other.zoomOut == zoomOut &&
          other.scaleStep == scaleStep;

  @override
  int get hashCode => Object.hash(zoomIn, zoomOut, scaleStep);

  @override
  String toString() =>
      'TouchpadZoom.actions(zoomIn: $zoomIn, zoomOut: $zoomOut, '
      'scaleStep: $scaleStep)';
}

/// What one finger on a touchpad does.
///
/// A minor release may add values: end a `switch` with a default case.
@experimental
enum TouchpadMotion {
  /// Moves the mouse pointer. Two fingers scroll.
  pointer,

  /// Scrolls, as two fingers do.
  scroll,

  /// Nothing moves here: every finger goes to the emulated touchpad as a
  /// digitizer contact, and the other side recognises the gestures.
  multiTouch,

  /// Nothing. Taps and gestures of several fingers still work.
  none,
}
