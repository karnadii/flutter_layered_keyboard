import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PhysicalKeyboardKey;

import 'keyboard_action.dart';

/// How a pinch of two fingers zooms on the other side.
///
/// A mouse and a keyboard cannot send a pinch itself, so it is translated.
/// Multi-touch mode sends the real fingers instead.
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

  /// Throws an [ArgumentError] when an option is out of range.
  void validate();
}

/// A [TouchpadZoom] that turns the wheel with Control held.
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

/// What the gestures of a touchpad do besides scrolling and swiping.
///
/// Two fingers do one thing at a time: they scroll, pinch or rotate,
/// whichever they start with, until one lifts. A gesture without an action
/// still reports a `TouchpadGestureEvent` to the app.
///
/// The presets only use shortcuts their system has by default. `SwipeShortcuts`
/// has the swipes that go with them.
@immutable
class TouchpadGestures {
  /// Creates gestures. Only the pinch does something by default.
  const TouchpadGestures({
    this.zoom = const TouchpadZoom.controlWheel(),
    this.rotateClockwise,
    this.rotateCounterclockwise,
    this.rotationStep = 30,
    this.twoFingerDoubleTap,
    this.rightEdgeSwipe,
    this.fourFingerPinch,
    this.fourFingerSpread,
    this.fourFingerTap,
  });

  /// No gesture does anything.
  static const TouchpadGestures none = TouchpadGestures(zoom: null);

  /// Windows gestures.
  ///
  /// A pinch zooms with Ctrl and the wheel. A four-finger tap and a swipe in
  /// from the right edge open the notifications (Meta+N).
  static const TouchpadGestures windows = TouchpadGestures(
    rightEdgeSwipe: KeyboardAction.keyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.keyN,
    ]),
    fourFingerTap: KeyboardAction.keyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.keyN,
    ]),
  );

  /// macOS gestures.
  ///
  /// A pinch zooms with Cmd+Equal and Cmd+Minus. Four fingers that move
  /// together open Spotlight (Cmd+Space), which also lists the apps, and
  /// moving them apart shows the desktop (F11).
  static const TouchpadGestures macos = TouchpadGestures(
    zoom: TouchpadZoom.actions(
      zoomIn: KeyboardAction.keyChord([
        PhysicalKeyboardKey.metaLeft,
        PhysicalKeyboardKey.equal,
      ]),
      zoomOut: KeyboardAction.keyChord([
        PhysicalKeyboardKey.metaLeft,
        PhysicalKeyboardKey.minus,
      ]),
    ),
    fourFingerPinch: KeyboardAction.keyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.space,
    ]),
    fourFingerSpread: KeyboardAction.key(PhysicalKeyboardKey.f11),
  );

  /// GNOME gestures: a pinch zooms with Ctrl and the wheel.
  static const TouchpadGestures gnome = TouchpadGestures();

  /// What a pinch of two fingers does, or null for nothing.
  final TouchpadZoom? zoom;

  /// The action for every [rotationStep] two fingers turn clockwise, or null.
  final KeyboardAction? rotateClockwise;

  /// The action for every [rotationStep] two fingers turn the other way, or
  /// null.
  final KeyboardAction? rotateCounterclockwise;

  /// The turn that runs a rotate action, in degrees.
  final double rotationStep;

  /// The action of a double tap with two fingers, or null.
  ///
  /// It delays the click of a two-finger tap, which has to wait whether a
  /// second tap follows.
  final KeyboardAction? twoFingerDoubleTap;

  /// The action of two fingers that swipe in from the right edge, or null.
  final KeyboardAction? rightEdgeSwipe;

  /// The action of four or more fingers that move together, or null.
  final KeyboardAction? fourFingerPinch;

  /// The action of four or more fingers that move apart, or null.
  final KeyboardAction? fourFingerSpread;

  /// The action of a tap with four fingers, or null.
  final KeyboardAction? fourFingerTap;

  /// Every action that is set.
  Iterable<KeyboardAction> get actions => [
    if (zoom case ActionsTouchpadZoom(:final zoomIn, :final zoomOut)) ...[
      zoomIn,
      zoomOut,
    ],
    ?rotateClockwise,
    ?rotateCounterclockwise,
    ?twoFingerDoubleTap,
    ?rightEdgeSwipe,
    ?fourFingerPinch,
    ?fourFingerSpread,
    ?fourFingerTap,
  ];

  /// Throws an [ArgumentError] when an option is out of range.
  void validate() {
    zoom?.validate();
    if (!(rotationStep > 0) || !rotationStep.isFinite) {
      throw ArgumentError.value(
        rotationStep,
        'TouchpadGestures.rotationStep',
        'must be finite and greater than 0',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TouchpadGestures &&
          other.zoom == zoom &&
          other.rotateClockwise == rotateClockwise &&
          other.rotateCounterclockwise == rotateCounterclockwise &&
          other.rotationStep == rotationStep &&
          other.twoFingerDoubleTap == twoFingerDoubleTap &&
          other.rightEdgeSwipe == rightEdgeSwipe &&
          other.fourFingerPinch == fourFingerPinch &&
          other.fourFingerSpread == fourFingerSpread &&
          other.fourFingerTap == fourFingerTap;

  @override
  int get hashCode => Object.hash(
    zoom,
    rotateClockwise,
    rotateCounterclockwise,
    rotationStep,
    twoFingerDoubleTap,
    rightEdgeSwipe,
    fourFingerPinch,
    fourFingerSpread,
    fourFingerTap,
  );

  @override
  String toString() =>
      'TouchpadGestures(zoom: $zoom, rotateClockwise: $rotateClockwise, '
      'rotateCounterclockwise: $rotateCounterclockwise, '
      'rotationStep: $rotationStep, twoFingerDoubleTap: $twoFingerDoubleTap, '
      'rightEdgeSwipe: $rightEdgeSwipe, fourFingerPinch: $fourFingerPinch, '
      'fourFingerSpread: $fourFingerSpread, fourFingerTap: $fourFingerTap)';
}
