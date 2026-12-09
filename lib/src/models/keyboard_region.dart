import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/painting.dart' show Axis;
import 'package:flutter/services.dart' show PhysicalKeyboardKey;

import '../devices/emulated_gamepad.dart';
import '../devices/emulated_mouse.dart';
import '../devices/engines/hat_switch_composer.dart';
import '../devices/engines/pointer_acceleration.dart';
import '../devices/engines/pointing_stick_transfer.dart';
import '../devices/engines/stick_response.dart';
import '../devices/engines/trigger_threshold.dart';
import '../devices/engines/wheel_detents.dart';
import 'keyboard_action.dart';
import 'radial_menu_item.dart';
import 'touchpad_gestures.dart';

/// What happens to a touch that is already on a region when its layer changes.
///
/// The held region's own setting decides, so a region that wants the new layer
/// to take over declares [handOver] itself.
enum RegionLayerChange {
  /// The touch keeps the engine and binding it started with until its last
  /// finger lifts, also when the region slot is gone from the new layout.
  keepUntilLift,

  /// The old engine ends cleanly and the new layer's binding takes the held
  /// fingers at once.
  handOver,
}

/// Behaviour bound to a region slot of a layer.
///
/// A layer maps region ids to regions with `KeyboardLayer.regions`. A region
/// slot without a binding is inert: it draws nothing and takes no touches.
/// [KeyboardRegion.transparent] falls through to the same region id of the
/// next lower active layer.
///
/// The hierarchy is sealed, so a host switch over a region's kind can cover
/// every kind there is, and new kinds such as a joystick are added as new
/// subtypes.
@immutable
sealed class KeyboardRegion {
  /// Creates a region with an optional spoken [semanticLabel].
  const KeyboardRegion({
    this.semanticLabel,
    this.layerChange = RegionLayerChange.keepUntilLift,
  });

  /// A region that falls through to the same region id of the next lower
  /// active layer.
  ///
  /// It is the region counterpart of `KeyBinding.transparent`. A slot whose
  /// lower layers have no binding stays inert.
  const factory KeyboardRegion.transparent({String? semanticLabel}) =
      TransparentRegion;

  /// The spoken label of the region, or null to use the kind's default.
  final String? semanticLabel;

  /// What a held touch on this region does when its layer changes.
  final RegionLayerChange layerChange;

  /// The spoken label used when [semanticLabel] is null.
  String get defaultSemanticLabel;

  /// Checks the region's own options, as a keymap does when it validates.
  ///
  /// Throws an [ArgumentError] when an option is out of range. The default
  /// checks nothing, since most kinds have no options.
  void validate() {}
}

/// A region that falls through to the binding of a lower layer.
///
/// It is never shown or touched itself: the controller resolves it to the
/// binding of the same region id in the next lower active layer, if there is
/// one.
final class TransparentRegion extends KeyboardRegion {
  /// Creates a transparent region.
  const TransparentRegion({super.semanticLabel, super.layerChange});

  @override
  String get defaultSemanticLabel => 'Transparent';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TransparentRegion &&
          other.semanticLabel == semanticLabel &&
          other.layerChange == layerChange;

  @override
  int get hashCode =>
      Object.hash(TransparentRegion, semanticLabel, layerChange);

  @override
  String toString() =>
      'TransparentRegion(layerChange: $layerChange'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'})';
}

/// A touchpad that drives the emulated mouse or touchpad.
///
/// It is the HID "Touch Pad" usage: [mode] decides what a touch does. Mouse
/// mode moves the pointer, taps buttons and scrolls; scroll mode only scrolls;
/// multi-touch mode feeds the emulated touchpad's digitizer contacts.
///
/// Mouse and scroll mode need a mouse in the controller's `EmulatedDevices`,
/// and multi-touch mode needs a touchpad; a keymap validates that.
final class TouchpadRegion extends KeyboardRegion {
  /// Creates a touchpad region.
  ///
  /// [semanticLabel] overrides the default spoken label, "Touchpad".
  /// [layerChange] decides what a held touch does when its layer changes.
  const TouchpadRegion({
    this.mode = const TouchpadMode.mouse(),
    super.semanticLabel,
    super.layerChange,
  });

  /// What a touch does.
  final TouchpadMode mode;

  @override
  String get defaultSemanticLabel => 'Touchpad';

  @override
  void validate() => mode.validate();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TouchpadRegion &&
          other.mode == mode &&
          other.semanticLabel == semanticLabel &&
          other.layerChange == layerChange;

  @override
  int get hashCode =>
      Object.hash(TouchpadRegion, mode, semanticLabel, layerChange);

  @override
  String toString() =>
      'TouchpadRegion(mode: $mode, layerChange: $layerChange'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'})';
}

/// What a touch on a [TouchpadRegion] does.
///
/// It is sealed, so an engine covers every kind, and new kinds add a subtype.
@immutable
sealed class TouchpadMode {
  /// Creates a touchpad mode.
  const TouchpadMode();

  /// Acts as a pointer: moves the mouse, taps buttons and scrolls.
  ///
  /// [sensitivity] multiplies finger travel before the mouse moves.
  /// [acceleration] adds a speed-dependent gain on top, off by default
  /// because the host accelerates a real pointer already. [tapButtons] picks
  /// the button of a one, two or three finger tap, [tapTimeout] and [tapSlop]
  /// decide what still counts as a tap, and [landingGrace] is how long fingers
  /// may land apart and still count as one touch. [enableTapAndDrag] turns a
  /// quick second touch into a drag and [enableDragLock] keeps its button
  /// held after the finger lifts. [scrolling] configures two-finger
  /// scrolling, [edgeScrolling] optional one-finger edge scrolling, [swipes]
  /// the three and four finger shortcuts, and [clickpadZone] the soft zone
  /// where a click is a right click. [gestures] decides what a pinch, a turn
  /// and the other gestures do, and [enableThreeFingerDrag] drags with three
  /// fingers instead of swiping.
  const factory TouchpadMode.mouse({
    double sensitivity,
    PointerAcceleration? acceleration,
    TouchpadTapButtons tapButtons,
    Duration tapTimeout,
    double tapSlop,
    Duration landingGrace,
    bool enableTapAndDrag,
    bool enableDragLock,
    TouchpadScrolling scrolling,
    EdgeScrolling? edgeScrolling,
    SwipeShortcuts swipes,
    ClickpadZone? clickpadZone,
    TouchpadGestures gestures,
    bool enableThreeFingerDrag,
  }) = MouseTouchpadMode;

  /// Scrolls with any finger count and never moves the pointer.
  ///
  /// [scrolling] configures the scroll and [tapButtons] the optional taps.
  const factory TouchpadMode.scroll({
    TouchpadScrolling scrolling,
    TouchpadTapButtons tapButtons,
  }) = ScrollTouchpadMode;

  /// Feeds every finger to the emulated touchpad as digitizer contacts.
  const factory TouchpadMode.multiTouch() = MultiTouchTouchpadMode;

  /// Checks the mode's own options.
  ///
  /// Throws an [ArgumentError] when an option is out of range. A keymap
  /// validates every region it binds.
  void validate() {}

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TouchpadMode && other.runtimeType == runtimeType);

  @override
  int get hashCode => runtimeType.hashCode;
}

