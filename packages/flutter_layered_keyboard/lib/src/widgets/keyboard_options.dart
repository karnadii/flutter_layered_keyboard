import 'package:flutter/foundation.dart';

import '../layout/key_shape.dart';
import '../models/key_alternate.dart';

/// Marks a `copyWith` argument as not given, so a nullable field whose
/// null means something can be cleared by passing null explicitly.
const Object _unset = Object();

/// What a keyboard sized in true units does when it does not fit the
/// width it is given.
///
/// A minor release may add values: end a `switch` with a default case.
enum KeyboardUnitOverflow {
  /// The unit shrinks below [UnitKeyboardSizing.minUnitSize] to fit
  /// the width. The minimum only limits fitting the keyboard to the
  /// width.
  scale,

  /// The unit stays at [UnitKeyboardSizing.minUnitSize] or more, and
  /// the keyboard scrolls horizontally inside its own scroll view.
  /// The scroll view sends no touches to keys while it scrolls.
  scroll,
}

/// How big a keyboard is, and how its keys scale with width.
///
/// Pass one as `LayeredKeyboard(sizing: …)`, or to
/// `LayeredKeyboardInput(sizing: …)` for the app-wide keyboard.
///
/// The two modes are separate types, so a parameter of one mode can
/// never be passed to the other and silently ignored:
/// [KeyboardSizing.stretched] fills the width it is given and scales
/// its keys with it, while [KeyboardSizing.units] draws 1u at a
/// fixed or fitted size, centred in the space it gets. Switch on
/// the type where the mode matters:
///
/// ```dart
/// switch (sizing) {
///   case StretchedKeyboardSizing(:final bodyUnits):
///     break;
///   case UnitKeyboardSizing():
///     break;
///   default: // A minor release may add a mode.
///     break;
/// }
/// ```
@immutable
sealed class KeyboardSizing {
  /// Creates a sizing.
  const KeyboardSizing();

  /// Creates a stretched sizing; null sizes fill the available room.
  const factory KeyboardSizing.stretched({
    double? width,
    double? height,
    double? bodyUnits,
    double minWidth,
    double maxWidth,
    double baseWidth,
    double minScale,
    double maxScale,
  }) = StretchedKeyboardSizing;

  /// Creates a sizing in true units, as a physical keyboard is drawn.
  ///
  /// One unit is a square of `unitSize` logical pixels on each side,
  /// times `unitAspectRatio` for its height: a 1u key is
  /// `unitSize × unitSize × unitAspectRatio`, and a 1.5u key is one
  /// and a half units wide. The keyboard is
  /// `keymap.widthUnits × unit` wide and
  /// `keymap.heightUnits × unit × unitAspectRatio` tall in its key
  /// area, centred in the space it gets and never stretched to fill
  /// it. `spacing` is the gap between keys as a fraction of 1u, so
  /// gaps grow and shrink with the keys; it replaces the theme's
  /// pixel spacing in this mode.
  ///
  /// Null `unitSize` fits the width:
  /// `unit = availableWidth / keymap.widthUnits`, clamped to
  /// `minUnitSize`..`maxUnitSize`. A fixed `unitSize` fixes 1u,
  /// subject to `overflow` when the keyboard does not fit. With
  /// [KeyboardUnitOverflow.scale] the unit shrinks below
  /// `minUnitSize` to fit; with [KeyboardUnitOverflow.scroll] it
  /// stays at `minUnitSize` or more and the keyboard scrolls
  /// horizontally. Labels scale with the unit, through the same
  /// scale factor an ordinary keyboard uses for its width.
  const factory KeyboardSizing.units({
    double? unitSize,
    double minUnitSize,
    double maxUnitSize,
    double unitAspectRatio,
    double spacing,
    KeyboardUnitOverflow overflow,
  }) = UnitKeyboardSizing;
}

/// Stands for every [KeyboardSizing] a later minor release may add.
///
/// It is never made and not exported, so a `switch` outside this package
/// can't name it and the compiler asks for a default case there. Inside the
/// package a `switch` names it, and the compiler goes on listing the places
/// that a new sizing has to be handled in.
@internal
abstract final class UnlistedKeyboardSizing extends KeyboardSizing {
  const UnlistedKeyboardSizing._();
}

