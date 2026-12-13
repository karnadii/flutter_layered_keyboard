import 'package:flutter/foundation.dart';

import '../layout/key_shape.dart';
import '../models/key_alternate.dart';

/// Marks a `copyWith` argument as not given, so a nullable field whose
/// null means something can be cleared by passing null explicitly.
const Object _unset = Object();

/// How big a keyboard is, and how its keys scale with width.
///
/// Pass one as `LayeredKeyboard(sizing: …)`, or to
/// `LayeredKeyboardInput(sizing: …)` for the app-wide keyboard.
@immutable
class KeyboardSizing {
  /// Creates a sizing; null sizes fill the available room.
  const KeyboardSizing({
    this.width,
    this.height,
    this.bodyUnits,
    this.minWidth = 320,
    this.maxWidth = 960,
    this.baseWidth = 400,
    this.minScale = 0.85,
    this.maxScale = 1.4,
  }) : assert(bodyUnits == null || bodyUnits > 0, 'bodyUnits must be positive'),
       assert(height == null || height >= 0, 'height must not be negative');

  /// The width of the keyboard. Null fills the available width.
  final double? width;

  /// The exact total height. Null sizes the keyboard from its rows.
  final double? height;

  /// The least height of the key area, in layout units.
  ///
  /// Layouts with fewer units share that height, so switching between
  /// them does not resize the keyboard. One with more units never
  /// squeezes its keys: the keyboard grows for it, and shrinks back
  /// after. A layout with pinned rows scrolls its other rows in that
  /// height instead. Null gives each layout its own height. Ignored
  /// when [height] is set.
  final double? bodyUnits;

  /// Keys are never scaled for a width below this.
  ///
  /// A narrower parent or [width] still narrows the key area.
  final double minWidth;

  /// The widest the key area gets. Extra width is filled with the
  /// theme's outer background color.
  final double maxWidth;

  /// The width at which nothing is scaled.
  final double baseWidth;

  /// The smallest scale used on narrow keyboards.
  final double minScale;

  /// The largest scale used on wide keyboards.
  final double maxScale;