/// A [TouchpadMode] that acts as a pointer, with taps and scrolling.
final class MouseTouchpadMode extends TouchpadMode {
  /// Creates a mouse touchpad mode.
  const MouseTouchpadMode({
    this.sensitivity = 1,
    this.acceleration,
    this.tapButtons = TouchpadTapButtons.standard,
    this.tapTimeout = const Duration(milliseconds: 180),
    this.tapSlop = kTouchSlop,
    this.landingGrace = const Duration(milliseconds: 35),
    this.enableTapAndDrag = false,
    this.enableDragLock = false,
    this.scrolling = const TouchpadScrolling(),
    this.edgeScrolling,
    this.swipes = SwipeShortcuts.none,
    this.clickpadZone,
    this.gestures = const TouchpadGestures(),
    this.enableThreeFingerDrag = false,
  });

  /// The multiplier of finger travel before the mouse moves.
  final double sensitivity;

  /// The optional speed-dependent gain, or null for none.
  final PointerAcceleration? acceleration;

  /// The buttons of one, two and three finger taps.
  final TouchpadTapButtons tapButtons;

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

  /// The two-finger scroll settings.
  final TouchpadScrolling scrolling;

  /// The optional one-finger edge scrolling, or null for none.
  final EdgeScrolling? edgeScrolling;

  /// The three and four finger shortcuts.
  final SwipeShortcuts swipes;

  /// The optional soft zone where a click is a right click.
  final ClickpadZone? clickpadZone;

  /// What a pinch, a turn and the gestures of four fingers do.
  final TouchpadGestures gestures;

  /// Whether three fingers move the pointer with the left button held.
  ///
  /// It takes the place of the three-finger swipes. Four fingers still swipe.
  final bool enableThreeFingerDrag;

  @override
  void validate() {
    if (!(sensitivity > 0) || !sensitivity.isFinite) {
      throw ArgumentError.value(
        sensitivity,
        'MouseTouchpadMode.sensitivity',
        'must be finite and greater than 0',
      );
    }
    acceleration?.validate();
    if (tapTimeout < Duration.zero) {
      throw ArgumentError.value(
        tapTimeout,
        'MouseTouchpadMode.tapTimeout',
        'must not be negative',
      );
    }
    if (tapSlop < 0 || !tapSlop.isFinite) {
      throw ArgumentError.value(
        tapSlop,
        'MouseTouchpadMode.tapSlop',
        'must be finite and not negative',
      );
    }
    if (landingGrace < Duration.zero) {
      throw ArgumentError.value(
        landingGrace,
        'MouseTouchpadMode.landingGrace',
        'must not be negative',
      );
    }
    scrolling.validate();
    edgeScrolling?.validate();
    clickpadZone?.validate();
    gestures.validate();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MouseTouchpadMode &&
          other.sensitivity == sensitivity &&
          other.acceleration == acceleration &&
          other.tapButtons == tapButtons &&
          other.tapTimeout == tapTimeout &&
          other.tapSlop == tapSlop &&
          other.landingGrace == landingGrace &&
          other.enableTapAndDrag == enableTapAndDrag &&
          other.enableDragLock == enableDragLock &&
          other.scrolling == scrolling &&
          other.edgeScrolling == edgeScrolling &&
          other.swipes == swipes &&
          other.clickpadZone == clickpadZone &&
          other.gestures == gestures &&
          other.enableThreeFingerDrag == enableThreeFingerDrag;

  @override
  int get hashCode => Object.hash(
    sensitivity,
    acceleration,
    tapButtons,
    tapTimeout,
    tapSlop,
    landingGrace,
    enableTapAndDrag,
    enableDragLock,
    scrolling,
    edgeScrolling,
    swipes,
    clickpadZone,
    gestures,
    enableThreeFingerDrag,
  );

  @override
  String toString() =>
      'TouchpadMode.mouse(sensitivity: $sensitivity, '
      'acceleration: $acceleration, tapButtons: $tapButtons, '
      'tapTimeout: $tapTimeout, tapSlop: $tapSlop, '
      'landingGrace: $landingGrace, '
      'enableTapAndDrag: $enableTapAndDrag, '
      'enableDragLock: $enableDragLock, scrolling: $scrolling, '
      'edgeScrolling: $edgeScrolling, swipes: $swipes, '
      'clickpadZone: $clickpadZone, gestures: $gestures, '
      'enableThreeFingerDrag: $enableThreeFingerDrag)';
}

/// A [TouchpadMode] that scrolls with any finger count.
final class ScrollTouchpadMode extends TouchpadMode {
  /// Creates a scroll touchpad mode.
  const ScrollTouchpadMode({
    this.scrolling = const TouchpadScrolling(),
    this.tapButtons = TouchpadTapButtons.none,
  });

  /// The scroll settings.
  final TouchpadScrolling scrolling;

  /// The buttons of one, two and three finger taps.
  final TouchpadTapButtons tapButtons;

  @override
  void validate() => scrolling.validate();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScrollTouchpadMode &&
          other.scrolling == scrolling &&
          other.tapButtons == tapButtons;

  @override
  int get hashCode => Object.hash(scrolling, tapButtons);

  @override
  String toString() =>
      'TouchpadMode.scroll(scrolling: $scrolling, tapButtons: $tapButtons)';
}

/// A [TouchpadMode] that feeds the emulated touchpad's contacts.
final class MultiTouchTouchpadMode extends TouchpadMode {
  /// Creates a multi-touch touchpad mode.
  const MultiTouchTouchpadMode();

  @override
  String toString() => 'TouchpadMode.multiTouch()';
}

/// A speed-dependent pointer gain.
///
/// It is off by default: a host already accelerates a real pointer. When it is
/// on, the gain stays 1 up to [threshold] and then rises linearly to [maxGain]
/// at twice the threshold.
@immutable
class PointerAcceleration {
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
@immutable
class TouchpadTapButtons {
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
/// It is shared by mouse mode's two-finger scroll and scroll mode.
@immutable
class TouchpadScrolling {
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
@immutable
class EdgeScrolling {
  /// Creates edge scrolling with strips of [width] of the region.
  ///
  /// A finger that lands in the right strip scrolls vertically and one in the
  /// bottom strip horizontally, when the mouse has a horizontal wheel.
  /// [width] is a fraction of the region, greater than 0 and at most 1.
  const EdgeScrolling({this.width = 0.1});

  /// The width of the strips as a fraction of the region.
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
@immutable
class ClickpadZone {
  /// Creates a zone of [width] and [height] fractions of the region.
  ///
  /// Both are greater than 0 and at most 1, anchored to the bottom-right
  /// corner.
  const ClickpadZone({this.width = 0.5, this.height = 0.2});

  /// The width of the zone as a fraction of the region.
  final double width;

  /// The height of the zone as a fraction of the region.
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

/// The actions of two, three and four finger swipes.
///
/// A swipe fires once per gesture when the mean travel of the fingers passes a
/// threshold along a dominant axis. "Left" means the fingers moved left.
/// Unbound directions do nothing.
@immutable
class SwipeShortcuts {
  /// Creates swipe shortcuts, all unbound by default.
  const SwipeShortcuts({
    this.twoFingerLeft,
    this.twoFingerRight,
    this.threeFingerUp,
    this.threeFingerDown,
    this.threeFingerLeft,
    this.threeFingerRight,
    this.fourFingerUp,
    this.fourFingerDown,
    this.fourFingerLeft,
    this.fourFingerRight,
  });

  /// No swipe does anything.
  static const SwipeShortcuts none = SwipeShortcuts();

