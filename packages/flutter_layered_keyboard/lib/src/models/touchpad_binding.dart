part of 'sensor_binding.dart';

/// What a touchpad does: one finger, taps and the gestures of several fingers.
///
/// Each part is separate. A part that is null does what a lower layer's
/// [TouchpadBinding] says, so a layer names only what it changes, such as one
/// swipe. What no layer names is the usual touchpad: one finger moves the
/// pointer, taps click and a pinch zooms with Ctrl and the wheel. Use
/// [KeyboardAction.noop], [TouchpadTapButtons.none] or [TouchpadZoom.none] to
/// switch a part off.
///
/// The presets only use shortcuts their system has by default. [over] changes
/// parts of one:
///
/// ```dart
/// final binding = const TouchpadBinding(
///   threeFingerUp: KeyboardAction.deviceKey(ConsumerKeys.playPause),
/// ).over(TouchpadBinding.macos);
/// ```
///
/// Two fingers do one thing at a time: they scroll, pinch or rotate, whichever
/// they start with, until one lifts. A swipe runs once, when the fingers passed
/// a threshold along one axis, and "left" means the fingers moved left. A
/// gesture without an action still reports a `TouchpadGestureEvent` to the app.
final class TouchpadBinding extends SensorBinding {
  /// Creates a binding of the parts that are given.
  const TouchpadBinding({
    this.motion,
    this.speed,
    this.tapButtons,
    this.zoom,
    this.rotateClockwise,
    this.rotateCounterclockwise,
    this.oneFingerDoubleTap,
    this.twoFingerDoubleTap,
    this.twoFingerLeft,
    this.twoFingerRight,
    this.rightEdgeSwipe,
    this.threeFingerUp,
    this.threeFingerDown,
    this.threeFingerLeft,
    this.threeFingerRight,
    this.fourFingerUp,
    this.fourFingerDown,
    this.fourFingerLeft,
    this.fourFingerRight,
    this.fourFingerPinch,
    this.fourFingerSpread,
    this.fourFingerTap,
  });

  /// What a touchpad does where no layer says otherwise.
  static const TouchpadBinding standard = TouchpadBinding(
    motion: TouchpadMotion.pointer,
    speed: 1,
    tapButtons: TouchpadTapButtons.standard,
    zoom: TouchpadZoom.controlWheel(),
  );