  /// A copy with the given fields replaced.
  ///
  /// [width], [height] and [bodyUnits] may be cleared by passing null:
  /// omitted arguments keep the current value, an explicit null clears.
  KeyboardSizing copyWith({
    Object? width = _unset,
    Object? height = _unset,
    Object? bodyUnits = _unset,
    double? minWidth,
    double? maxWidth,
    double? baseWidth,
    double? minScale,
    double? maxScale,
  }) {
    return KeyboardSizing(
      width: identical(width, _unset)
          ? this.width
          : (width as num?)?.toDouble(),
      height: identical(height, _unset)
          ? this.height
          : (height as num?)?.toDouble(),
      bodyUnits: identical(bodyUnits, _unset)
          ? this.bodyUnits
          : (bodyUnits as num?)?.toDouble(),
      minWidth: minWidth ?? this.minWidth,
      maxWidth: maxWidth ?? this.maxWidth,
      baseWidth: baseWidth ?? this.baseWidth,
      minScale: minScale ?? this.minScale,
      maxScale: maxScale ?? this.maxScale,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardSizing &&
          other.width == width &&
          other.height == height &&
          other.bodyUnits == bodyUnits &&
          other.minWidth == minWidth &&
          other.maxWidth == maxWidth &&
          other.baseWidth == baseWidth &&
          other.minScale == minScale &&
          other.maxScale == maxScale;

  @override
  int get hashCode => Object.hash(
    width,
    height,
    bodyUnits,
    minWidth,
    maxWidth,
    baseWidth,
    minScale,
    maxScale,
  );
}

/// What a keyboard does: previews, hints, slides, focus and timing.
///
/// Pass one as `LayeredKeyboard(behavior: …)`, or to
/// `LayeredKeyboardInput(behavior: …)` for the app-wide keyboard.
@immutable
class KeyboardBehavior {
  /// Creates a behavior with the built-in defaults.
  ///
  /// [showPressPopups] left null decides from the field: an obscured
  /// field turns press popups off, and every other field shows them.
  const KeyboardBehavior({
    this.showPressPopups,
    this.showKeyHints = true,
    this.showKeyCaptions = true,
    this.alternatePopupOrientation = AlternatePopupOrientation.horizontal,
    this.isDimmedOnAlternatePopup = true,
    this.enableAlternateSlide = true,
    this.alternateSlideThreshold,
    this.enableSpacebarTrackpad = true,
    this.enableKeyPressAnimation = true,
    this.enableFocusNavigation = false,
    this.shapeHitPolicy = KeyShapeHitPolicy.nearest,
    this.longPressDuration = defaultLongPressDuration,
  });

  /// How long a key must be held to count as a long press, by default.
  static const Duration defaultLongPressDuration = Duration(milliseconds: 300);

  /// Whether a preview appears above a pressed character key.
  ///
  /// Null decides from the field: press popups are off for an obscured
  /// field and on otherwise. Set it explicitly to force either.
  final bool? showPressPopups;

  /// Whether keys show their corner hints.
  final bool showKeyHints;

  /// Whether `KeyBinding.caption` is drawn under key labels, where a
  /// key has room for it.
  final bool showKeyCaptions;

  /// How alternates popups arrange their options.
  ///
  /// [AlternatePopupOrientation.horizontal] is the default row grid.
  /// [AlternatePopupOrientation.vertical] stacks them in a column
  /// that opens above the key, or below when there is no room. A
  /// key's own `alternatePopupOrientation` overrides it.
  final AlternatePopupOrientation alternatePopupOrientation;

  /// Whether the keyboard darkens while an alternates popup is open.
  ///
  /// With false, watch the keyboard's dimming to draw your own.
  final bool isDimmedOnAlternatePopup;

  /// Whether sliding down on a key with alternates previews and types
  /// its first alternate.
  ///
  /// It is on by default: it needs a deliberate downward slide and
  /// only applies to keys that already offer alternates, so ordinary
  /// taps and keys without alternates are unchanged. Backspace,
  /// spacebar, hold-tap and momentary layer keys keep their own
  /// gestures either way.
  final bool enableAlternateSlide;

  /// How far a finger must slide down, before the keyboard's scale
  /// factor, before that first alternate is shown. Null uses the
  /// built-in distance (16 before scaling, below touch slop, so a
  /// slide is decided before the tap gives up on the press).
  final double? alternateSlideThreshold;

  /// Whether sliding along the spacebar moves the cursor.
  final bool enableSpacebarTrackpad;

  /// Whether keys move: they sink when pressed and spring back, and
  /// sliding down on one draws its first alternate into the place of
  /// the label.
  ///
  /// Keys never move while the system asks for reduced motion.
  final bool enableKeyPressAnimation;

  /// Whether keys can take focus, for remotes and D-pads.
  final bool enableFocusNavigation;

  /// What a touch does when it is in a key's cell but outside its
  /// shape.
  ///
  /// A key without a shape is a plain rectangle that keeps its whole
  /// cell tappable. This applies to keys with a shape such as a
  /// circle or an L-shaped path. The default goes to the nearest
  /// key, which keeps the gaps between keys responsive;
  /// [KeyShapeHitPolicy.none] makes the touch do nothing instead.
  final KeyShapeHitPolicy shapeHitPolicy;

  /// How long a key must be held to count as a long press.
  final Duration longPressDuration;

  /// A copy with the given fields replaced.
  ///
  /// [showPressPopups] and [alternateSlideThreshold] may be cleared by
  /// passing null: omitted arguments keep the current value, an
  /// explicit null clears it back to the default decision.
  KeyboardBehavior copyWith({
    Object? showPressPopups = _unset,
    bool? showKeyHints,
    bool? showKeyCaptions,
    AlternatePopupOrientation? alternatePopupOrientation,
    bool? isDimmedOnAlternatePopup,
    bool? enableAlternateSlide,
    Object? alternateSlideThreshold = _unset,
    bool? enableSpacebarTrackpad,
    bool? enableKeyPressAnimation,
    bool? enableFocusNavigation,
    KeyShapeHitPolicy? shapeHitPolicy,
    Duration? longPressDuration,
  }) {
    return KeyboardBehavior(
      showPressPopups: identical(showPressPopups, _unset)
          ? this.showPressPopups
          : showPressPopups as bool?,
      showKeyHints: showKeyHints ?? this.showKeyHints,
      showKeyCaptions: showKeyCaptions ?? this.showKeyCaptions,
      alternatePopupOrientation:
          alternatePopupOrientation ?? this.alternatePopupOrientation,
      isDimmedOnAlternatePopup:
          isDimmedOnAlternatePopup ?? this.isDimmedOnAlternatePopup,
      enableAlternateSlide: enableAlternateSlide ?? this.enableAlternateSlide,
      alternateSlideThreshold: identical(alternateSlideThreshold, _unset)
          ? this.alternateSlideThreshold
          : (alternateSlideThreshold as num?)?.toDouble(),
      enableSpacebarTrackpad:
          enableSpacebarTrackpad ?? this.enableSpacebarTrackpad,
      enableKeyPressAnimation:
          enableKeyPressAnimation ?? this.enableKeyPressAnimation,
      enableFocusNavigation:
          enableFocusNavigation ?? this.enableFocusNavigation,
      shapeHitPolicy: shapeHitPolicy ?? this.shapeHitPolicy,
      longPressDuration: longPressDuration ?? this.longPressDuration,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardBehavior &&
          other.showPressPopups == showPressPopups &&
          other.showKeyHints == showKeyHints &&
          other.showKeyCaptions == showKeyCaptions &&
          other.alternatePopupOrientation == alternatePopupOrientation &&
          other.isDimmedOnAlternatePopup == isDimmedOnAlternatePopup &&
          other.enableAlternateSlide == enableAlternateSlide &&
          other.alternateSlideThreshold == alternateSlideThreshold &&
          other.enableSpacebarTrackpad == enableSpacebarTrackpad &&
          other.enableKeyPressAnimation == enableKeyPressAnimation &&
          other.enableFocusNavigation == enableFocusNavigation &&
          other.shapeHitPolicy == shapeHitPolicy &&
          other.longPressDuration == longPressDuration;

  @override
  int get hashCode => Object.hash(
    showPressPopups,
    showKeyHints,
    showKeyCaptions,
    alternatePopupOrientation,
    isDimmedOnAlternatePopup,
    enableAlternateSlide,
    alternateSlideThreshold,
    enableSpacebarTrackpad,
    enableKeyPressAnimation,
    enableFocusNavigation,
    shapeHitPolicy,
    longPressDuration,
  );
}