  /// Windows shortcuts.
  ///
  /// Three fingers up opens Task View (Meta+Tab), down shows the desktop
  /// (Meta+D), and left and right switch apps (Alt+Shift+Tab and Alt+Tab).
  /// Four fingers do the same up and down, and switch virtual desktops left
  /// and right (Ctrl+Meta+Right and Ctrl+Meta+Left), so the desktop follows the
  /// fingers.
  static const SwipeShortcuts windows = SwipeShortcuts(
    threeFingerUp: KeyboardAction.keyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.tab,
    ]),
    threeFingerDown: KeyboardAction.keyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.keyD,
    ]),
    threeFingerLeft: KeyboardAction.keyChord([
      PhysicalKeyboardKey.altLeft,
      PhysicalKeyboardKey.shiftLeft,
      PhysicalKeyboardKey.tab,
    ]),
    threeFingerRight: KeyboardAction.keyChord([
      PhysicalKeyboardKey.altLeft,
      PhysicalKeyboardKey.tab,
    ]),
    fourFingerUp: KeyboardAction.keyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.tab,
    ]),
    fourFingerDown: KeyboardAction.keyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.keyD,
    ]),
    fourFingerLeft: KeyboardAction.keyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.arrowRight,
    ]),
    fourFingerRight: KeyboardAction.keyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.arrowLeft,
    ]),
  );

  /// macOS shortcuts, with Mission Control on Control.
  ///
  /// Up and down are Mission Control and App Exposé (Ctrl+Up and Ctrl+Down),
  /// and left and right move between spaces (Ctrl+Right and Ctrl+Left), so the
  /// content follows the fingers.
  static const SwipeShortcuts macos = SwipeShortcuts(
    threeFingerUp: KeyboardAction.keyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.arrowUp,
    ]),
    threeFingerDown: KeyboardAction.keyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.arrowDown,
    ]),
    threeFingerLeft: KeyboardAction.keyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.arrowRight,
    ]),
    threeFingerRight: KeyboardAction.keyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.arrowLeft,
    ]),
    fourFingerUp: KeyboardAction.keyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.arrowUp,
    ]),
    fourFingerDown: KeyboardAction.keyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.arrowDown,
    ]),
    fourFingerLeft: KeyboardAction.keyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.arrowRight,
    ]),
    fourFingerRight: KeyboardAction.keyChord([
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.arrowLeft,
    ]),
  );

  /// GNOME shortcuts.
  ///
  /// Up opens the overview (Meta), left and right switch workspaces
  /// (Meta+PageDown and Meta+PageUp, so the workspace follows the fingers),
  /// and down is unbound.
  static const SwipeShortcuts gnome = SwipeShortcuts(
    threeFingerUp: KeyboardAction.keyChord([PhysicalKeyboardKey.metaLeft]),
    threeFingerLeft: KeyboardAction.keyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.pageDown,
    ]),
    threeFingerRight: KeyboardAction.keyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.pageUp,
    ]),
    fourFingerUp: KeyboardAction.keyChord([PhysicalKeyboardKey.metaLeft]),
    fourFingerLeft: KeyboardAction.keyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.pageDown,
    ]),
    fourFingerRight: KeyboardAction.keyChord([
      PhysicalKeyboardKey.metaLeft,
      PhysicalKeyboardKey.pageUp,
    ]),
  );

  /// The action of a two-finger swipe left, or null to scroll sideways.
  ///
  /// With it or [twoFingerRight] set, two fingers no longer scroll sideways.
  /// No preset sets them, since a page that scrolls sideways would be left by
  /// accident.
  final KeyboardAction? twoFingerLeft;

  /// The action of a two-finger swipe right, or null to scroll sideways.
  final KeyboardAction? twoFingerRight;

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

  /// Every bound action, for validation.
  List<KeyboardAction> get actions => [
    ?twoFingerLeft,
    ?twoFingerRight,
    ?threeFingerUp,
    ?threeFingerDown,
    ?threeFingerLeft,
    ?threeFingerRight,
    ?fourFingerUp,
    ?fourFingerDown,
    ?fourFingerLeft,
    ?fourFingerRight,
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SwipeShortcuts &&
          other.twoFingerLeft == twoFingerLeft &&
          other.twoFingerRight == twoFingerRight &&
          other.threeFingerUp == threeFingerUp &&
          other.threeFingerDown == threeFingerDown &&
          other.threeFingerLeft == threeFingerLeft &&
          other.threeFingerRight == threeFingerRight &&
          other.fourFingerUp == fourFingerUp &&
          other.fourFingerDown == fourFingerDown &&
          other.fourFingerLeft == fourFingerLeft &&
          other.fourFingerRight == fourFingerRight;

  @override
  int get hashCode => Object.hash(
    twoFingerLeft,
    twoFingerRight,
    threeFingerUp,
    threeFingerDown,
    threeFingerLeft,
    threeFingerRight,
    fourFingerUp,
    fourFingerDown,
    fourFingerLeft,
    fourFingerRight,
  );

  @override
  String toString() =>
      'SwipeShortcuts(twoFingerLeft: $twoFingerLeft, '
      'twoFingerRight: $twoFingerRight, threeFingerUp: $threeFingerUp, '
      'threeFingerDown: $threeFingerDown, '
      'threeFingerLeft: $threeFingerLeft, '
      'threeFingerRight: $threeFingerRight, '
      'fourFingerUp: $fourFingerUp, fourFingerDown: $fourFingerDown, '
      'fourFingerLeft: $fourFingerLeft, fourFingerRight: $fourFingerRight)';
}

/// Where a stick takes its centre.
enum StickOrigin {
  /// The centre of the region.
  fixed,

  /// The point where the finger went down.
  floating,
}

/// How an arrow output repeats while it is held.
enum ArrowRepeat {
  /// Holds the arrow keys down in emulated-device output and lets the host
  /// repeat them. In text output it repeats them itself.
  hold,

  /// Taps and repeats through the controller instead of holding the keys.
  ///
  /// In text output it repeats like the D-pad always has.
  pulsed,
}

/// What a stick output moves.
///
/// It is sealed, so a region engine covers every kind, and new kinds add a
/// subtype.
@immutable
sealed class StickOutput {
  /// Creates a stick output.
  const StickOutput();

  /// The left stick of the gamepad.
  const factory StickOutput.leftStick() = LeftStickOutput;

  /// The right stick of the gamepad.
  const factory StickOutput.rightStick() = RightStickOutput;

  /// Auxiliary axes, one per direction. A null axis is left alone.
  ///
  /// A value follows its axis's configured range around the resting value: a
  /// centred stick gives the resting value, and a unipolar axis uses its
  /// minimum for the negative half.
  const factory StickOutput.axes({AuxiliaryAxis? x, AuxiliaryAxis? y}) =
      AxesStickOutput;

  /// The gamepad hat, fed as D-pad cardinals.
  ///
  /// [directions] is 4 or 8; an 8-way diagonal holds two cardinals.
  const factory StickOutput.hat({int directions}) = HatStickOutput;

  /// The arrow keys.
  ///
  /// [directions] is 4 or 8; an 8-way diagonal holds two arrows.
  const factory StickOutput.arrows({int directions, ArrowRepeat repeat}) =
      ArrowsStickOutput;

  /// Checks the output's own options.
  void validate() {}

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StickOutput && other.runtimeType == runtimeType);

  @override
  int get hashCode => runtimeType.hashCode;
}

/// A stick output that moves the left gamepad stick.
final class LeftStickOutput extends StickOutput {
  /// Creates the left-stick output.
  const LeftStickOutput();
}

/// A stick output that moves the right gamepad stick.
final class RightStickOutput extends StickOutput {
  /// Creates the right-stick output.
  const RightStickOutput();
}