  /// The gestures of Windows.
  ///
  /// Three fingers up opens Task View (Meta+Tab), down shows the desktop
  /// (Meta+D), and left and right switch apps (Alt+Shift+Tab and Alt+Tab).
  /// Four fingers do the same up and down, and switch virtual desktops left
  /// and right (Ctrl+Meta+Right and Ctrl+Meta+Left), so the desktop follows the
  /// fingers. A four-finger tap and a swipe in from the right edge open the
  /// notifications (Meta+N).
  static const TouchpadBinding windows = TouchpadBinding(
    threeFingerUp: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.tab,
    ]),
    threeFingerDown: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.keyD,
    ]),
    threeFingerLeft: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.altLeft,
      PhysicalKeyboardKey.shiftLeft,
      PhysicalKeyboardKey.tab,
    ]),
    threeFingerRight: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.altLeft,
      PhysicalKeyboardKey.tab,
    ]),
    fourFingerUp: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.tab,
    ]),
    fourFingerDown: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.keyD,
    ]),
    fourFingerLeft: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.arrowRight,
    ]),
    fourFingerRight: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.arrowLeft,
    ]),
    rightEdgeSwipe: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.keyN,
    ]),
    fourFingerTap: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.keyN,
    ]),
  );

  /// The gestures of macOS, with Mission Control on Control.
  ///
  /// Up and down are Mission Control and App Exposé (Ctrl+Up and Ctrl+Down),
  /// and left and right move between spaces (Ctrl+Right and Ctrl+Left), so the
  /// content follows the fingers. A pinch zooms with Cmd+Equal and Cmd+Minus.
  /// Four fingers that move together open Spotlight (Cmd+Space), which also
  /// lists the apps, and moving them apart shows the desktop (F11).
  static const TouchpadBinding macos = TouchpadBinding(
    zoom: TouchpadZoom.actions(
      zoomIn: KeyboardAction.deviceKeyChord([
        PhysicalKeyboardKey.metaLeft,
        PhysicalKeyboardKey.equal,
      ]),
      zoomOut: KeyboardAction.deviceKeyChord([
        PhysicalKeyboardKey.metaLeft,
        PhysicalKeyboardKey.minus,
      ]),
    ),
    threeFingerUp: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.arrowUp,
    ]),
    threeFingerDown: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.arrowDown,
    ]),
    threeFingerLeft: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.arrowRight,
    ]),
    threeFingerRight: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.arrowLeft,
    ]),
    fourFingerUp: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.arrowUp,
    ]),
    fourFingerDown: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.arrowDown,
    ]),
    fourFingerLeft: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.arrowRight,
    ]),
    fourFingerRight: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.arrowLeft,
    ]),
    fourFingerPinch: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.space,
    ]),
    fourFingerSpread: KeyboardAction.deviceKey(PhysicalKeyboardKey.f11),
  );

  /// The gestures of GNOME.
  ///
  /// Up opens the overview (Meta), and left and right switch workspaces
  /// (Meta+PageDown and Meta+PageUp), so the workspace follows the fingers.
  static const TouchpadBinding gnome = TouchpadBinding(
    threeFingerUp: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.metaLeft,
    ]),
    threeFingerLeft: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.pageDown,
    ]),
    threeFingerRight: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.pageUp,
    ]),
    fourFingerUp: KeyboardAction.deviceKeyChord([PhysicalKeyboardKey.metaLeft]),
    fourFingerLeft: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.pageDown,
    ]),
    fourFingerRight: KeyboardAction.deviceKeyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.pageUp,
    ]),
  );

  /// What one finger does, or null.
  final TouchpadMotion? motion;

  /// How many times as fast as the sensor's own speed the pointer moves, or
  /// null.
  final double? speed;

  /// The mouse buttons of one, two and three finger taps, or null.
  final TouchpadTapButtons? tapButtons;

  /// What a pinch of two fingers does, or null.
  final TouchpadZoom? zoom;

  /// The action for every step two fingers turn clockwise, or null.
  ///
  /// `TouchpadSensor.rotationStep` is the size of a step.
  final KeyboardAction? rotateClockwise;

  /// The action for every step two fingers turn the other way, or null.
  final KeyboardAction? rotateCounterclockwise;

  /// The action of a double tap with one finger, or null.
  ///
  /// It delays the click of a one-finger tap, which has to wait whether a
  /// second tap follows; a held second touch still drags when tap-and-drag
  /// is on. Null still reports the double tap as a gesture, with both taps
  /// clicking.
  final KeyboardAction? oneFingerDoubleTap;

  /// The action of a double tap with two fingers, or null.
  ///
  /// It delays the click of a two-finger tap, which has to wait whether a
  /// second tap follows.
  final KeyboardAction? twoFingerDoubleTap;

  /// The action of a two-finger swipe left, or null to scroll sideways.
  ///
  /// With it or [twoFingerRight] set, two fingers no longer scroll sideways.
  /// No preset sets them, since a page that scrolls sideways would be left by
  /// accident.
  final KeyboardAction? twoFingerLeft;

  /// The action of a two-finger swipe right, or null to scroll sideways.
  final KeyboardAction? twoFingerRight;

  /// The action of two fingers that swipe in from the right edge, or null.
  final KeyboardAction? rightEdgeSwipe;

  /// The action of a three-finger swipe up, or null.
  final KeyboardAction? threeFingerUp;

  /// The action of a three-finger swipe down, or null.
  final KeyboardAction? threeFingerDown;

  /// The action of a three-finger swipe left, or null.
  final KeyboardAction? threeFingerLeft;

  /// The action of a three-finger swipe right, or null.
  final KeyboardAction? threeFingerRight;

  /// The action of a four-finger swipe up, or null.
  final KeyboardAction? fourFingerUp;

  /// The action of a four-finger swipe down, or null.
  final KeyboardAction? fourFingerDown;

  /// The action of a four-finger swipe left, or null.
  final KeyboardAction? fourFingerLeft;

  /// The action of a four-finger swipe right, or null.
  final KeyboardAction? fourFingerRight;

  /// The action of four or more fingers that move together, or null.
  final KeyboardAction? fourFingerPinch;

  /// The action of four or more fingers that move apart, or null.
  final KeyboardAction? fourFingerSpread;

  /// The action of a tap with four fingers, or null.
  final KeyboardAction? fourFingerTap;

  @override
  Iterable<KeyboardAction> get actions => [
    if (zoom case ActionsTouchpadZoom(:final zoomIn, :final zoomOut)) ...[
      zoomIn,
      zoomOut,
    ],
    ?rotateClockwise,
    ?rotateCounterclockwise,
    ?oneFingerDoubleTap,
    ?twoFingerDoubleTap,
    ?twoFingerLeft,
    ?twoFingerRight,
    ?rightEdgeSwipe,
    ?threeFingerUp,
    ?threeFingerDown,
    ?threeFingerLeft,
    ?threeFingerRight,
    ?fourFingerUp,
    ?fourFingerDown,
    ?fourFingerLeft,
    ?fourFingerRight,
    ?fourFingerPinch,
    ?fourFingerSpread,
    ?fourFingerTap,
  ];

  @override
  void validate() {
    zoom?.validate();
    final speed = this.speed;
    if (speed != null) _validateSpeed(speed, 'TouchpadBinding.speed');
  }

  @override
  TouchpadBinding over(SensorBinding lower) => lower is! TouchpadBinding
      ? this
      : TouchpadBinding(
          motion: motion ?? lower.motion,
          speed: speed ?? lower.speed,
          tapButtons: tapButtons ?? lower.tapButtons,
          zoom: zoom ?? lower.zoom,
          rotateClockwise: rotateClockwise ?? lower.rotateClockwise,
          rotateCounterclockwise:
              rotateCounterclockwise ?? lower.rotateCounterclockwise,
          oneFingerDoubleTap: oneFingerDoubleTap ?? lower.oneFingerDoubleTap,
          twoFingerDoubleTap: twoFingerDoubleTap ?? lower.twoFingerDoubleTap,
          twoFingerLeft: twoFingerLeft ?? lower.twoFingerLeft,
          twoFingerRight: twoFingerRight ?? lower.twoFingerRight,
          rightEdgeSwipe: rightEdgeSwipe ?? lower.rightEdgeSwipe,
          threeFingerUp: threeFingerUp ?? lower.threeFingerUp,
          threeFingerDown: threeFingerDown ?? lower.threeFingerDown,
          threeFingerLeft: threeFingerLeft ?? lower.threeFingerLeft,
          threeFingerRight: threeFingerRight ?? lower.threeFingerRight,
          fourFingerUp: fourFingerUp ?? lower.fourFingerUp,
          fourFingerDown: fourFingerDown ?? lower.fourFingerDown,
          fourFingerLeft: fourFingerLeft ?? lower.fourFingerLeft,
          fourFingerRight: fourFingerRight ?? lower.fourFingerRight,
          fourFingerPinch: fourFingerPinch ?? lower.fourFingerPinch,
          fourFingerSpread: fourFingerSpread ?? lower.fourFingerSpread,
          fourFingerTap: fourFingerTap ?? lower.fourFingerTap,
        );

  List<Object?> get _parts => [
    motion,
    speed,
    tapButtons,
    zoom,
    rotateClockwise,
    rotateCounterclockwise,
    oneFingerDoubleTap,
    twoFingerDoubleTap,
    twoFingerLeft,
    twoFingerRight,
    rightEdgeSwipe,
    threeFingerUp,
    threeFingerDown,
    threeFingerLeft,
    threeFingerRight,
    fourFingerUp,
    fourFingerDown,
    fourFingerLeft,
    fourFingerRight,
    fourFingerPinch,
    fourFingerSpread,
    fourFingerTap,
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TouchpadBinding && listEquals(other._parts, _parts);

  @override
  int get hashCode => Object.hashAll(_parts);

  @override
  String toString() {
    final parts = {
      'motion': motion,
      'speed': speed,
      'tapButtons': tapButtons,
      'zoom': zoom,
      'rotateClockwise': rotateClockwise,
      'rotateCounterclockwise': rotateCounterclockwise,
      'oneFingerDoubleTap': oneFingerDoubleTap,
      'twoFingerDoubleTap': twoFingerDoubleTap,
      'twoFingerLeft': twoFingerLeft,
      'twoFingerRight': twoFingerRight,
      'rightEdgeSwipe': rightEdgeSwipe,
      'threeFingerUp': threeFingerUp,
      'threeFingerDown': threeFingerDown,
      'threeFingerLeft': threeFingerLeft,
      'threeFingerRight': threeFingerRight,
      'fourFingerUp': fourFingerUp,
      'fourFingerDown': fourFingerDown,
      'fourFingerLeft': fourFingerLeft,
      'fourFingerRight': fourFingerRight,
      'fourFingerPinch': fourFingerPinch,
      'fourFingerSpread': fourFingerSpread,
      'fourFingerTap': fourFingerTap,
    }..removeWhere((_, value) => value == null);
    return 'TouchpadBinding(${parts.entries.map((part) => '${part.key}: '
        '${part.value}').join(', ')})';
  }
}