/// A stretched [KeyboardSizing]: the keyboard fills the width it is
/// given, and its keys scale with that width.
@immutable
final class StretchedKeyboardSizing extends KeyboardSizing {
  /// Creates a stretched sizing; null sizes fill the available room.
  const StretchedKeyboardSizing({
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
  /// [width], [height] and [bodyUnits] may be cleared by passing
  /// null: omitted arguments keep the current value, an explicit
  /// null clears.
  StretchedKeyboardSizing copyWith({
    Object? width = _unset,
    Object? height = _unset,
    Object? bodyUnits = _unset,
    double? minWidth,
    double? maxWidth,
    double? baseWidth,
    double? minScale,
    double? maxScale,
  }) {
    return StretchedKeyboardSizing(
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
      other is StretchedKeyboardSizing &&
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
    StretchedKeyboardSizing,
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

/// A true-unit [KeyboardSizing], as a physical keyboard is drawn:
/// the keyboard is centred at its units' size, never stretched to
/// fill the space it gets.
@immutable
final class UnitKeyboardSizing extends KeyboardSizing {
  /// Creates a sizing in true units.
  const UnitKeyboardSizing({
    this.unitSize,
    this.minUnitSize = 24,
    this.maxUnitSize = 64,
    this.unitAspectRatio = 1,
    this.spacing = 0.05,
    this.overflow = KeyboardUnitOverflow.scale,
  }) : assert(unitSize == null || unitSize > 0, 'unitSize must be positive'),
       assert(minUnitSize > 0, 'minUnitSize must be positive'),
       assert(
         maxUnitSize >= minUnitSize,
         'maxUnitSize must not be below minUnitSize',
       ),
       assert(unitAspectRatio > 0, 'unitAspectRatio must be positive'),
       assert(spacing >= 0, 'spacing must not be negative');

  /// The size of 1u in logical pixels, or null to fit the width:
  /// `availableWidth / keymap.widthUnits`, clamped to
  /// [minUnitSize]..[maxUnitSize].
  final double? unitSize;

  /// The smallest 1u used when fitting the width, in logical pixels.
  ///
  /// With [KeyboardUnitOverflow.scale] a unit below this still fits
  /// a narrower space; with [KeyboardUnitOverflow.scroll] it is the
  /// smallest unit, and the keyboard scrolls instead.
  final double minUnitSize;

  /// The largest 1u used when fitting the width, in logical pixels.
  final double maxUnitSize;

  /// The height of 1u divided by its width.
  ///
  /// One for square keys; about 0.95 for an MX keycap drawn at
  /// 19.05 by 18 mm.
  final double unitAspectRatio;

  /// The gap between keys as a fraction of 1u.
  ///
  /// It replaces the theme's pixel spacing in this mode, so gaps
  /// grow and shrink with the keys. 0.05 of a 19.05 mm unit is close
  /// to the gap on real keycaps.
  final double spacing;

  /// What happens when the keyboard does not fit the width it is
  /// given.
  final KeyboardUnitOverflow overflow;

  /// A copy with the given fields replaced.
  ///
  /// [unitSize] may be cleared by passing null: an omitted argument
  /// keeps the current value, an explicit null clears.
  UnitKeyboardSizing copyWith({
    Object? unitSize = _unset,
    double? minUnitSize,
    double? maxUnitSize,
    double? unitAspectRatio,
    double? spacing,
    KeyboardUnitOverflow? overflow,
  }) {
    return UnitKeyboardSizing(
      unitSize: identical(unitSize, _unset)
          ? this.unitSize
          : (unitSize as num?)?.toDouble(),
      minUnitSize: minUnitSize ?? this.minUnitSize,
      maxUnitSize: maxUnitSize ?? this.maxUnitSize,
      unitAspectRatio: unitAspectRatio ?? this.unitAspectRatio,
      spacing: spacing ?? this.spacing,
      overflow: overflow ?? this.overflow,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UnitKeyboardSizing &&
          other.unitSize == unitSize &&
          other.minUnitSize == minUnitSize &&
          other.maxUnitSize == maxUnitSize &&
          other.unitAspectRatio == unitAspectRatio &&
          other.spacing == spacing &&
          other.overflow == overflow;

  @override
  int get hashCode => Object.hash(
    UnitKeyboardSizing,
    unitSize,
    minUnitSize,
    maxUnitSize,
    unitAspectRatio,
    spacing,
    overflow,
  );
}

/// What a keyboard does: previews, hints, slides, focus and timing.
///
/// Pass one as `LayeredKeyboard(behavior: …)`, or to
/// `LayeredKeyboardInput(behavior: …)` for the app-wide keyboard.
@immutable
final class KeyboardBehavior {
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

  /// Whether the keyboard's generated legends below key labels are drawn,
  /// where a key has room for them.
  ///
  /// It hides only generated legends: one a keymap prints with
  /// `KeyBinding.legends` always shows.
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