/// A stick output that moves auxiliary axes.
final class AxesStickOutput extends StickOutput {
  /// Creates an auxiliary-axis output.
  const AxesStickOutput({this.x, this.y});

  /// The axis that takes the horizontal value, or null.
  final AuxiliaryAxis? x;

  /// The axis that takes the vertical value, or null.
  final AuxiliaryAxis? y;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AxesStickOutput && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(AxesStickOutput, x, y);

  @override
  String toString() => 'StickOutput.axes(x: $x, y: $y)';
}

/// A stick output that feeds the gamepad hat.
final class HatStickOutput extends StickOutput {
  /// Creates a hat output.
  const HatStickOutput({this.directions = 8});

  /// The number of sectors: 4 or 8.
  final int directions;

  @override
  void validate() => DPadSectors(directions: directions).validate();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HatStickOutput && other.directions == directions;

  @override
  int get hashCode => Object.hash(HatStickOutput, directions);

  @override
  String toString() => 'StickOutput.hat(directions: $directions)';
}

/// A stick output that holds or types the arrow keys.
final class ArrowsStickOutput extends StickOutput {
  /// Creates an arrows output.
  const ArrowsStickOutput({
    this.directions = 8,
    this.repeat = ArrowRepeat.hold,
  });

  /// The number of sectors: 4 or 8.
  final int directions;

  /// How the arrows repeat while held.
  final ArrowRepeat repeat;

  @override
  void validate() => DPadSectors(directions: directions).validate();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ArrowsStickOutput &&
          other.directions == directions &&
          other.repeat == repeat;

  @override
  int get hashCode => Object.hash(ArrowsStickOutput, directions, repeat);

  @override
  String toString() =>
      'StickOutput.arrows(directions: $directions, repeat: $repeat)';
}

/// A region that reports a shaped stick vector, like a joystick.
///
/// The vector points from the region's centre, or from the finger's down point
/// when [origin] is [StickOrigin.floating], to the finger. It is normalised so
/// that the edge of the region's inscribed circle is length 1, and it is
/// clamped to that length. [response] shapes it, including its dead zone.
///
/// [output] decides what the vector drives: a gamepad stick or auxiliary
/// axis, the hat, or the arrow keys.
final class JoystickRegion extends KeyboardRegion {
  /// Creates a joystick region.
  ///
  /// [isSelfCentering] false keeps the value where the finger left it, which
  /// suits a throttle. [semanticLabel] overrides the default spoken label,
  /// "Joystick".
  const JoystickRegion({
    this.output = const StickOutput.leftStick(),
    this.response = const StickResponse(),
    this.origin = StickOrigin.fixed,
    this.isSelfCentering = true,
    this.label,
    super.semanticLabel,
    super.layerChange,
  });

  /// What the vector drives.
  final StickOutput output;

  /// The shaping of the vector, including its dead zone.
  final StickResponse response;

  /// Where the stick takes its centre.
  final StickOrigin origin;

  /// Whether the value returns to zero when the finger lifts.
  final bool isSelfCentering;

  /// A short text on the thumb cap, such as `L`, or null for none.
  ///
  /// Screen readers speak [semanticLabel] instead.
  final String? label;

  @override
  String get defaultSemanticLabel => 'Joystick';

  @override
  void validate() {
    response.validate();
    output.validate();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is JoystickRegion &&
          other.output == output &&
          other.response == response &&
          other.origin == origin &&
          other.isSelfCentering == isSelfCentering &&
          other.label == label &&
          other.semanticLabel == semanticLabel &&
          other.layerChange == layerChange;

  @override
  int get hashCode => Object.hash(
    JoystickRegion,
    output,
    response,
    origin,
    isSelfCentering,
    label,
    semanticLabel,
    layerChange,
  );

  @override
  String toString() =>
      'JoystickRegion(output: $output, response: $response, origin: $origin, '
      'isSelfCentering: $isSelfCentering, layerChange: $layerChange'
      '${label == null ? '' : ', label: $label'}'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'})';
}

/// A small stick that drives the mouse or types arrows while held, like a
/// ThinkPad's pointing stick.
///
/// It is meant to sit between keys on a `CanvasNode`. What it does is decided
/// by [output]: it moves the pointer with a TrackPoint-like transfer curve, or
/// it repeats the arrow keys. In arrows output the keyboard dims while a finger
/// holds it and a round arrow pad is drawn around the finger's down position;
/// the pad never takes touches. Mouse output draws neither.
///
/// The force is the finger's displacement from its down position, in unscaled
/// logical pixels, so the same finger travel behaves the same at any keyboard
/// width. Pressure is never used.
final class PointingStickRegion extends KeyboardRegion {
  /// Creates a pointing stick region.
  ///
  /// [output] defaults to the arrow output, so a keymap without devices keeps
  /// working. [semanticLabel] overrides the default spoken label, "Pointing
  /// stick".
  const PointingStickRegion({
    this.output = const PointingStickOutput.arrows(),
    super.semanticLabel,
    super.layerChange,
  });

  /// What the stick drives.
  final PointingStickOutput output;

  @override
  String get defaultSemanticLabel => 'Pointing stick';

  @override
  void validate() => output.validate();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PointingStickRegion &&
          other.output == output &&
          other.semanticLabel == semanticLabel &&
          other.layerChange == layerChange;

  @override
  int get hashCode =>
      Object.hash(PointingStickRegion, output, semanticLabel, layerChange);

  @override
  String toString() =>
      'PointingStickRegion(output: $output, layerChange: $layerChange'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'})';
}

/// What a [PointingStickRegion] drives.
///
/// It is sealed, so a region engine covers every kind, and new kinds add a
/// subtype.
@immutable
sealed class PointingStickOutput {
  /// Creates a pointing stick output.
  const PointingStickOutput();

  /// Moves the mouse pointer, scrolling while the middle button is held.
  ///
  /// [curve] maps the force to pointer speed. [negativeInertia] sharpens starts
  /// and stops, 0 disables it. [enablePressToSelect] turns a short tap without
  /// motion into a left click. [middleButton] decides whether the middle button
  /// scrolls on the device or is left to the host, and [scrollPixelsPerDetent]
  /// is the pointer travel of one wheel detent in that on-device mode.
  ///
  /// Mouse output needs an `EmulatedMouseConfig` in the controller's
  /// `EmulatedDevices`.
  const factory PointingStickOutput.mouse({
    PointingStickCurve curve,
    double negativeInertia,
    bool enablePressToSelect,
    MiddleButtonScrolling middleButton,
    double scrollPixelsPerDetent,
  }) = MousePointingStickOutput;

  /// Holds or types the arrow keys.
  ///
  /// [directions] is 4 or 8; an 8-way diagonal sends two arrows.
  /// [repeat] holds the arrow keys in device output or taps and repeats them;
  /// [deadZone] is the displacement where a direction starts, and the repeat
  /// speeds up from [slowInterval] at [slowDistance] to [fastInterval] at
  /// [fastDistance].
  const factory PointingStickOutput.arrows({
    int directions,
    ArrowRepeat repeat,
    double deadZone,
    Duration slowInterval,
    Duration fastInterval,
    double slowDistance,
    double fastDistance,
  }) = ArrowsPointingStickOutput;

  /// Checks the output's own options.
  ///
  /// Throws an [ArgumentError] when an option is out of range. A keymap
  /// validates every region it binds.
  void validate() {}

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PointingStickOutput && other.runtimeType == runtimeType);

  @override
  int get hashCode => runtimeType.hashCode;
}

/// What a middle-button press does on a pointing stick in mouse output.
enum MiddleButtonScrolling {
  /// The stick scrolls while the middle button is held, and a middle click
  /// without stick motion is sent on release.
  ///
  /// The button reaches the host only on release, so a click waits for the
  /// release, and a middle-button drag is not possible. The stick's motion
  /// becomes wheel and pan detents instead of pointer motion.
  onDevice,

  /// The middle button goes straight to the host, which may do its own
  /// on-button scrolling, as libinput and TPMiddle do.
  byHost,
}

/// A [PointingStickOutput] that moves the mouse pointer.
final class MousePointingStickOutput extends PointingStickOutput {
  /// Creates a mouse pointing stick output.
  const MousePointingStickOutput({
    this.curve = PointingStickCurve.standard,
    this.negativeInertia = 0,
    this.enablePressToSelect = false,
    this.middleButton = MiddleButtonScrolling.onDevice,
    this.scrollPixelsPerDetent = 40,
  });

  /// The force-to-speed curve.
  final PointingStickCurve curve;

  /// The strength of the negative-inertia effect, 0 for none.
  final double negativeInertia;

  /// Whether a short tap without motion clicks the left button.
  final bool enablePressToSelect;

  /// Whether the middle button scrolls on the device or on the host.
  final MiddleButtonScrolling middleButton;

  /// The pointer travel of one wheel detent, in logical pixels.
  final double scrollPixelsPerDetent;

  @override
  void validate() {
    curve.validate();
    NegativeInertiaFilter(factor: negativeInertia).validate();
    if (!(scrollPixelsPerDetent > 0) || !scrollPixelsPerDetent.isFinite) {
      throw ArgumentError.value(
        scrollPixelsPerDetent,
        'MousePointingStickOutput.scrollPixelsPerDetent',
        'must be finite and greater than 0',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MousePointingStickOutput &&
          other.curve == curve &&
          other.negativeInertia == negativeInertia &&
          other.enablePressToSelect == enablePressToSelect &&
          other.middleButton == middleButton &&
          other.scrollPixelsPerDetent == scrollPixelsPerDetent;

  @override
  int get hashCode => Object.hash(
    MousePointingStickOutput,
    curve,
    negativeInertia,
    enablePressToSelect,
    middleButton,
    scrollPixelsPerDetent,
  );

  @override
  String toString() =>
      'PointingStickOutput.mouse(curve: $curve, '
      'negativeInertia: $negativeInertia, '
      'enablePressToSelect: $enablePressToSelect, '
      'middleButton: $middleButton, '
      'scrollPixelsPerDetent: $scrollPixelsPerDetent)';
}

/// A [PointingStickOutput] that holds or types the arrow keys.
final class ArrowsPointingStickOutput extends PointingStickOutput {
  /// Creates an arrows pointing stick output.
  const ArrowsPointingStickOutput({
    this.directions = 4,
    this.repeat = ArrowRepeat.pulsed,
    this.deadZone = 4,
    this.slowInterval = const Duration(milliseconds: 350),
    this.fastInterval = const Duration(milliseconds: 40),
    this.slowDistance = 8,
    this.fastDistance = 60,
  });

  /// The number of sectors: 4 or 8.
  final int directions;

  /// How the arrows repeat while held.
  final ArrowRepeat repeat;

  /// The displacement where a direction starts, in logical pixels.
  final double deadZone;

  /// The gap between repeats just past the dead zone.
  final Duration slowInterval;

  /// The shortest gap between repeats, at [fastDistance] and beyond.
  final Duration fastInterval;

  /// The distance where repeats start speeding up.
  final double slowDistance;

  /// The distance where repeats reach [fastInterval].
  final double fastDistance;

  @override
  void validate() {
    DPadSectors(directions: directions).validate();
    if (!(deadZone >= 0) || !deadZone.isFinite) {
      throw ArgumentError.value(
        deadZone,
        'ArrowsPointingStickOutput.deadZone',
        'must be finite and not negative',
      );
    }
    if (slowInterval < Duration.zero) {
      throw ArgumentError.value(
        slowInterval,
        'ArrowsPointingStickOutput.slowInterval',
        'must not be negative',
      );
    }
    if (fastInterval < Duration.zero) {
      throw ArgumentError.value(
        fastInterval,
        'ArrowsPointingStickOutput.fastInterval',
        'must not be negative',
      );
    }
    if (!(slowDistance >= 0) || !slowDistance.isFinite) {
      throw ArgumentError.value(
        slowDistance,
        'ArrowsPointingStickOutput.slowDistance',
        'must be finite and not negative',
      );
    }
    if (!(fastDistance > slowDistance) || !fastDistance.isFinite) {
      throw ArgumentError.value(
        fastDistance,
        'ArrowsPointingStickOutput.fastDistance',
        'must be finite and greater than slowDistance',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ArrowsPointingStickOutput &&
          other.directions == directions &&
          other.repeat == repeat &&
          other.deadZone == deadZone &&
          other.slowInterval == slowInterval &&
          other.fastInterval == fastInterval &&
          other.slowDistance == slowDistance &&
          other.fastDistance == fastDistance;

  @override
  int get hashCode => Object.hash(
    ArrowsPointingStickOutput,
    directions,
    repeat,
    deadZone,
    slowInterval,
    fastInterval,
    slowDistance,
    fastDistance,
  );

  @override
  String toString() =>
      'PointingStickOutput.arrows(directions: $directions, repeat: $repeat, '
      'deadZone: $deadZone, slowInterval: $slowInterval, '
      'fastInterval: $fastInterval, slowDistance: $slowDistance, '
      'fastDistance: $fastDistance)';
}

/// What a D-pad output moves.
///
/// It is sealed, so a region engine covers every kind, and new kinds add a
/// subtype.
@immutable
sealed class DPadOutput {
  /// Creates a D-pad output.
  const DPadOutput();

  /// The gamepad hat, fed as D-pad cardinals.
  const factory DPadOutput.hat() = HatDPadOutput;

  /// The arrow keys.
  const factory DPadOutput.arrows({ArrowRepeat repeat}) = ArrowsDPadOutput;

  /// Checks the output's own options.
  void validate() {}

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DPadOutput && other.runtimeType == runtimeType);

  @override
  int get hashCode => runtimeType.hashCode;
}

/// A D-pad output that feeds the gamepad hat.
final class HatDPadOutput extends DPadOutput {
  /// Creates a hat output.
  const HatDPadOutput();
}

/// A D-pad output that holds or types the arrow keys.
final class ArrowsDPadOutput extends DPadOutput {
  /// Creates an arrows output.
  const ArrowsDPadOutput({this.repeat = ArrowRepeat.hold});

  /// How the arrows repeat while held.
  final ArrowRepeat repeat;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ArrowsDPadOutput && other.repeat == repeat;

  @override
  int get hashCode => Object.hash(ArrowsDPadOutput, repeat);

  @override
  String toString() => 'DPadOutput.arrows(repeat: $repeat)';
}

/// A region split into sectors, with an optional centre button.
///
/// Pressing a sector acts on its output: it holds or types its arrows, or
/// feeds the hat. Sliding into another sector switches at once, and sliding
/// into the centre stops. With [centerAction], releasing inside the centre
/// taps it once.
final class DPadRegion extends KeyboardRegion {
  /// Creates a D-pad region.
  ///
  /// [directions] is 4 or 8, so a diagonal holds two cardinals in 8-way mode.
  /// [diagonalAngle] is the full angular width of a diagonal sector in
  /// radians. [centerRadius] is the fraction of the inscribed radius that
  /// belongs to the centre button, from 0 to 1. [centerAction] is what that
  /// button does, such as [KeyboardAction.enter]; without it there is no
  /// centre button. [semanticLabel] overrides the default spoken label,
  /// "D-pad".
  const DPadRegion({
    this.directions = 4,
    this.diagonalAngle = math.pi / 6,
    this.output = const DPadOutput.arrows(),
    this.centerAction,
    this.centerRadius = 0.3,
    super.semanticLabel,
    super.layerChange,
  }) : assert(
         centerRadius >= 0 && centerRadius <= 1,
         'centerRadius must be between 0 and 1.',
       );

  /// The number of sectors: 4 or 8.
  final int directions;

  /// The full angular width of a diagonal sector, in radians.
  final double diagonalAngle;

  /// What the sectors drive.
  final DPadOutput output;

  /// What the centre button does, or null for no centre button.
  final KeyboardAction? centerAction;

  /// The fraction of the inscribed radius that belongs to the centre button.
  final double centerRadius;

  @override
  String get defaultSemanticLabel => 'D-pad';

  @override
  void validate() {
    DPadSectors(
      directions: directions,
      diagonalAngle: diagonalAngle,
    ).validate();
    output.validate();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DPadRegion &&
          other.directions == directions &&
          other.diagonalAngle == diagonalAngle &&
          other.output == output &&
          other.centerAction == centerAction &&
          other.centerRadius == centerRadius &&
          other.semanticLabel == semanticLabel &&
          other.layerChange == layerChange;

  @override
  int get hashCode => Object.hash(
    DPadRegion,
    directions,
    diagonalAngle,
    output,
    centerAction,
    centerRadius,
    semanticLabel,
    layerChange,
  );

  @override
  String toString() =>
      'DPadRegion(directions: $directions, diagonalAngle: $diagonalAngle, '
      'output: $output, centerAction: $centerAction, '
      'centerRadius: $centerRadius, layerChange: $layerChange'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'})';
}

/// What a trigger drives.
///
/// It is sealed, so a region engine covers every kind, and new kinds add a
/// subtype.
@immutable
sealed class TriggerTarget {
  /// Creates a trigger target.
  const TriggerTarget();

  /// The left trigger of the gamepad.
  const factory TriggerTarget.left() = LeftTriggerTarget;

  /// The right trigger of the gamepad.
  const factory TriggerTarget.right() = RightTriggerTarget;

  /// An auxiliary axis.
  ///
  /// The value runs from the axis's resting value to its maximum.
  const factory TriggerTarget.axis(AuxiliaryAxis axis) = AxisTriggerTarget;

  /// Checks the target's own options.
  void validate() {}

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TriggerTarget && other.runtimeType == runtimeType);

  @override
  int get hashCode => runtimeType.hashCode;
}

/// A trigger target that moves the left gamepad trigger.
final class LeftTriggerTarget extends TriggerTarget {
  /// Creates the left-trigger target.
  const LeftTriggerTarget();
}

/// A trigger target that moves the right gamepad trigger.
final class RightTriggerTarget extends TriggerTarget {
  /// Creates the right-trigger target.
  const RightTriggerTarget();
}

/// A trigger target that moves an auxiliary axis.
final class AxisTriggerTarget extends TriggerTarget {
  /// Creates an auxiliary-axis target.
  const AxisTriggerTarget(this.axis);

  /// The axis to move.
  final AuxiliaryAxis axis;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AxisTriggerTarget && other.axis == axis;

  @override
  int get hashCode => Object.hash(AxisTriggerTarget, axis);

  @override
  String toString() => 'TriggerTarget.axis($axis)';
}

/// A region whose value follows the finger along one axis, like a trigger.
///
/// The value runs from 0 to 1: bottom to top on a vertical region, left to
/// right on a horizontal one. It drives a gamepad trigger or an auxiliary
/// axis, and optionally presses a digital button with hysteresis.
final class TriggerRegion extends KeyboardRegion {
  /// Creates a trigger region.
  ///
  /// [axis] is the direction the finger travels. [digitalThreshold] presses
  /// [digitalButton] past it and releases it below it minus [hysteresis];
  /// without it there is no digital button. [usesPressure] takes the value
  /// from the contact's pressure instead of its position, but only when the
  /// device reports a real pressure range. [isSelfCentering] false keeps the
  /// value on lift, as a throttle does.
  const TriggerRegion({
    this.target = const TriggerTarget.left(),
    this.axis = Axis.vertical,
    this.digitalThreshold,
    this.hysteresis = 0.05,
    this.digitalButton,
    this.usesPressure = false,
    this.isSelfCentering = true,
    this.label,
    super.semanticLabel,
    super.layerChange,
  });

  /// What the value drives.
  final TriggerTarget target;

  /// The direction the finger travels.
  final Axis axis;

  /// The value where the digital button presses, or null for none.
  final double? digitalThreshold;

  /// How far below [digitalThreshold] the digital button releases.
  final double hysteresis;

  /// The button that the threshold presses, or null for none.
  final GamepadButton? digitalButton;

  /// Whether the value comes from pressure instead of position.
  final bool usesPressure;

  /// Whether the value returns to zero when the finger lifts.
  final bool isSelfCentering;

  /// A short text on the trigger, such as `LT`, or null for none.
  ///
  /// Screen readers speak [semanticLabel] instead.
  final String? label;

  @override
  String get defaultSemanticLabel => 'Trigger';

  @override
  void validate() {
    target.validate();
    final threshold = digitalThreshold;
    if (threshold != null) {
      TriggerThreshold(threshold: threshold, hysteresis: hysteresis).validate();
    } else if (digitalButton != null) {
      throw ArgumentError.value(
        digitalButton,
        'TriggerRegion.digitalButton',
        'needs a digitalThreshold',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TriggerRegion &&
          other.target == target &&
          other.axis == axis &&
          other.digitalThreshold == digitalThreshold &&
          other.hysteresis == hysteresis &&
          other.digitalButton == digitalButton &&
          other.usesPressure == usesPressure &&
          other.isSelfCentering == isSelfCentering &&
          other.label == label &&
          other.semanticLabel == semanticLabel &&
          other.layerChange == layerChange;

  @override
  int get hashCode => Object.hash(
    TriggerRegion,
    target,
    axis,
    digitalThreshold,
    hysteresis,
    digitalButton,
    usesPressure,
    isSelfCentering,
    label,
    semanticLabel,
    layerChange,
  );

  @override
  String toString() =>
      'TriggerRegion(target: $target, axis: $axis, '
      'digitalThreshold: $digitalThreshold, hysteresis: $hysteresis, '
      'digitalButton: $digitalButton, usesPressure: $usesPressure, '
      'isSelfCentering: $isSelfCentering, layerChange: $layerChange'
      '${label == null ? '' : ', label: $label'}'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'})';
}

/// What a wheel drives.
///
/// It is sealed, so a region engine covers every kind, and new kinds add a
/// subtype.
@immutable
sealed class WheelOutput {
  /// Creates a wheel output.
  const WheelOutput();

  /// The mouse wheel or pan, in detents.
  const factory WheelOutput.scroll() = ScrollWheelOutput;

  /// One action per whole detent.
  const factory WheelOutput.actions({
    required KeyboardAction increase,
    required KeyboardAction decrease,
  }) = ActionsWheelOutput;

  /// Checks the output's own options.
  void validate() {}

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WheelOutput && other.runtimeType == runtimeType);

  @override
  int get hashCode => runtimeType.hashCode;
}

/// A wheel output that scrolls the mouse wheel or pans.
final class ScrollWheelOutput extends WheelOutput {
  /// Creates a scroll output.
  const ScrollWheelOutput();
}

/// A wheel output that taps an action per whole detent.
final class ActionsWheelOutput extends WheelOutput {
  /// Creates an actions output.
  const ActionsWheelOutput({required this.increase, required this.decrease});

  /// The action for a detent away from the user, up or right.
  final KeyboardAction increase;

  /// The action for a detent toward the user, down or left.
  final KeyboardAction decrease;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActionsWheelOutput &&
          other.increase == increase &&
          other.decrease == decrease;

  @override
  int get hashCode => Object.hash(ActionsWheelOutput, increase, decrease);

  @override
  String toString() =>
      'WheelOutput.actions(increase: $increase, decrease: $decrease)';
}

/// A region that turns finger travel into wheel detents.
///
/// The travel along [axis] accumulates in whole and fractional detents:
/// [WheelOutput.scroll] sends fractional detents for smooth scrolling, or
/// whole ones when [isNotched], and [WheelOutput.actions] taps one action per
/// whole detent. A wheel-detent feedback fires on every whole detent.
///
/// [detentPixels] is in unscaled logical pixels, so the same finger travel
/// gives the same detents at any keyboard width.
final class WheelRegion extends KeyboardRegion {
  /// Creates a wheel region.
  ///
  /// [axis] is the direction of the travel, with up and right positive.
  /// [detentPixels] is the travel of one detent and must be greater than zero.
  /// [isNotched] sends whole detents only. [semanticLabel] overrides the
  /// default spoken label, "Wheel".
  const WheelRegion({
    this.axis = Axis.vertical,
    this.detentPixels = 12,
    this.isNotched = false,
    this.output = const WheelOutput.scroll(),
    super.semanticLabel,
    super.layerChange,
  });

  /// The direction of the travel.
  final Axis axis;

  /// The logical pixels of one detent.
  final double detentPixels;

  /// Whether scrolling sends whole detents only.
  final bool isNotched;

  /// What the detents drive.
  final WheelOutput output;

  @override
  String get defaultSemanticLabel => 'Wheel';

  @override
  void validate() {
    WheelDetents(detentPixels: detentPixels).validate();
    output.validate();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WheelRegion &&
          other.axis == axis &&
          other.detentPixels == detentPixels &&
          other.isNotched == isNotched &&
          other.output == output &&
          other.semanticLabel == semanticLabel &&
          other.layerChange == layerChange;

  @override
  int get hashCode => Object.hash(
    WheelRegion,
    axis,
    detentPixels,
    isNotched,
    output,
    semanticLabel,
    layerChange,
  );

  @override
  String toString() =>
      'WheelRegion(axis: $axis, detentPixels: $detentPixels, '
      'isNotched: $isNotched, output: $output, layerChange: $layerChange'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'})';
}

/// How a finger turns a knob.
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

/// A knob that turns without an end and clicks in detents, as on a keyboard
/// with a rotary encoder.
///
/// It only knows how far it turned, not where it stands. A `KnobRegion` has a
/// value instead. Each detent also reports a `RegionStepEvent`.
final class RotaryEncoderRegion extends KeyboardRegion {
  /// Creates a rotary encoder.
  ///
  /// [detentsPerTurn] is how many detents a full turn has. [pressAction] runs
  /// on a tap that does not turn the knob.
  const RotaryEncoderRegion({
    this.output,
    this.detentsPerTurn = 24,
    this.motion = KnobMotion.automatic,
    this.pressAction,
    this.label,
    super.semanticLabel,
    super.layerChange,
  });

  /// What the detents drive, or null to only report them to the app.
  ///
  /// Clockwise increases. [WheelOutput.scroll] sends whole detents and
  /// scrolls down when turned clockwise.
  final WheelOutput? output;

  /// The detents of a full turn.
  final int detentsPerTurn;

  /// How the finger turns the knob.
  final KnobMotion motion;

  /// The action of a press on the knob, or null for none.
  final KeyboardAction? pressAction;

  /// A short text on the knob, or null for none.
  ///
  /// Screen readers speak [semanticLabel] instead.
  final String? label;

  @override
  String get defaultSemanticLabel => 'Rotary encoder';

  @override
  void validate() {
    output?.validate();
    if (detentsPerTurn < 1) {
      throw ArgumentError.value(
        detentsPerTurn,
        'RotaryEncoderRegion.detentsPerTurn',
        'must be at least 1',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RotaryEncoderRegion &&
          other.output == output &&
          other.detentsPerTurn == detentsPerTurn &&
          other.motion == motion &&
          other.pressAction == pressAction &&
          other.label == label &&
          other.semanticLabel == semanticLabel &&
          other.layerChange == layerChange;

  @override
  int get hashCode => Object.hash(
    RotaryEncoderRegion,
    output,
    detentsPerTurn,
    motion,
    pressAction,
    label,
    semanticLabel,
    layerChange,
  );

  @override
  String toString() =>
      'RotaryEncoderRegion(output: $output, detentsPerTurn: $detentsPerTurn, '
      'motion: ${motion.name}, pressAction: $pressAction, '
      'layerChange: $layerChange'
      '${label == null ? '' : ', label: $label'}'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'})';
}

/// What the value of a [ValueRegion] drives.
@immutable
sealed class ValueOutput {
  /// Creates a value output.
  const ValueOutput();

  /// An auxiliary axis of the gamepad, over its whole range.
  const factory ValueOutput.axis(AuxiliaryAxis axis) = AxisValueOutput;

  /// One action for every step of the value, such as volume up and down.
  ///
  /// The region needs `steps`.
  const factory ValueOutput.actions({
    required KeyboardAction increase,
    required KeyboardAction decrease,
  }) = ActionsValueOutput;
}

/// A value output that moves an auxiliary axis.
final class AxisValueOutput extends ValueOutput {
  /// Creates an axis output.
  const AxisValueOutput(this.axis);

  /// The axis that is moved.
  final AuxiliaryAxis axis;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is AxisValueOutput && other.axis == axis;

  @override
  int get hashCode => Object.hash(AxisValueOutput, axis);

  @override
  String toString() => 'ValueOutput.axis(${axis.name})';
}

/// A value output that runs an action per step.
final class ActionsValueOutput extends ValueOutput {
  /// Creates an actions output.
  const ActionsValueOutput({required this.increase, required this.decrease});

  /// The action for a step up.
  final KeyboardAction increase;

  /// The action for a step down.
  final KeyboardAction decrease;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActionsValueOutput &&
          other.increase == increase &&
          other.decrease == decrease;

  @override
  int get hashCode => Object.hash(ActionsValueOutput, increase, decrease);

  @override
  String toString() =>
      'ValueOutput.actions(increase: $increase, decrease: $decrease)';
}

/// A region that stands at a value from 0 to 1 and stays there, as a
/// potentiometer does: a [KnobRegion] or a [SliderRegion].
///
/// The controller keeps the value by region id, so the same control on
/// another layer stands at the same value. An app reads and sets it with
/// `LayeredKeyboardController.regionValue` and `setRegionValue`, and hears of
/// changes as `RegionValueEvent`s.
sealed class ValueRegion extends KeyboardRegion {
  /// Creates a region with a value.
  const ValueRegion({
    this.output,
    this.steps,
    this.initialValue = 0,
    this.originValue = 0,
    this.label,
    super.semanticLabel,
    super.layerChange,
  });

  /// What the value drives, or null to only report it to the app.
  final ValueOutput? output;

  /// How many steps the value snaps to, or null for a smooth one.
  ///
  /// Ten steps have eleven positions, from 0 to 10 tenths.
  final int? steps;

  /// The value before anything moved the control.
  final double initialValue;

  /// Where the drawn bar starts, such as 0.5 for a balance control.
  final double originValue;

  /// A short text on the control, or null for none.
  ///
  /// Screen readers speak [semanticLabel] instead.
  final String? label;

  @override
  void validate() {
    void checkValue(double value, String name) {
      if (!(value >= 0 && value <= 1)) {
        throw ArgumentError.value(
          value,
          '$runtimeType.$name',
          'must be from 0 to 1',
        );
      }
    }

    checkValue(initialValue, 'initialValue');
    checkValue(originValue, 'originValue');
    final steps = this.steps;
    if (steps != null && steps < 1) {
      throw ArgumentError.value(
        steps,
        '$runtimeType.steps',
        'must be at least 1',
      );
    }
    if (steps == null && output is ActionsValueOutput) {
      throw ArgumentError.value(
        steps,
        '$runtimeType.steps',
        'must be set for ValueOutput.actions',
      );
    }
  }

  bool _hasSameValueOptions(ValueRegion other) =>
      other.output == output &&
      other.steps == steps &&
      other.initialValue == initialValue &&
      other.originValue == originValue &&
      other.label == label &&
      other.semanticLabel == semanticLabel &&
      other.layerChange == layerChange;

  int get _valueOptionsHash => Object.hash(
    output,
    steps,
    initialValue,
    originValue,
    label,
    semanticLabel,
    layerChange,
  );

  String get _valueOptionsText =>
      'output: $output, steps: $steps, initialValue: $initialValue, '
      'originValue: $originValue, layerChange: $layerChange'
      '${label == null ? '' : ', label: $label'}'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'}';
}

/// A knob with a first and a last position: a rotary potentiometer.
///
/// For a knob that turns on without an end, see [RotaryEncoderRegion].
final class KnobRegion extends ValueRegion {
  /// Creates a knob that turns by [sweepAngle] degrees from 0 to 1.
  const KnobRegion({
    this.sweepAngle = 270,
    this.motion = KnobMotion.automatic,
    super.output,
    super.steps,
    super.initialValue,
    super.originValue,
    super.label,
    super.semanticLabel,
    super.layerChange,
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
    if (!(sweepAngle >= 30 && sweepAngle <= 360)) {
      throw ArgumentError.value(
        sweepAngle,
        'KnobRegion.sweepAngle',
        'must be from 30 to 360',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KnobRegion &&
          other.sweepAngle == sweepAngle &&
          other.motion == motion &&
          _hasSameValueOptions(other);

  @override
  int get hashCode =>
      Object.hash(KnobRegion, sweepAngle, motion, _valueOptionsHash);

  @override
  String toString() =>
      'KnobRegion(sweepAngle: $sweepAngle, motion: ${motion.name}, '
      '$_valueOptionsText)';
}

/// A cap on a track: a linear potentiometer, or fader.
///
/// The cap moves with the finger from wherever the finger lands, so a touch
/// never makes the value jump unless [jumpsToTouch] is set.
final class SliderRegion extends ValueRegion {
  /// Creates a slider along [axis], with 0 at the bottom or the left.
  const SliderRegion({
    this.axis = Axis.vertical,
    this.jumpsToTouch = false,
    super.output,
    super.steps,
    super.initialValue,
    super.originValue,
    super.label,
    super.semanticLabel,
    super.layerChange,
  });

  /// The direction the cap slides.
  final Axis axis;

  /// Whether the cap goes to where the finger lands.
  final bool jumpsToTouch;

  @override
  String get defaultSemanticLabel => 'Slider';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SliderRegion &&
          other.axis == axis &&
          other.jumpsToTouch == jumpsToTouch &&
          _hasSameValueOptions(other);

  @override
  int get hashCode =>
      Object.hash(SliderRegion, axis, jumpsToTouch, _valueOptionsHash);

  @override
  String toString() =>
      'SliderRegion(axis: $axis, jumpsToTouch: $jumpsToTouch, '
      '$_valueOptionsText)';
}

/// A region whose flick, drag or hold opens an arc of actions.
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
/// Distances are in logical pixels and are multiplied by the keyboard's scale
/// factor. A screen reader can trigger every item through custom actions, and
/// the region takes no focus.
final class RadialMenuRegion extends KeyboardRegion {
  /// Creates a radial menu region with [items].
  ///
  /// [items] holds from one to [maxItems] choices; a keymap rejects anything
  /// else when it validates. [sweepAngle] is the angle of the arc in radians, a
  /// half circle by default. [radius] is the distance of the item centres from
  /// the finger's down position, [deadZone] the distance within which nothing
  /// is highlighted, and [openThreshold] the movement that opens the menu.
  /// [semanticLabel] overrides the default spoken label, "Radial menu".
  const RadialMenuRegion({
    required this.items,
    this.sweepAngle = math.pi,
    this.radius = 96,
    this.deadZone = 16,
    this.openThreshold = 12,
    super.semanticLabel,
    super.layerChange,
  }) : assert(
         sweepAngle > 0 && sweepAngle <= 2 * math.pi,
         'sweepAngle must be in (0, 2 * pi].',
       ),
       assert(
         radius > 0 && radius < double.infinity,
         'radius must be finite and greater than zero.',
       ),
       assert(
         deadZone >= 0 && deadZone < double.infinity,
         'deadZone must be finite and not negative.',
       ),
       assert(
         openThreshold >= 0 && openThreshold < double.infinity,
         'openThreshold must be finite and not negative.',
       );

  /// The most items one radial menu holds.
  static const int maxItems = 8;

  /// The choices of the menu, in arc order.
  final List<RadialMenuItem> items;

  /// The angle of the arc in radians.
  final double sweepAngle;

  /// The distance of the item centres from the down position, before scaling.
  final double radius;

  /// The distance from the centre within which nothing is highlighted, before
  /// scaling.
  final double deadZone;

  /// How far the finger must move to open the menu, before scaling.
  final double openThreshold;

  @override
  String get defaultSemanticLabel => 'Radial menu';

  @override
  void validate() {
    if (items.isEmpty || items.length > maxItems) {
      throw ArgumentError.value(
        items.length,
        'RadialMenuRegion.items',
        'A radial menu needs 1 to $maxItems items',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RadialMenuRegion &&
          listEquals(other.items, items) &&
          other.sweepAngle == sweepAngle &&
          other.radius == radius &&
          other.deadZone == deadZone &&
          other.openThreshold == openThreshold &&
          other.semanticLabel == semanticLabel &&
          other.layerChange == layerChange;

  @override
  int get hashCode => Object.hash(
    RadialMenuRegion,
    Object.hashAll(items),
    sweepAngle,
    radius,
    deadZone,
    openThreshold,
    semanticLabel,
    layerChange,
  );

  @override
  String toString() =>
      'RadialMenuRegion(items: $items, sweepAngle: $sweepAngle, '
      'radius: $radius, deadZone: $deadZone, openThreshold: $openThreshold, '
      'layerChange: $layerChange'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'})';
}
