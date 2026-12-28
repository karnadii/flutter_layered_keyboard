import 'dart:ui' show lerpDouble;

import '../models/key_binding.dart' show KeyBinding;
import '../models/key_mark.dart' show KeyMarkKind;
import 'key_legend_layout.dart';
import 'key_style.dart';
import 'keycap_style.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../models/key_role.dart';

/// Marks a `copyWith` argument as not given, so a nullable field whose
/// null means something can be cleared by passing null explicitly.
const Object _unset = Object();

final _popupThemeCache = Expando<KeyboardPopupTheme>();
final _focusThemeCache = Expando<KeyboardFocusTheme>();
final _sensorThemeCache = Expando<KeyboardSensorTheme>();
final _suggestionThemeCache = Expando<KeyboardSuggestionTheme>();
final _motionThemeCache = Expando<KeyboardMotionTheme>();
final _markThemeCache = Expando<KeyboardMarkTheme>();
final _keyGroupThemeCache = Expando<KeyGroupTheme>();

/// Theme tokens of a host's own making, carried by a [KeyboardTheme].
///
/// A custom sensor, panel or key label builder registers its tokens in
/// `KeyboardTheme.extensions` under its own type, and reads them back
/// with `theme.extension<MyTokens>()`, as `ThemeData` extensions work in
/// Flutter. [copyWith] makes a copy with new tokens, and [lerp] blends
/// two token sets for a theme animation.
abstract base class KeyboardThemeExtension<
  T extends KeyboardThemeExtension<T>
> {
  /// Creates a theme extension.
  const KeyboardThemeExtension();

  /// A copy of these tokens with the given fields replaced.
  T copyWith();

  /// The tokens between this and [other] at [t], for a theme animation.
  T lerp(covariant T other, double t);
}

/// Theme for the key press popup (the preview bubble shown above a pressed key).
@immutable
final class KeyboardPopupTheme {
  /// Creates a [KeyboardPopupTheme].
  const KeyboardPopupTheme({
    this.backgroundColor,
    this.textColor,
    this.textStyle,
    this.borderRadius,
    this.highlightColor,
    this.highlightTextColor,
    this.backdropBlur,
    this.gapAboveKey,
    this.shouldHighlightSourceKey,
    this.itemScale,
    this.minItemSize,
    this.padding,
    this.screenMargin,
  });

  /// Background color for the popup. Defaults to [KeyboardTheme.keyColor].
  final Color? backgroundColor;

  /// Text color for the popup. Defaults to [KeyboardTheme.textColor].
  final Color? textColor;

  /// Text style for the popup label.
  final TextStyle? textStyle;

  /// Border radius for the popup container.
  final BorderRadiusGeometry? borderRadius;

  /// Background color of the highlighted alternate in a long-press popup.
  final Color? highlightColor;

  /// Text and icon color for the highlighted alternate in a long-press popup.
  final Color? highlightTextColor;

  /// Blur radius (sigma) of a frosted glass effect behind the popup.
  ///
  /// Null or 0 draws a solid popup. With a blur, [backgroundColor] is drawn at
  /// 55% opacity.
  final double? backdropBlur;

  /// Vertical gap between a key and its alternates popup, before scaling.
  ///
  /// Defaults to 6.
  final double? gapAboveKey;

  /// Whether the pressed key is redrawn, outlined, while its alternates are
  /// open. Defaults to false.
  final bool? shouldHighlightSourceKey;

  /// How large a popup item is, as a share of its key's height, before
  /// it is clamped to the space around the key. Defaults to 1.1.
  final double? itemScale;

  /// The smallest popup item, before scaling. Defaults to 40.
  final double? minItemSize;

  /// Padding inside the popup around its items, before scaling.
  /// Defaults to 10.
  final double? padding;

  /// Margin kept between the popup and the screen edges, unscaled.
  /// Defaults to 8.
  final double? screenMargin;

  /// Creates a copy of this theme with the given fields replaced.
  KeyboardPopupTheme copyWith({
    Color? backgroundColor,
    Color? textColor,
    TextStyle? textStyle,
    BorderRadiusGeometry? borderRadius,
    Color? highlightColor,
    Color? highlightTextColor,
    double? backdropBlur,
    double? gapAboveKey,
    bool? shouldHighlightSourceKey,
    double? itemScale,
    double? minItemSize,
    double? padding,
    double? screenMargin,
  }) {
    return KeyboardPopupTheme(
      backgroundColor: backgroundColor ?? this.backgroundColor,
      textColor: textColor ?? this.textColor,
      textStyle: textStyle ?? this.textStyle,
      borderRadius: borderRadius ?? this.borderRadius,
      highlightColor: highlightColor ?? this.highlightColor,
      highlightTextColor: highlightTextColor ?? this.highlightTextColor,
      backdropBlur: backdropBlur ?? this.backdropBlur,
      gapAboveKey: gapAboveKey ?? this.gapAboveKey,
      shouldHighlightSourceKey:
          shouldHighlightSourceKey ?? this.shouldHighlightSourceKey,
      itemScale: itemScale ?? this.itemScale,
      minItemSize: minItemSize ?? this.minItemSize,
      padding: padding ?? this.padding,
      screenMargin: screenMargin ?? this.screenMargin,
    );
  }

  /// Interpolates between [a] and [b], for a theme animation.
  static KeyboardPopupTheme? lerp(
    KeyboardPopupTheme? a,
    KeyboardPopupTheme? b,
    double t,
  ) {
    if (a == null && b == null) return null;
    final from = a ?? const KeyboardPopupTheme();
    final to = b ?? const KeyboardPopupTheme();
    return KeyboardPopupTheme(
      backgroundColor: Color.lerp(from.backgroundColor, to.backgroundColor, t),
      textColor: Color.lerp(from.textColor, to.textColor, t),
      textStyle: TextStyle.lerp(from.textStyle, to.textStyle, t),
      borderRadius: BorderRadiusGeometry.lerp(
        from.borderRadius,
        to.borderRadius,
        t,
      ),
      highlightColor: Color.lerp(from.highlightColor, to.highlightColor, t),
      highlightTextColor: Color.lerp(
        from.highlightTextColor,
        to.highlightTextColor,
        t,
      ),
      backdropBlur: lerpDouble(from.backdropBlur, to.backdropBlur, t),
      gapAboveKey: lerpDouble(from.gapAboveKey, to.gapAboveKey, t),
      shouldHighlightSourceKey: t < 0.5
          ? from.shouldHighlightSourceKey
          : to.shouldHighlightSourceKey,
      itemScale: lerpDouble(from.itemScale, to.itemScale, t),
      minItemSize: lerpDouble(from.minItemSize, to.minItemSize, t),
      padding: lerpDouble(from.padding, to.padding, t),
      screenMargin: lerpDouble(from.screenMargin, to.screenMargin, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardPopupTheme &&
          other.backgroundColor == backgroundColor &&
          other.textColor == textColor &&
          other.textStyle == textStyle &&
          other.borderRadius == borderRadius &&
          other.highlightColor == highlightColor &&
          other.highlightTextColor == highlightTextColor &&
          other.backdropBlur == backdropBlur &&
          other.gapAboveKey == gapAboveKey &&
          other.shouldHighlightSourceKey == shouldHighlightSourceKey &&
          other.itemScale == itemScale &&
          other.minItemSize == minItemSize &&
          other.padding == padding &&
          other.screenMargin == screenMargin;

  @override
  int get hashCode => Object.hash(
    backgroundColor,
    textColor,
    textStyle,
    borderRadius,
    highlightColor,
    highlightTextColor,
    backdropBlur,
    gapAboveKey,
    shouldHighlightSourceKey,
    itemScale,
    minItemSize,
    padding,
    screenMargin,
  );
}

/// Theme for focused keys (remote/D-pad navigation).
@immutable
final class KeyboardFocusTheme {
  /// Creates a [KeyboardFocusTheme].
  const KeyboardFocusTheme({
    this.keyColor,
    this.highlightColor,
    this.border,
    this.scale,
    this.textStyle,
  });

  /// Background color of a key when focused.
  final Color? keyColor;

  /// Background color of the highlighted alternate when focused.
  final Color? highlightColor;

  /// Border drawn around focused keys.
  final BorderSide? border;

  /// How much a focused key grows, such as 1.05.
  final double? scale;

  /// Text style override for focused keys.
  final TextStyle? textStyle;

  /// Creates a copy of this theme with the given fields replaced.
  KeyboardFocusTheme copyWith({
    Color? keyColor,
    Color? highlightColor,
    BorderSide? border,
    double? scale,
    TextStyle? textStyle,
  }) {
    return KeyboardFocusTheme(
      keyColor: keyColor ?? this.keyColor,
      highlightColor: highlightColor ?? this.highlightColor,
      border: border ?? this.border,
      scale: scale ?? this.scale,
      textStyle: textStyle ?? this.textStyle,
    );
  }

  /// Interpolates between [a] and [b], for a theme animation.
  static KeyboardFocusTheme? lerp(
    KeyboardFocusTheme? a,
    KeyboardFocusTheme? b,
    double t,
  ) {
    if (a == null && b == null) return null;
    final from = a ?? const KeyboardFocusTheme();
    final to = b ?? const KeyboardFocusTheme();
    return KeyboardFocusTheme(
      keyColor: Color.lerp(from.keyColor, to.keyColor, t),
      highlightColor: Color.lerp(from.highlightColor, to.highlightColor, t),
      border: from.border == null && to.border == null
          ? null
          : BorderSide.lerp(
              from.border ?? BorderSide.none,
              to.border ?? BorderSide.none,
              t,
            ),
      scale: lerpDouble(from.scale, to.scale, t),
      textStyle: TextStyle.lerp(from.textStyle, to.textStyle, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardFocusTheme &&
          other.keyColor == keyColor &&
          other.highlightColor == highlightColor &&
          other.border == border &&
          other.scale == scale &&
          other.textStyle == textStyle;

  @override
  int get hashCode =>
      Object.hash(keyColor, highlightColor, border, scale, textStyle);
}

/// Theme for key marks: one [KeyStyle] per [KeyMarkKind].
///
/// A mark's own style is applied on top of its kind's style here.
/// Every preset theme carries one; a theme without one resolves its
/// marks from its accent colour, as [KeyboardTheme.effectiveMark]
/// does.
@immutable
final class KeyboardMarkTheme {
  /// Creates a mark theme.
  const KeyboardMarkTheme({
    required this.selected,
    required this.success,
    required this.warning,
    required this.muted,
  });

  /// The selected mark: the accent colour, as a border and a tint.
  final KeyStyle selected;

  /// The success mark: green, as a border and a tint.
  final KeyStyle success;

  /// The warning mark: amber, as a border and a tint.
  final KeyStyle warning;

  /// The muted mark: the key colour at half opacity.
  final KeyStyle muted;

  /// The style of [kind].
  KeyStyle styleFor(KeyMarkKind kind) => switch (kind) {
    KeyMarkKind.selected => selected,
    KeyMarkKind.success => success,
    KeyMarkKind.warning => warning,
    KeyMarkKind.muted => muted,
  };

  /// Creates a copy of this theme with the given fields replaced.
  KeyboardMarkTheme copyWith({
    KeyStyle? selected,
    KeyStyle? success,
    KeyStyle? warning,
    KeyStyle? muted,
  }) {
    return KeyboardMarkTheme(
      selected: selected ?? this.selected,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      muted: muted ?? this.muted,
    );
  }

  /// Interpolates between [a] and [b], for a theme animation.
  static KeyboardMarkTheme? lerp(
    KeyboardMarkTheme? a,
    KeyboardMarkTheme? b,
    double t,
  ) {
    if (a == null && b == null) return null;
    const empty = KeyboardMarkTheme(
      selected: KeyStyle(),
      success: KeyStyle(),
      warning: KeyStyle(),
      muted: KeyStyle(),
    );
    final from = a ?? empty;
    final to = b ?? empty;
    return KeyboardMarkTheme(
      selected: KeyStyle.lerp(from.selected, to.selected, t),
      success: KeyStyle.lerp(from.success, to.success, t),
      warning: KeyStyle.lerp(from.warning, to.warning, t),
      muted: KeyStyle.lerp(from.muted, to.muted, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardMarkTheme &&
          other.selected == selected &&
          other.success == success &&
          other.warning == warning &&
          other.muted == muted;

  @override
  int get hashCode => Object.hash(selected, success, warning, muted);
}

/// Theme for sensor surfaces such as a touchpad.
///
/// A sensor is a non-key touch area of the layout. Unset fields take their
/// value from the key theme: see [KeyboardTheme.effectiveSensor].
@immutable
final class KeyboardSensorTheme {
  /// Creates a [KeyboardSensorTheme].
  const KeyboardSensorTheme({
    this.backgroundColor,
    this.pressedColor,
    this.border,
    this.borderRadius,
    this.accentColor,
    this.onAccentColor,
    this.controlColor,
    this.trackColor,
    this.markColor,
  });

  /// Background of a resting sensor.
  ///
  /// Defaults to [KeyboardTheme.actionKeyColor], then
  /// [KeyboardTheme.keyColor].
  final Color? backgroundColor;

  /// Background of a sensor while it is touched.
  ///
  /// Defaults to [KeyboardTheme.actionKeyPressedColor], then
  /// [KeyboardTheme.keyPressedColor].
  final Color? pressedColor;

  /// Outline around the sensor. Defaults to [KeyboardTheme.keyBorder].
  final BorderSide? border;

  /// Corner radius of a plain rectangular sensor.
  ///
  /// Defaults to [KeyboardTheme.keyBorderRadius]. A sensor slot with its own
  /// shape is painted through that shape instead.
  final BorderRadiusGeometry? borderRadius;

  /// Colour of what is active: a lit arm, a fill level, a touched finger.
  ///
  /// Defaults to [KeyboardTheme.primaryKeyColor], then
  /// [KeyboardPopupTheme.highlightColor], then [KeyboardTheme.textColor].
  final Color? accentColor;

  /// Colour of marks on top of [accentColor].
  ///
  /// Defaults to [KeyboardTheme.primaryKeyTextColor], or to black or white,
  /// whichever reads better on [accentColor].
  final Color? onAccentColor;

  /// Colour of the raised part a finger moves, such as a stick's cap or the
  /// cross of a D-pad.
  ///
  /// Defaults to [KeyboardTheme.keyColor], lightened in a dark theme.
  final Color? controlColor;

  /// Colour of the recess a control moves in, such as a stick's well.
  ///
  /// Defaults to [backgroundColor], darkened.
  final Color? trackColor;

  /// Colour of resting marks: arrows, ridges and labels.
  ///
  /// Defaults to [KeyboardTheme.textColor] at reduced opacity.
  final Color? markColor;

  /// Creates a copy of this theme with the given fields replaced.
  KeyboardSensorTheme copyWith({
    Color? backgroundColor,
    Color? pressedColor,
    BorderSide? border,
    BorderRadiusGeometry? borderRadius,
    Color? accentColor,
    Color? onAccentColor,
    Color? controlColor,
    Color? trackColor,
    Color? markColor,
  }) {
    return KeyboardSensorTheme(
      backgroundColor: backgroundColor ?? this.backgroundColor,
      pressedColor: pressedColor ?? this.pressedColor,
      border: border ?? this.border,
      borderRadius: borderRadius ?? this.borderRadius,
      accentColor: accentColor ?? this.accentColor,
      onAccentColor: onAccentColor ?? this.onAccentColor,
      controlColor: controlColor ?? this.controlColor,
      trackColor: trackColor ?? this.trackColor,
      markColor: markColor ?? this.markColor,
    );
  }

  /// Interpolates between [a] and [b], for a theme animation.
  static KeyboardSensorTheme lerp(
    KeyboardSensorTheme? a,
    KeyboardSensorTheme? b,
    double t,
  ) {
    if (identical(a, b)) return a ?? b ?? const KeyboardSensorTheme();
    final from = a ?? const KeyboardSensorTheme();
    final to = b ?? const KeyboardSensorTheme();
    return KeyboardSensorTheme(
      backgroundColor: Color.lerp(from.backgroundColor, to.backgroundColor, t),
      pressedColor: Color.lerp(from.pressedColor, to.pressedColor, t),
      border: from.border == null && to.border == null
          ? null
          : BorderSide.lerp(
              from.border ?? BorderSide.none,
              to.border ?? BorderSide.none,
              t,
            ),
      borderRadius: BorderRadiusGeometry.lerp(
        from.borderRadius,
        to.borderRadius,
        t,
      ),
      accentColor: Color.lerp(from.accentColor, to.accentColor, t),
      onAccentColor: Color.lerp(from.onAccentColor, to.onAccentColor, t),
      controlColor: Color.lerp(from.controlColor, to.controlColor, t),
      trackColor: Color.lerp(from.trackColor, to.trackColor, t),
      markColor: Color.lerp(from.markColor, to.markColor, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardSensorTheme &&
          other.backgroundColor == backgroundColor &&
          other.pressedColor == pressedColor &&
          other.border == border &&
          other.borderRadius == borderRadius &&
          other.accentColor == accentColor &&
          other.onAccentColor == onAccentColor &&
          other.controlColor == controlColor &&
          other.trackColor == trackColor &&
          other.markColor == markColor;

  @override
  int get hashCode => Object.hash(
    backgroundColor,
    pressedColor,
    border,
    borderRadius,
    accentColor,
    onAccentColor,
    controlColor,
    trackColor,
    markColor,
  );
}

/// Theme for the plates of key groups.
///
/// A plate is the surface behind a group's members. Unset fields take
/// their value from the key theme: see [KeyboardTheme.effectiveKeyGroup].
@immutable
final class KeyGroupTheme {
  /// Creates a key group theme.
  const KeyGroupTheme({
    this.plateColor,
    this.plateBorder,
    this.plateShadows,
    this.sectorDividerColor,
    this.defaultPadding = 0.1,
  });

  /// Fill of a plate.
  ///
  /// Defaults to the action key colour, darkened a little so the plate
  /// reads against the keyboard background and the keys on it.
  final Color? plateColor;

  /// Outline around a plate. Defaults to [KeyboardTheme.keyBorder].
  final BorderSide? plateBorder;

  /// Shadows below a plate. Defaults to none.
  final List<BoxShadow>? plateShadows;

  /// Colour of the lines between the sectors of a partitioned group,
  /// drawn on its plate where the slices were inset apart.
  ///
  /// Defaults to the key text colour at reduced opacity.
  final Color? sectorDividerColor;

  /// How far a hull or union plate grows when its outline leaves the
  /// padding unset, in group units.
  final double defaultPadding;

  /// Creates a copy of this theme with the given fields replaced.
  KeyGroupTheme copyWith({
    Color? plateColor,
    BorderSide? plateBorder,
    List<BoxShadow>? plateShadows,
    Color? sectorDividerColor,
    double? defaultPadding,
  }) {
    return KeyGroupTheme(
      plateColor: plateColor ?? this.plateColor,
      plateBorder: plateBorder ?? this.plateBorder,
      plateShadows: plateShadows ?? this.plateShadows,
      sectorDividerColor: sectorDividerColor ?? this.sectorDividerColor,
      defaultPadding: defaultPadding ?? this.defaultPadding,
    );
  }

  /// Interpolates between [a] and [b], for a theme animation.
  static KeyGroupTheme lerp(KeyGroupTheme? a, KeyGroupTheme? b, double t) {
    if (identical(a, b)) return a ?? b ?? const KeyGroupTheme();
    final from = a ?? const KeyGroupTheme();
    final to = b ?? const KeyGroupTheme();
    return KeyGroupTheme(
      plateColor: Color.lerp(from.plateColor, to.plateColor, t),
      plateBorder: from.plateBorder == null && to.plateBorder == null
          ? null
          : BorderSide.lerp(
              from.plateBorder ?? BorderSide.none,
              to.plateBorder ?? BorderSide.none,
              t,
            ),
      plateShadows: BoxShadow.lerpList(from.plateShadows, to.plateShadows, t),
      sectorDividerColor: Color.lerp(
        from.sectorDividerColor,
        to.sectorDividerColor,
        t,
      ),
      defaultPadding: lerpDouble(from.defaultPadding, to.defaultPadding, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyGroupTheme &&
          other.plateColor == plateColor &&
          other.plateBorder == plateBorder &&
          listEquals(other.plateShadows, plateShadows) &&
          other.sectorDividerColor == sectorDividerColor &&
          other.defaultPadding == defaultPadding;

  @override
  int get hashCode => Object.hash(
    plateColor,
    plateBorder,
    plateShadows == null ? null : Object.hashAll(plateShadows!),
    sectorDividerColor,
    defaultPadding,
  );
}

/// Theme for the suggestion strip that shares the toolbar slot.
@immutable
final class KeyboardSuggestionTheme {
  /// Creates a suggestion strip theme.
  const KeyboardSuggestionTheme({
    this.backgroundColor,
    this.textColor,
    this.emphasisTextColor,
    this.emphasisBackgroundColor,
    this.textStyle,
    this.emphasisTextStyle,
    this.borderRadius,
  });

  /// Background of the whole strip. Null leaves the keyboard background.
  final Color? backgroundColor;

  /// Color of an ordinary suggestion.
  final Color? textColor;

  /// Color of the emphasized suggestion, the one in the middle.
  final Color? emphasisTextColor;

  /// Background of the emphasized suggestion. Null draws no pill.
  final Color? emphasisBackgroundColor;

  /// Text style of an ordinary suggestion.
  final TextStyle? textStyle;

  /// Text style of the emphasized suggestion.
  final TextStyle? emphasisTextStyle;

  /// Corner radius of a suggestion button. Null uses a small radius.
  final BorderRadiusGeometry? borderRadius;

  /// Creates a copy of this theme with the given fields replaced.
  KeyboardSuggestionTheme copyWith({
    Color? backgroundColor,
    Color? textColor,
    Color? emphasisTextColor,
    Color? emphasisBackgroundColor,
    TextStyle? textStyle,
    TextStyle? emphasisTextStyle,
    BorderRadiusGeometry? borderRadius,
  }) {
    return KeyboardSuggestionTheme(
      backgroundColor: backgroundColor ?? this.backgroundColor,
      textColor: textColor ?? this.textColor,
      emphasisTextColor: emphasisTextColor ?? this.emphasisTextColor,
      emphasisBackgroundColor:
          emphasisBackgroundColor ?? this.emphasisBackgroundColor,
      textStyle: textStyle ?? this.textStyle,
      emphasisTextStyle: emphasisTextStyle ?? this.emphasisTextStyle,
      borderRadius: borderRadius ?? this.borderRadius,
    );
  }

  /// The theme between [a] and [b] at [t], for animated theme changes.
  static KeyboardSuggestionTheme? lerp(
    KeyboardSuggestionTheme? a,
    KeyboardSuggestionTheme? b,
    double t,
  ) {
    if (a == null && b == null) return null;
    return KeyboardSuggestionTheme(
      backgroundColor: Color.lerp(a?.backgroundColor, b?.backgroundColor, t),
      textColor: Color.lerp(a?.textColor, b?.textColor, t),
      emphasisTextColor: Color.lerp(
        a?.emphasisTextColor,
        b?.emphasisTextColor,
        t,
      ),
      emphasisBackgroundColor: Color.lerp(
        a?.emphasisBackgroundColor,
        b?.emphasisBackgroundColor,
        t,
      ),
      textStyle: TextStyle.lerp(a?.textStyle, b?.textStyle, t),
      emphasisTextStyle: TextStyle.lerp(
        a?.emphasisTextStyle,
        b?.emphasisTextStyle,
        t,
      ),
      borderRadius: BorderRadiusGeometry.lerp(
        a?.borderRadius,
        b?.borderRadius,
        t,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardSuggestionTheme &&
          other.backgroundColor == backgroundColor &&
          other.textColor == textColor &&
          other.emphasisTextColor == emphasisTextColor &&
          other.emphasisBackgroundColor == emphasisBackgroundColor &&
          other.textStyle == textStyle &&
          other.emphasisTextStyle == emphasisTextStyle &&
          other.borderRadius == borderRadius;

  @override
  int get hashCode => Object.hash(
    backgroundColor,
    textColor,
    emphasisTextColor,
    emphasisBackgroundColor,
    textStyle,
    emphasisTextStyle,
    borderRadius,
  );
}

/// Motion timings for the keyboard's own animations.
///
/// Every field is nullable: null keeps the built-in timing, so a
/// theme that sets only the feel it cares about (a snappier press, a
/// slower panel) leaves the rest as the presets draw them. The one
/// curve field, [showCurve], defaults to the ease-out cubic the
/// presets use; the key and panel curves stay the presets'.
@immutable
final class KeyboardMotionTheme {
  /// Creates a motion theme; every timing left null keeps its
  /// built-in value.
  const KeyboardMotionTheme({
    this.keyPressDuration,
    this.keyReleaseDuration,
    this.keySlideDuration,
    this.keySlideReturnDuration,
    this.keyPressDepth,
    this.panelOpenDuration,
    this.panelCloseDuration,
    this.keyAreaDuration,
    this.popupShowDuration,
    this.alternatePopupDuration,
    this.barColorDuration,
    this.suggestionSwapDuration,
    this.showDuration,
    this.showCurve,
  });

  /// How long a key takes to sink on press. Defaults to 50ms.
  final Duration? keyPressDuration;

  /// How long a key takes to spring back on release. Defaults to
  /// 220ms.
  final Duration? keyReleaseDuration;

  /// How fast a slid-down label catches up with the finger.
  /// Defaults to 70ms.
  final Duration? keySlideDuration;

  /// How long the label takes to return after a slide-down.
  /// Defaults to 200ms.
  final Duration? keySlideReturnDuration;

  /// How far each edge of a key moves in while pressed, before the
  /// keyboard's scale factor. Defaults to 1.5.
  final double? keyPressDepth;

  /// How long a panel takes to open or replace the keys. Defaults
  /// to 240ms.
  final Duration? panelOpenDuration;

  /// How long closing a panel back to the keys takes. Defaults to
  /// 200ms.
  final Duration? panelCloseDuration;

  /// How long the key area takes to grow or shrink when a taller or
  /// shorter layout comes up. Defaults to 220ms.
  final Duration? keyAreaDuration;

  /// Entrance time of the press preview bubble. Defaults to 45ms.
  final Duration? popupShowDuration;

  /// Entrance time of the long-press alternates popup. Defaults to
  /// 180ms.
  final Duration? alternatePopupDuration;

  /// How long a bar button's fill takes to settle after a press or
  /// selection change. Defaults to 160ms.
  final Duration? barColorDuration;

  /// How long the toolbar and the suggestion strip cross-fade where
  /// they share their slot. Defaults to 180ms.
  final Duration? suggestionSwapDuration;

  /// How long showing and hiding the keyboard takes. Defaults to
  /// 300ms.
  final Duration? showDuration;

  /// The curve of the show and hide animation. Defaults to
  /// [Curves.easeOutCubic].
  final Curve? showCurve;

  /// Creates a copy of this theme with the given fields replaced.
  KeyboardMotionTheme copyWith({
    Duration? keyPressDuration,
    Duration? keyReleaseDuration,
    Duration? keySlideDuration,
    Duration? keySlideReturnDuration,
    double? keyPressDepth,
    Duration? panelOpenDuration,
    Duration? panelCloseDuration,
    Duration? keyAreaDuration,
    Duration? popupShowDuration,
    Duration? alternatePopupDuration,
    Duration? barColorDuration,
    Duration? suggestionSwapDuration,
    Duration? showDuration,
    Curve? showCurve,
  }) {
    return KeyboardMotionTheme(
      keyPressDuration: keyPressDuration ?? this.keyPressDuration,
      keyReleaseDuration: keyReleaseDuration ?? this.keyReleaseDuration,
      keySlideDuration: keySlideDuration ?? this.keySlideDuration,
      keySlideReturnDuration:
          keySlideReturnDuration ?? this.keySlideReturnDuration,
      keyPressDepth: keyPressDepth ?? this.keyPressDepth,
      panelOpenDuration: panelOpenDuration ?? this.panelOpenDuration,
      panelCloseDuration: panelCloseDuration ?? this.panelCloseDuration,
      keyAreaDuration: keyAreaDuration ?? this.keyAreaDuration,
      popupShowDuration: popupShowDuration ?? this.popupShowDuration,
      alternatePopupDuration:
          alternatePopupDuration ?? this.alternatePopupDuration,
      barColorDuration: barColorDuration ?? this.barColorDuration,
      suggestionSwapDuration:
          suggestionSwapDuration ?? this.suggestionSwapDuration,
      showDuration: showDuration ?? this.showDuration,
      showCurve: showCurve ?? this.showCurve,
    );
  }

  /// The theme between [a] and [b] at [t], for animated theme
  /// changes. A field neither side sets stays unset; a field only
  /// one side sets lerps from or to its built-in value.
  static KeyboardMotionTheme? lerp(
    KeyboardMotionTheme? a,
    KeyboardMotionTheme? b,
    double t,
  ) {
    if (a == null && b == null) return null;
    Duration? duration(Duration? x, Duration? y, Duration fallback) {
      if (x == null && y == null) return null;
      return Duration(
        microseconds: lerpDouble(
          (x ?? fallback).inMicroseconds.toDouble(),
          (y ?? fallback).inMicroseconds.toDouble(),
          t,
        )!.round(),
      );
    }

    return KeyboardMotionTheme(
      keyPressDuration: duration(
        a?.keyPressDuration,
        b?.keyPressDuration,
        const Duration(milliseconds: 50),
      ),
      keyReleaseDuration: duration(
        a?.keyReleaseDuration,
        b?.keyReleaseDuration,
        const Duration(milliseconds: 220),
      ),
      keySlideDuration: duration(
        a?.keySlideDuration,
        b?.keySlideDuration,
        const Duration(milliseconds: 70),
      ),
      keySlideReturnDuration: duration(
        a?.keySlideReturnDuration,
        b?.keySlideReturnDuration,
        const Duration(milliseconds: 200),
      ),
      keyPressDepth: a?.keyPressDepth == null && b?.keyPressDepth == null
          ? null
          : lerpDouble(a?.keyPressDepth ?? 1.5, b?.keyPressDepth ?? 1.5, t),
      panelOpenDuration: duration(
        a?.panelOpenDuration,
        b?.panelOpenDuration,
        const Duration(milliseconds: 240),
      ),
      panelCloseDuration: duration(
        a?.panelCloseDuration,
        b?.panelCloseDuration,
        const Duration(milliseconds: 200),
      ),
      keyAreaDuration: duration(
        a?.keyAreaDuration,
        b?.keyAreaDuration,
        const Duration(milliseconds: 220),
      ),
      popupShowDuration: duration(
        a?.popupShowDuration,
        b?.popupShowDuration,
        const Duration(milliseconds: 45),
      ),
      alternatePopupDuration: duration(
        a?.alternatePopupDuration,
        b?.alternatePopupDuration,
        const Duration(milliseconds: 180),
      ),
      barColorDuration: duration(
        a?.barColorDuration,
        b?.barColorDuration,
        const Duration(milliseconds: 160),
      ),
      suggestionSwapDuration: duration(
        a?.suggestionSwapDuration,
        b?.suggestionSwapDuration,
        const Duration(milliseconds: 180),
      ),
      showDuration: duration(
        a?.showDuration,
        b?.showDuration,
        const Duration(milliseconds: 300),
      ),
      showCurve: a?.showCurve == null && b?.showCurve == null
          ? null
          : (t < 0.5
                ? (a?.showCurve ?? Curves.easeOutCubic)
                : (b?.showCurve ?? Curves.easeOutCubic)),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardMotionTheme &&
          other.keyPressDuration == keyPressDuration &&
          other.keyReleaseDuration == keyReleaseDuration &&
          other.keySlideDuration == keySlideDuration &&
          other.keySlideReturnDuration == keySlideReturnDuration &&
          other.keyPressDepth == keyPressDepth &&
          other.panelOpenDuration == panelOpenDuration &&
          other.panelCloseDuration == panelCloseDuration &&
          other.keyAreaDuration == keyAreaDuration &&
          other.popupShowDuration == popupShowDuration &&
          other.alternatePopupDuration == alternatePopupDuration &&
          other.barColorDuration == barColorDuration &&
          other.suggestionSwapDuration == suggestionSwapDuration &&
          other.showDuration == showDuration &&
          other.showCurve == showCurve;

  @override
  int get hashCode => Object.hashAll([
    keyPressDuration,
    keyReleaseDuration,
    keySlideDuration,
    keySlideReturnDuration,
    keyPressDepth,
    panelOpenDuration,
    panelCloseDuration,
    keyAreaDuration,
    popupShowDuration,
    alternatePopupDuration,
    barColorDuration,
    suggestionSwapDuration,
    showDuration,
    showCurve,
  ]);
}

/// The Material 3 color roles a Material keyboard theme is built from.
///
/// A host app fills this from its own color scheme — in a Material app,
/// from `Theme.of(context).colorScheme` — and passes it to
/// [KeyboardTheme.fromMaterialColors], so the keyboard matches the app
/// around it. The field names are the scheme's role names.
@immutable
final class KeyboardMaterialColors {
  /// Creates material colors from the given `ColorScheme` roles.
  const KeyboardMaterialColors({
    required this.primary,
    required this.onPrimary,
    required this.secondaryContainer,
    required this.onSecondaryContainer,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.outline,
    required this.surfaceContainerLowest,
    required this.surfaceContainerLow,
    required this.surfaceContainer,
    required this.surfaceContainerHigh,
    required this.surfaceContainerHighest,
  });

  /// The scheme's primary color: the Enter key and popup highlights.
  final Color primary;

  /// Text and icons on [primary].
  final Color onPrimary;

  /// Fill of a toggled-on action key, such as Shift or Caps Lock.
  final Color secondaryContainer;

  /// Text and icons on [secondaryContainer].
  final Color onSecondaryContainer;

  /// Key labels and icons.
  final Color onSurface;

  /// Action-key labels, quieter than [onSurface].
  final Color onSurfaceVariant;

  /// Outlines, such as the border of a focused key.
  final Color outline;

  /// The lightest surface step: resting keys in a light theme, and the
  /// keyboard background in a dark theme.
  final Color surfaceContainerLowest;

  /// One step above [surfaceContainerLowest]: the keyboard background in
  /// a light theme, resting keys in a dark theme.
  final Color surfaceContainerLow;

  /// The middle surface step: a pressed key, and the hover fill.
  final Color surfaceContainer;

  /// One step above [surfaceContainer]: action keys at rest.
  final Color surfaceContainerHigh;

  /// The darkest surface step in a light theme (the lightest in a dark
  /// one): action keys while pressed, and the dark popup background.
  final Color surfaceContainerHighest;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardMaterialColors &&
          other.primary == primary &&
          other.onPrimary == onPrimary &&
          other.secondaryContainer == secondaryContainer &&
          other.onSecondaryContainer == onSecondaryContainer &&
          other.onSurface == onSurface &&
          other.onSurfaceVariant == onSurfaceVariant &&
          other.outline == outline &&
          other.surfaceContainerLowest == surfaceContainerLowest &&
          other.surfaceContainerLow == surfaceContainerLow &&
          other.surfaceContainer == surfaceContainer &&
          other.surfaceContainerHigh == surfaceContainerHigh &&
          other.surfaceContainerHighest == surfaceContainerHighest;

  @override
  int get hashCode => Object.hashAll(<Object?>[
    primary,
    onPrimary,
    secondaryContainer,
    onSecondaryContainer,
    onSurface,
    onSurfaceVariant,
    outline,
    surfaceContainerLowest,
    surfaceContainerLow,
    surfaceContainer,
    surfaceContainerHigh,
    surfaceContainerHighest,
  ]);
}

/// How a keyboard case fits the space it is given.
///
/// A minor release may add values: end a `switch` with a default case.
enum KeyboardCaseFit {
  /// The case hugs the keys and their padding. The space beside it shows
  /// the board's background.
  keys,

  /// The case fills the available width, as a keyboard's body does.
  width,
}

/// How the case around a keyboard's key area is drawn.
///
/// A case is the body a keyboard sits in: a decorated rectangle around the
/// key area only, with its own padding between its edge and the keys. The
/// toolbar, suggestions, panels and footer stay outside it.
///
/// ```dart
/// KeyboardTheme.materialLight.copyWith(
///   board: KeyboardTheme.materialLight.board.copyWith(
///     caseTheme: KeyboardCaseTheme.physical(),
///   ),
/// )
/// ```
@immutable
final class KeyboardCaseTheme {
  /// Creates a case with no decoration and no padding.
  const KeyboardCaseTheme({
    this.decoration,
    this.padding = EdgeInsets.zero,
    this.fit,
    this.plate,
  });

  /// A physical keyboard case: a subtly rounded body with a soft shadow and
  /// a plate under the keys, sized for [KeycapStyle.sculpted] caps.
  ///
  /// [color] is the case's body colour; null picks an anodised silver in
  /// light mode and a graphite in dark mode. [brightness] decides the plate,
  /// border and shadow that go with it. [fit] is left to the widget that
  /// shows the keyboard when null.
  factory KeyboardCaseTheme.physical({
    Color? color,
    Brightness brightness = Brightness.light,
    EdgeInsets padding = const EdgeInsets.all(14),
    KeyboardCaseFit? fit,
  }) {
    final isDark = brightness == Brightness.dark;
    final base =
        color ?? (isDark ? const Color(0xFF30353C) : const Color(0xFFB8BDC6));
    final hsl = HSLColor.fromColor(base);
    Color tone(double delta) =>
        hsl.withLightness((hsl.lightness + delta).clamp(0.0, 1.0)).toColor();
    final top = tone(0.05);
    final bottom = tone(-0.06);
    final plateTop = isDark ? const Color(0xFF101214) : const Color(0xFF8F949D);
    final plateBottom = isDark
        ? const Color(0xFF1A1D21)
        : const Color(0xFFA0A5AE);
    return KeyboardCaseTheme(
      padding: padding,
      fit: fit,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [top, base, bottom],
          stops: const [0, 0.45, 1],
        ),
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        border: Border.all(
          color: isDark ? const Color(0x33FFFFFF) : const Color(0x24000000),
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? const Color(0xB3000000) : const Color(0x40000000),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      plate: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [plateTop, plateBottom],
        ),
        borderRadius: const BorderRadius.all(Radius.circular(8)),
        border: Border.all(
          color: isDark ? const Color(0xFF2B2F35) : const Color(0xFF83878F),
        ),
      ),
    );
  }

  /// The case itself: colour, gradient, image, border, shadow or any other
  /// [Decoration]. Null draws nothing.
  final Decoration? decoration;

  /// The space between the case's edge and the keys.
  final EdgeInsets padding;

  /// How the case fits the space it is given. Null takes the default of the
  /// widget showing the keyboard: [KeyboardCaseFit.width] for a phone
  /// keyboard and [KeyboardCaseFit.keys] for a keymap view.
  final KeyboardCaseFit? fit;

  /// An optional decoration right under the keys, drawn inside the case's
  /// padding and behind the key area. A keyboard's plate shows through the
  /// gaps between keys.
  final Decoration? plate;

  /// A copy with the given fields replaced.
  ///
  /// [decoration], [fit] and [plate] may be cleared by passing null:
  /// omitted arguments keep the current value, an explicit null clears.
  KeyboardCaseTheme copyWith({
    Object? decoration = _unset,
    EdgeInsets? padding,
    Object? fit = _unset,
    Object? plate = _unset,
  }) {
    return KeyboardCaseTheme(
      decoration: identical(decoration, _unset)
          ? this.decoration
          : decoration as Decoration?,
      padding: padding ?? this.padding,
      fit: identical(fit, _unset) ? this.fit : fit as KeyboardCaseFit?,
      plate: identical(plate, _unset) ? this.plate : plate as Decoration?,
    );
  }

  /// Interpolates between [a] and [b], for a theme animation.
  static KeyboardCaseTheme lerp(
    KeyboardCaseTheme? a,
    KeyboardCaseTheme? b,
    double t,
  ) {
    if (identical(a, b)) return a ?? b ?? const KeyboardCaseTheme();
    final from = a ?? const KeyboardCaseTheme();
    final to = b ?? const KeyboardCaseTheme();
    if (t <= 0) return from;
    if (t >= 1) return to;
    return KeyboardCaseTheme(
      decoration: Decoration.lerp(from.decoration, to.decoration, t),
      padding: EdgeInsets.lerp(from.padding, to.padding, t)!,
      fit: t < 0.5 ? from.fit : to.fit,
      plate: Decoration.lerp(from.plate, to.plate, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardCaseTheme &&
          other.decoration == decoration &&
          other.padding == padding &&
          other.fit == fit &&
          other.plate == plate;

  @override
  int get hashCode => Object.hash(decoration, padding, fit, plate);
}

/// The board a keyboard is drawn on: its background, its padding and the
/// case around its key area.
@immutable
final class KeyboardBoardTheme {
  /// Creates a board theme.
  const KeyboardBoardTheme({
    required this.backgroundColor,
    this.outerBackgroundColor,
    this.padding = EdgeInsets.zero,
    this.caseTheme = const KeyboardCaseTheme(),
  });

  /// Background colour of the board, outside the case.
  final Color backgroundColor;

  /// Background colour of the full-width strip outside
  /// `StretchedKeyboardSizing.maxWidth`. Null takes a tonal shade of
  /// [backgroundColor].
  final Color? outerBackgroundColor;

  /// Inset padding around the keyboard's rows, inside [backgroundColor].
  ///
  /// It is applied inside the case's decoration too: the case wraps the
  /// padded key area, so this padding adds to the inset between the case's
  /// edge and the keys.
  final EdgeInsets padding;

  /// The case around the key area.
  final KeyboardCaseTheme caseTheme;

  /// A copy with the given fields replaced.
  ///
  /// [outerBackgroundColor] may be cleared by passing null: an omitted
  /// argument keeps the current value, an explicit null clears.
  KeyboardBoardTheme copyWith({
    Color? backgroundColor,
    Object? outerBackgroundColor = _unset,
    EdgeInsets? padding,
    KeyboardCaseTheme? caseTheme,
  }) {
    return KeyboardBoardTheme(
      backgroundColor: backgroundColor ?? this.backgroundColor,
      outerBackgroundColor: identical(outerBackgroundColor, _unset)
          ? this.outerBackgroundColor
          : outerBackgroundColor as Color?,
      padding: padding ?? this.padding,
      caseTheme: caseTheme ?? this.caseTheme,
    );
  }

  /// Interpolates between [a] and [b], for a theme animation.
  static KeyboardBoardTheme lerp(
    KeyboardBoardTheme a,
    KeyboardBoardTheme b,
    double t,
  ) {
    if (identical(a, b)) return a;
    if (t <= 0) return a;
    if (t >= 1) return b;
    return KeyboardBoardTheme(
      backgroundColor: Color.lerp(a.backgroundColor, b.backgroundColor, t)!,
      outerBackgroundColor: Color.lerp(
        a.outerBackgroundColor,
        b.outerBackgroundColor,
        t,
      ),
      padding: EdgeInsets.lerp(a.padding, b.padding, t)!,
      caseTheme: KeyboardCaseTheme.lerp(a.caseTheme, b.caseTheme, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardBoardTheme &&
          other.backgroundColor == backgroundColor &&
          other.outerBackgroundColor == outerBackgroundColor &&
          other.padding == padding &&
          other.caseTheme == caseTheme;

  @override
  int get hashCode =>
      Object.hash(backgroundColor, outerBackgroundColor, padding, caseTheme);
}

/// How a `LayeredKeyboard` looks.
///
/// Pick a preset from `KeyboardTheme`, derive one from your app's colors with
/// [KeyboardTheme.fromMaterialColors], [KeyboardTheme.fromSeed] or
/// [KeyboardTheme.fromPalette], or set every field yourself.
@immutable
final class KeyboardTheme {
  /// Creates a [KeyboardTheme].
  const KeyboardTheme({
    required this.board,
    required this.keyColor,
    required this.keyPressedColor,
    required this.textColor,
    this.actionKeyColor,
    this.actionKeyPressedColor,
    this.actionKeyActiveColor,
    this.actionKeyTextColor,
    this.actionKeyActiveTextColor,
    this.primaryKeyColor,
    this.primaryKeyPressedColor,
    this.primaryKeyTextColor,
    this.keyBorderRadius = const BorderRadius.all(Radius.circular(8)),
    this.actionKeyBorderRadius,
    this.primaryKeyBorderRadius,
    this.layerKeyBorderRadius,
    this.keySpacing = 8.0,
    this.horizontalKeySpacing,
    this.verticalKeySpacing,
    this.keycap = const FlatKeycap(),
    this.hoverColor,
    this.keyTextStyle,
    this.hintTextStyle,
    this.keyPadding = const EdgeInsets.all(8),
    this.keyHeight = 52.0,
    this.iconColor,
    this.actionIconColor,
    this.spacebarLabelColor,
    this.hintColor,
    this.hintFontSize,
    this.shouldScaleHintWithKey = false,
    this.legendLayout = const KeyLegendLayout.phone(),
    this.captionColor,
    this.captionFontSize,
    this.modifierActiveColor,
    this.keyBorder,
    this.popup,
    this.focus,
    this.sensor,
    this.suggestion,
    this.motion,
    this.mark,
    this.keyGroup,
    this.extensions = const {},
  });

  /// Builds a Material theme from the host app's scheme [colors].
  ///
  /// The shape, spacing and elevation are the Material presets'
  /// (`KeyboardTheme.materialLight` and `materialDark`); only the colors
  /// come from [colors], mapped by role. Pressed primary keys are
  /// [colors]' primary darkened a little, as no role covers them.
  factory KeyboardTheme.fromMaterialColors(
    KeyboardMaterialColors colors, {
    required Brightness brightness,
  }) {
    final isDark = brightness == Brightness.dark;
    Color shiftLightness(Color c, double delta) {
      final hsl = HSLColor.fromColor(c);
      return hsl
          .withLightness((hsl.lightness + delta).clamp(0.0, 1.0))
          .toColor();
    }

    return KeyboardTheme(
      board: KeyboardBoardTheme(
        backgroundColor: isDark
            ? colors.surfaceContainerLowest
            : colors.surfaceContainerLow,
      ),
      keyColor: isDark
          ? colors.surfaceContainerLow
          : colors.surfaceContainerLowest,
      keyPressedColor: isDark
          ? colors.surfaceContainer
          : colors.surfaceContainerLow,
      textColor: colors.onSurface,
      actionKeyColor: colors.surfaceContainerHigh,
      actionKeyPressedColor: colors.surfaceContainerHighest,
      actionKeyActiveColor: colors.secondaryContainer,
      actionKeyTextColor: colors.onSurfaceVariant,
      actionKeyActiveTextColor: colors.onSecondaryContainer,
      primaryKeyColor: colors.primary,
      primaryKeyPressedColor: shiftLightness(
        colors.primary,
        isDark ? -0.10 : -0.08,
      ),
      primaryKeyTextColor: colors.onPrimary,
      keyBorderRadius: const BorderRadius.all(Radius.circular(6)),
      keySpacing: 4.4,
      horizontalKeySpacing: 4.4,
      verticalKeySpacing: 10.0,
      keycap: FlatKeycap(
        elevation: isDark ? 0.0 : 1.0,
        shadow: isDark ? KeyShadowStyle.none : KeyShadowStyle.keycapLip,
      ),
      hoverColor: colors.surfaceContainer,
      keyPadding: const EdgeInsets.all(4),
      keyHeight: 52.0,
      iconColor: colors.onSurface,
      actionIconColor: colors.onSurfaceVariant,
      popup: KeyboardPopupTheme(
        backgroundColor: isDark
            ? colors.surfaceContainerHighest
            : colors.surfaceContainerLowest,
        textColor: colors.onSurface,
        highlightColor: colors.primary,
        highlightTextColor: colors.onPrimary,
      ),
      focus: KeyboardFocusTheme(
        keyColor: colors.secondaryContainer,
        border: BorderSide(color: colors.outline, width: 2),
        scale: 1.05,
      ),
      mark: KeyboardMarkTheme(
        selected: KeyStyle(
          color: colors.primary.withValues(alpha: 0.18),
          border: BorderSide(color: colors.primary, width: 2),
        ),
        success: KeyStyle(
          color: (isDark ? const Color(0xFF81C784) : const Color(0xFF1E8E3E))
              .withValues(alpha: 0.18),
          border: BorderSide(
            color: isDark ? const Color(0xFF81C784) : const Color(0xFF1E8E3E),
            width: 2,
          ),
        ),
        warning: KeyStyle(
          color: (isDark ? const Color(0xFFFFB74D) : const Color(0xFFE37400))
              .withValues(alpha: 0.18),
          border: BorderSide(
            color: isDark ? const Color(0xFFFFB74D) : const Color(0xFFE37400),
            width: 2,
          ),
        ),
        muted: KeyStyle(
          color:
              (isDark
                      ? colors.surfaceContainerLow
                      : colors.surfaceContainerLowest)
                  .withValues(alpha: 0.5),
        ),
      ),
    );
  }

  /// Derives a Material theme from [seedColor], in the style of Material 3.
  ///
  /// The seed's hue drives a generated set of scheme roles (see
  /// [KeyboardMaterialColors]), so different seeds give different themes
  /// with the Material presets' shape and spacing.
  factory KeyboardTheme.fromSeed({
    required Color seedColor,
    Brightness brightness = Brightness.light,
  }) {
    final hsl = HSLColor.fromColor(seedColor);
    final hue = hsl.hue;
    final sat = hsl.saturation.clamp(0.15, 0.75);
    final isDark = brightness == Brightness.dark;
    Color tone(double lightness, double saturation) => HSLColor.fromAHSL(
      1.0,
      hue,
      saturation.clamp(0.0, 1.0),
      lightness,
    ).toColor();

    final neutral = (sat * 0.18).clamp(0.04, 0.18);
    final colors = isDark
        ? KeyboardMaterialColors(
            primary: tone(0.72, (sat * 0.75).clamp(0.35, 0.80)),
            onPrimary: tone(0.14, (sat * 0.60).clamp(0.25, 0.65)),
            secondaryContainer: tone(0.35, (sat * 0.55).clamp(0.25, 0.60)),
            onSecondaryContainer: tone(0.92, (sat * 0.65).clamp(0.30, 0.70)),
            onSurface: tone(0.92, 0.08),
            onSurfaceVariant: tone(0.78, 0.10),
            outline: tone(0.62, 0.12),
            surfaceContainerLowest: tone(0.07, neutral),
            surfaceContainerLow: tone(0.13, neutral),
            surfaceContainer: tone(0.19, neutral + 0.02),
            surfaceContainerHigh: tone(0.25, neutral + 0.04),
            surfaceContainerHighest: tone(0.32, neutral + 0.06),
          )
        : KeyboardMaterialColors(
            primary: tone(0.42, (sat * 0.85).clamp(0.40, 0.85)),
            onPrimary: const Color(0xFFFFFFFF),
            secondaryContainer: tone(0.82, (sat * 0.70).clamp(0.30, 0.75)),
            onSecondaryContainer: tone(0.16, (sat * 0.65).clamp(0.30, 0.70)),
            onSurface: tone(0.12, 0.10),
            onSurfaceVariant: tone(0.30, 0.12),
            outline: tone(0.50, 0.14),
            surfaceContainerLowest: tone(0.99, neutral * 0.6),
            surfaceContainerLow: tone(0.93, (sat * 0.28).clamp(0.05, 0.25)),
            surfaceContainer: tone(0.90, (sat * 0.30).clamp(0.06, 0.26)),
            surfaceContainerHigh: tone(0.86, (sat * 0.35).clamp(0.10, 0.32)),
            surfaceContainerHighest: tone(0.77, (sat * 0.40).clamp(0.12, 0.38)),
          );
    return KeyboardTheme.fromMaterialColors(colors, brightness: brightness);
  }

  /// Builds a theme from a palette of surface and accent colors.
  factory KeyboardTheme.fromPalette({
    required Color primary,
    required Color onPrimary,
    required Color surface,
    required Color surfaceContainer,
    required Color keySurface,
    required Color onSurface,
    Color? secondaryContainer,
    Color? onSecondaryContainer,
    Color? keyPressedColor,
    Color? actionKeyPressedColor,
    Color? primaryKeyPressedColor,
    Brightness brightness = Brightness.light,
  }) {
    final isDark = brightness == Brightness.dark;
    Color shiftLightness(Color c, double delta) {
      final h = HSLColor.fromColor(c);
      return h.withLightness((h.lightness + delta).clamp(0.0, 1.0)).toColor();
    }

    final resolvedKeyPressed =
        keyPressedColor ?? shiftLightness(keySurface, isDark ? 0.10 : -0.10);
    final resolvedActionPressed =
        actionKeyPressedColor ??
        shiftLightness(surfaceContainer, isDark ? 0.10 : -0.10);
    final resolvedPrimaryPressed =
        primaryKeyPressedColor ??
        shiftLightness(primary, isDark ? -0.10 : -0.08);
    final resolvedActive =
        secondaryContainer ?? primary.withValues(alpha: 0.25);
    final resolvedActiveText = onSecondaryContainer ?? onSurface;

    return KeyboardTheme(
      board: KeyboardBoardTheme(
        backgroundColor: surface,
        padding: const EdgeInsets.symmetric(vertical: 6),
      ),
      keyColor: keySurface,
      keyPressedColor: resolvedKeyPressed,
      textColor: onSurface,
      actionKeyColor: surfaceContainer,
      actionKeyPressedColor: resolvedActionPressed,
      actionKeyActiveColor: resolvedActive,
      actionKeyTextColor: onSurface,
      actionKeyActiveTextColor: resolvedActiveText,
      primaryKeyColor: primary,
      primaryKeyPressedColor: resolvedPrimaryPressed,
      primaryKeyTextColor: onPrimary,
      keyBorderRadius: const BorderRadius.all(Radius.circular(6)),
      keySpacing: 4.4,
      horizontalKeySpacing: 4.4,
      verticalKeySpacing: 9.0,
      keycap: FlatKeycap(
        elevation: isDark ? 0.0 : 1.0,
        shadow: isDark ? KeyShadowStyle.none : KeyShadowStyle.keycapLip,
      ),
      keyPadding: const EdgeInsets.all(4),
      keyHeight: 52.0,
      iconColor: onSurface,
      actionIconColor: onSurface,
      popup: KeyboardPopupTheme(
        backgroundColor: keySurface,
        textColor: onSurface,
        highlightColor: primary,
        highlightTextColor: onPrimary,
      ),
      focus: KeyboardFocusTheme(
        keyColor: resolvedKeyPressed,
        border: BorderSide(color: primary, width: 2),
        scale: 1.05,
      ),
      mark: KeyboardMarkTheme(
        selected: KeyStyle(
          color: primary.withValues(alpha: 0.18),
          border: BorderSide(color: primary, width: 2),
        ),
        success: KeyStyle(
          color: (isDark ? const Color(0xFF81C784) : const Color(0xFF1E8E3E))
              .withValues(alpha: 0.18),
          border: BorderSide(
            color: isDark ? const Color(0xFF81C784) : const Color(0xFF1E8E3E),
            width: 2,
          ),
        ),
        warning: KeyStyle(
          color: (isDark ? const Color(0xFFFFB74D) : const Color(0xFFE37400))
              .withValues(alpha: 0.18),
          border: BorderSide(
            color: isDark ? const Color(0xFFFFB74D) : const Color(0xFFE37400),
            width: 2,
          ),
        ),
        muted: KeyStyle(color: keySurface.withValues(alpha: 0.5)),
      ),
    );
  }

  /// The physical look: a keyboard that looks like the board on a desk.
  ///
  /// It starts from the Material preset for [brightness] and sets the
  /// parts that make a keyboard look physical: printed legends in a
  /// [KeyLegendLayout.stacked] layout, a [SculptedKeycap], and a
  /// [KeyboardCaseTheme.physical] case that hugs the keys.
  ///
  /// Every part can be replaced: [base] for the whole theme, and
  /// [legendLayout], [keycap] and [caseTheme] for one part each.
  /// [brightness] picks the preset the case's tone matches when [base] or
  /// [caseTheme] is not given.
  factory KeyboardTheme.physical({
    Brightness brightness = Brightness.light,
    KeyboardTheme? base,
    KeyLegendLayout? legendLayout,
    KeycapStyle? keycap,
    KeyboardCaseTheme? caseTheme,
  }) {
    final theme =
        base ?? (brightness == Brightness.dark ? materialDark : materialLight);
    return theme.copyWith(
      legendLayout: legendLayout ?? const KeyLegendLayout.stacked(),
      keycap: keycap ?? const SculptedKeycap(),
      board: theme.board.copyWith(
        caseTheme:
            caseTheme ??
            KeyboardCaseTheme.physical(
              brightness: brightness,
              fit: KeyboardCaseFit.keys,
            ),
      ),
    );
  }

  /// The light Material theme: Gboard's colors and spacing, with
  /// square-cornered Enter and layer keys.
  ///
  /// The horizontal key spacing is Gboard's 1.1% of the keyboard width, so keys
  /// sit where its users expect them.
  static const KeyboardTheme materialLight = KeyboardTheme(
    board: KeyboardBoardTheme(backgroundColor: Color(0xFFECEEF4)),
    keyColor: Color(0xFFFFFFFF),
    keyPressedColor: Color(0xFFDFE3EB),
    textColor: Color(0xFF202124),
    actionKeyColor: Color(0xFFD5DAE4),
    actionKeyPressedColor: Color(0xFFC0C7D4),
    actionKeyActiveColor: Color(0xFFBED3FA),
    actionKeyActiveTextColor: Color(0xFF174EA6),
    primaryKeyColor: Color(0xFF1A73E8),
    primaryKeyPressedColor: Color(0xFF1557B0),
    primaryKeyTextColor: Color(0xFFFFFFFF),
    keyBorderRadius: BorderRadius.all(Radius.circular(6)),
    keySpacing: 4.4,
    horizontalKeySpacing: 4.4,
    verticalKeySpacing: 10.0,
    keycap: FlatKeycap(elevation: 1.0),
    hoverColor: Color(0xFFEEF0F3),
    keyPadding: EdgeInsets.all(4),
    keyHeight: 52.0,
    iconColor: Color(0xFF202124),
    actionIconColor: Color(0xFF3C4043),
    popup: KeyboardPopupTheme(
      backgroundColor: Color(0xFFFFFFFF),
      textColor: Color(0xFF202124),
      highlightColor: Color(0xFF1A73E8),
      highlightTextColor: Color(0xFFFFFFFF),
    ),
    mark: KeyboardMarkTheme(
      selected: KeyStyle(
        color: Color(0x2E1A73E8),
        border: BorderSide(color: Color(0xFF1A73E8), width: 2),
      ),
      success: KeyStyle(
        color: Color(0x2E1E8E3E),
        border: BorderSide(color: Color(0xFF1E8E3E), width: 2),
      ),
      warning: KeyStyle(
        color: Color(0x2EE37400),
        border: BorderSide(color: Color(0xFFE37400), width: 2),
      ),
      muted: KeyStyle(color: Color(0x80FFFFFF)),
    ),
  );

  /// The dark Material theme: Gboard's colors and spacing, with
  /// square-cornered Enter and layer keys.
  ///
  /// The horizontal key spacing is Gboard's 1.1% of the keyboard width, so keys
  /// sit where its users expect them.
  static const KeyboardTheme materialDark = KeyboardTheme(
    board: KeyboardBoardTheme(backgroundColor: Color(0xFF17191C)),
    keyColor: Color(0xFF2D3136),
    keyPressedColor: Color(0xFF42474E),
    textColor: Color(0xFFECEFF1),
    actionKeyColor: Color(0xFF3B4047),
    actionKeyPressedColor: Color(0xFF50565F),
    actionKeyActiveColor: Color(0xFF3D5578),
    actionKeyActiveTextColor: Color(0xFFD2E3FC),
    primaryKeyColor: Color(0xFF8AB4F8),
    primaryKeyPressedColor: Color(0xFF669DF6),
    primaryKeyTextColor: Color(0xFF17263C),
    keyBorderRadius: BorderRadius.all(Radius.circular(6)),
    keySpacing: 4.4,
    horizontalKeySpacing: 4.4,
    verticalKeySpacing: 10.0,
    keycap: FlatKeycap(elevation: 0.0, shadow: KeyShadowStyle.none),
    hoverColor: Color(0xFF3A3F46),
    keyPadding: EdgeInsets.all(4),
    keyHeight: 52.0,
    iconColor: Color(0xFFECEFF1),
    actionIconColor: Color(0xFFE0E3E7),
    popup: KeyboardPopupTheme(
      backgroundColor: Color(0xFF3F444A),
      textColor: Color(0xFFECEFF1),
      highlightColor: Color(0xFF8AB4F8),
      highlightTextColor: Color(0xFF17263C),
    ),
    mark: KeyboardMarkTheme(
      selected: KeyStyle(
        color: Color(0x2E8AB4F8),
        border: BorderSide(color: Color(0xFF8AB4F8), width: 2),
      ),
      success: KeyStyle(
        color: Color(0x2E81C784),
        border: BorderSide(color: Color(0xFF81C784), width: 2),
      ),
      warning: KeyStyle(
        color: Color(0x2EFFB74D),
        border: BorderSide(color: Color(0xFFFFB74D), width: 2),
      ),
      muted: KeyStyle(color: Color(0x802D3136)),
    ),
  );

  /// A light theme in the style of the iOS keyboard.
  static const KeyboardTheme iosLight = KeyboardTheme(
    board: KeyboardBoardTheme(backgroundColor: Color(0xFFD1D3D9)),
    keyColor: Color(0xFFFFFFFF),
    keyPressedColor: Color(0xFFACB0B8),
    textColor: Color(0xFF000000),
    actionKeyColor: Color(0xFFACB0B8),
    actionKeyPressedColor: Color(0xFF8E939B),
    actionKeyActiveColor: Color(0xFFFFFFFF),
    actionKeyActiveTextColor: Color(0xFF000000),
    primaryKeyColor: Color(0xFF007AFF),
    primaryKeyPressedColor: Color(0xFF005EC4),
    primaryKeyTextColor: Color(0xFFFFFFFF),
    keyBorderRadius: BorderRadius.all(Radius.circular(5)),
    keySpacing: 6.0,
    horizontalKeySpacing: 6.0,
    verticalKeySpacing: 10.0,
    keycap: FlatKeycap(elevation: 1.0),
    hoverColor: Color(0xFFD6D8DC),
    keyPadding: EdgeInsets.all(2),
    keyHeight: 52.0,
    iconColor: Color(0xFF000000),
    actionIconColor: Color(0xFF000000),
    popup: KeyboardPopupTheme(
      backgroundColor: Color(0xCCFFFFFF),
      textColor: Color(0xFF000000),
      borderRadius: BorderRadius.all(Radius.circular(10)),
      highlightColor: Color(0xFFD1D3D9),
      highlightTextColor: Color(0xFF000000),
      backdropBlur: 16.0,
    ),
    focus: KeyboardFocusTheme(
      keyColor: Color(0xFFBEC2C8),
      border: BorderSide(color: Color(0xFF007AFF), width: 2),
      scale: 1.05,
    ),
    mark: KeyboardMarkTheme(
      selected: KeyStyle(
        color: Color(0x2E007AFF),
        border: BorderSide(color: Color(0xFF007AFF), width: 2),
      ),
      success: KeyStyle(
        color: Color(0x2E34C759),
        border: BorderSide(color: Color(0xFF34C759), width: 2),
      ),
      warning: KeyStyle(
        color: Color(0x2EFF9500),
        border: BorderSide(color: Color(0xFFFF9500), width: 2),
      ),
      muted: KeyStyle(color: Color(0x80FFFFFF)),
    ),
  );

  /// A dark theme in the style of the iOS keyboard.
  static const KeyboardTheme iosDark = KeyboardTheme(
    board: KeyboardBoardTheme(backgroundColor: Color(0xFF161618)),
    keyColor: Color(0xFF3B3B3D),
    keyPressedColor: Color(0xFF5A5A5E),
    textColor: Color(0xFFFFFFFF),
    actionKeyColor: Color(0xFF262628),
    actionKeyPressedColor: Color(0xFF3E3E42),
    actionKeyActiveColor: Color(0xFFFFFFFF),
    actionKeyActiveTextColor: Color(0xFF000000),
    primaryKeyColor: Color(0xFF0A84FF),
    primaryKeyPressedColor: Color(0xFF006AE0),
    primaryKeyTextColor: Color(0xFFFFFFFF),
    keyBorderRadius: BorderRadius.all(Radius.circular(5)),
    keySpacing: 6.0,
    horizontalKeySpacing: 6.0,
    verticalKeySpacing: 10.0,
    keycap: FlatKeycap(elevation: 0.0, shadow: KeyShadowStyle.none),
    hoverColor: Color(0xFF4A4A4E),
    keyPadding: EdgeInsets.all(2),
    keyHeight: 52.0,
    iconColor: Color(0xFFFFFFFF),
    actionIconColor: Color(0xFFFFFFFF),
    popup: KeyboardPopupTheme(
      backgroundColor: Color(0xCC333333),
      textColor: Color(0xFFFFFFFF),
      borderRadius: BorderRadius.all(Radius.circular(10)),
      highlightColor: Color(0xFF555555),
      highlightTextColor: Color(0xFFFFFFFF),
      backdropBlur: 16.0,
    ),
    focus: KeyboardFocusTheme(
      keyColor: Color(0xFF5A5A5E),
      border: BorderSide(color: Color(0xFF0A84FF), width: 2),
      scale: 1.05,
    ),
    mark: KeyboardMarkTheme(
      selected: KeyStyle(
        color: Color(0x2E0A84FF),
        border: BorderSide(color: Color(0xFF0A84FF), width: 2),
      ),
      success: KeyStyle(
        color: Color(0x2E30D158),
        border: BorderSide(color: Color(0xFF30D158), width: 2),
      ),
      warning: KeyStyle(
        color: Color(0x2EFF9F0A),
        border: BorderSide(color: Color(0xFFFF9F0A), width: 2),
      ),
      muted: KeyStyle(color: Color(0x803B3B3D)),
    ),
  );

  /// A light theme in the style of the Windows 11 touch keyboard.
  static const KeyboardTheme windowsLight = KeyboardTheme(
    board: KeyboardBoardTheme(backgroundColor: Color(0xFFF3F3F3)),
    keyColor: Color(0xFFFFFFFF),
    keyPressedColor: Color(0xFFE5E5E5),
    textColor: Color(0xFF000000),
    actionKeyColor: Color(0xFFF9F9F9),
    actionKeyPressedColor: Color(0xFFE0E0E0),
    actionKeyActiveColor: Color(0xFFD1E4FF),
    actionKeyActiveTextColor: Color(0xFF004578),
    primaryKeyColor: Color(0xFF0067C0),
    primaryKeyPressedColor: Color(0xFF00539C),
    primaryKeyTextColor: Color(0xFFFFFFFF),
    keyBorderRadius: BorderRadius.all(Radius.circular(4)),
    keySpacing: 4.0,
    horizontalKeySpacing: 4.0,
    verticalKeySpacing: 5.0,
    keycap: FlatKeycap(elevation: 0.5),
    hoverColor: Color(0xFFEDEDED),
    keyPadding: EdgeInsets.all(4),
    keyHeight: 52.0,
    iconColor: Color(0xFF000000),
    actionIconColor: Color(0xFF000000),
    keyBorder: BorderSide(color: Color(0x1A000000), width: 1),
    popup: KeyboardPopupTheme(
      backgroundColor: Color(0xFFFFFFFF),
      textColor: Color(0xFF000000),
      borderRadius: BorderRadius.all(Radius.circular(4)),
      highlightColor: Color(0xFFF3F3F3),
      highlightTextColor: Color(0xFF000000),
    ),
    focus: KeyboardFocusTheme(
      keyColor: Color(0xFFD1E4FF),
      border: BorderSide(color: Color(0xFF0067C0), width: 2),
      scale: 1.05,
    ),
    mark: KeyboardMarkTheme(
      selected: KeyStyle(
        color: Color(0x2E0067C0),
        border: BorderSide(color: Color(0xFF0067C0), width: 2),
      ),
      success: KeyStyle(
        color: Color(0x2E107C10),
        border: BorderSide(color: Color(0xFF107C10), width: 2),
      ),
      warning: KeyStyle(
        color: Color(0x2ECA5010),
        border: BorderSide(color: Color(0xFFCA5010), width: 2),
      ),
      muted: KeyStyle(color: Color(0x80FFFFFF)),
    ),
  );

  /// A dark theme in the style of the Windows 11 touch keyboard.
  static const KeyboardTheme windowsDark = KeyboardTheme(
    board: KeyboardBoardTheme(backgroundColor: Color(0xFF1C1C1C)),
    keyColor: Color(0xFF2B2B2B),
    keyPressedColor: Color(0xFF3B3B3B),
    textColor: Color(0xFFFFFFFF),
    actionKeyColor: Color(0xFF323232),
    actionKeyPressedColor: Color(0xFF4B4B4B),
    actionKeyActiveColor: Color(0xFF2F4B70),
    actionKeyActiveTextColor: Color(0xFFE3F2FD),
    primaryKeyColor: Color(0xFF4CC2FF),
    primaryKeyPressedColor: Color(0xFF38AEE8),
    primaryKeyTextColor: Color(0xFF001F33),
    keyBorderRadius: BorderRadius.all(Radius.circular(4)),
    keySpacing: 4.0,
    horizontalKeySpacing: 4.0,
    verticalKeySpacing: 5.0,
    keycap: FlatKeycap(elevation: 0.0, shadow: KeyShadowStyle.none),
    hoverColor: Color(0xFF333334),
    keyPadding: EdgeInsets.all(4),
    keyHeight: 52.0,
    iconColor: Color(0xFFFFFFFF),
    actionIconColor: Color(0xFFFFFFFF),
    popup: KeyboardPopupTheme(
      backgroundColor: Color(0xFF2B2B2B),
      textColor: Color(0xFFFFFFFF),
      borderRadius: BorderRadius.all(Radius.circular(4)),
      highlightColor: Color(0xFF3B3B3B),
      highlightTextColor: Color(0xFFFFFFFF),
    ),
    focus: KeyboardFocusTheme(
      keyColor: Color(0xFF2F4B70),
      border: BorderSide(color: Color(0xFF4CC2FF), width: 2),
      scale: 1.05,
    ),
    mark: KeyboardMarkTheme(
      selected: KeyStyle(
        color: Color(0x2E4CC2FF),
        border: BorderSide(color: Color(0xFF4CC2FF), width: 2),
      ),
      success: KeyStyle(
        color: Color(0x2E6CCB5F),
        border: BorderSide(color: Color(0xFF6CCB5F), width: 2),
      ),
      warning: KeyStyle(
        color: Color(0x2EF1AB00),
        border: BorderSide(color: Color(0xFFF1AB00), width: 2),
      ),
      muted: KeyStyle(color: Color(0x802B2B2B)),
    ),
  );

  /// The built-in theme that suits [platform] and [brightness].
  ///
  /// iOS and Windows get a theme like their own keyboards, and every other
  /// platform gets the Material one.
  static KeyboardTheme forPlatform(
    TargetPlatform platform,
    Brightness brightness,
  ) {
    final isDark = brightness == Brightness.dark;

    return switch (platform) {
      TargetPlatform.iOS => isDark ? iosDark : iosLight,
      TargetPlatform.windows => isDark ? windowsDark : windowsLight,
      _ => isDark ? materialDark : materialLight,
    };
  }

  // --- Core key styling ---

  /// The board the keyboard is drawn on: its background, padding and case.
  final KeyboardBoardTheme board;

  /// Default background color of an individual character/space key.
  final Color keyColor;

  /// Background color of a key when pressed.
  final Color keyPressedColor;

  /// Default text color for key labels.
  final Color textColor;

  /// Background color for utility/layer/modifier action keys.
  final Color? actionKeyColor;

  /// Background color for action keys when pressed.
  final Color? actionKeyPressedColor;

  /// Background color for action keys while toggled on (Shift, Caps, `&tog`,
  /// `&sl`, `&mo`, modifiers).
  final Color? actionKeyActiveColor;

  /// Optional label/icon color override for resting action keys.
  final Color? actionKeyTextColor;

  /// Optional label/icon color override for active/toggled action keys.
  final Color? actionKeyActiveTextColor;

  /// Background of [KeyRole.primary] keys, such as Enter.
  final Color? primaryKeyColor;

  /// Optional pressed background color for `KeyRole.primary` keys.
  final Color? primaryKeyPressedColor;

  /// Optional label/icon color for `KeyRole.primary` keys.
  final Color? primaryKeyTextColor;

  /// Border radius for standard keys.
  final BorderRadiusGeometry keyBorderRadius;

  /// Optional border radius override for action/layer/modifier keys.
  final BorderRadiusGeometry? actionKeyBorderRadius;

  /// Corner radius of [KeyRole.primary] keys. Null uses [keyBorderRadius];
  /// a pill-shaped Enter is a radius of half the key height.
  final BorderRadiusGeometry? primaryKeyBorderRadius;

  /// Corner radius of [KeyRole.layer] keys. A pill-shaped `?123` is a radius
  /// of half the key height.
  ///
  /// Defaults to [actionKeyBorderRadius], then [keyBorderRadius].
  final BorderRadiusGeometry? layerKeyBorderRadius;

  /// Fallback uniform spacing between keys when [horizontalKeySpacing] or
  /// [verticalKeySpacing] is null.
  final double keySpacing;

  /// Optional horizontal spacing between keys in a row.
  final double? horizontalKeySpacing;

  /// Optional vertical spacing between rows.
  final double? verticalKeySpacing;

  /// How every keycap is drawn: flat, sculpted or a custom style.
  ///
  /// A key's own [KeyStyle.keycap] replaces it for that key.
  final KeycapStyle keycap;

  /// Background color of a key when hovered on desktop/web.
  final Color? hoverColor;

  /// Text style for key labels.
  final TextStyle? keyTextStyle;

  /// Text style of a legend in the top or middle rows, merged over the
  /// default.
  final TextStyle? hintTextStyle;

  /// Inner padding inside each keycap.
  final EdgeInsets keyPadding;

  /// Intrinsic height of a single key row before `scaleFactor`.
  final double keyHeight;

  /// Icon color for regular keys.
  final Color? iconColor;

  /// Icon color for action keys.
  final Color? actionIconColor;

  /// Optional color for `LayeredKeyboard.spacebarLabel`.
  final Color? spacebarLabelColor;

  /// Color of a legend in the top or middle rows. Wins over the color of
  /// [hintTextStyle].
  ///
  /// Defaults to the key's text color at 62% opacity.
  final Color? hintColor;

  /// Font size of a legend in the top or middle rows before scaling. Wins
  /// over the size of [hintTextStyle].
  final double? hintFontSize;

  /// Whether a top or middle legend sizes itself from the key's width, from
  /// 8 up to [hintFontSize] (12 when null), so narrow keys stay uncluttered.
  final bool shouldScaleHintWithKey;

  /// Where keys put their legends, by default.
  ///
  /// It decides the primary legend's place, where hints and alternates go,
  /// and whether a shifted form is shown as its own legend.
  /// [KeyBinding.primaryPosition] and [KeyBinding.legends] set it per key.
  final KeyLegendLayout legendLayout;

  /// Color of a legend in the bottom or front rows.
  ///
  /// Defaults to the key's text color at 62% opacity.
  final Color? captionColor;

  /// Font size of a legend in the bottom or front rows before scaling.
  /// Defaults to 8.5.
  final double? captionFontSize;

  /// Background of a latched modifier that is not styled as an action key.
  ///
  /// Defaults to [KeyboardPopupTheme.highlightColor], then [keyPressedColor].
  final Color? modifierActiveColor;

  /// Outline around every key. A focused key uses [KeyboardFocusTheme.border] instead.
  final BorderSide? keyBorder;

  // --- Sub-themes ---

  /// Popup styling (key press popup and long-press alternates).
  final KeyboardPopupTheme? popup;

  /// Focus styling (remote/D-pad navigation).
  final KeyboardFocusTheme? focus;

  /// Sensor surface styling, such as a touchpad.
  final KeyboardSensorTheme? sensor;

  /// Suggestion strip styling, shown in the toolbar slot while a word is
  /// being typed.
  final KeyboardSuggestionTheme? suggestion;

  /// Motion timings for the keyboard's own animations. Null keeps
  /// every built-in timing; see [effectiveMotion].
  final KeyboardMotionTheme? motion;

  /// Key mark styling, one style per mark kind. Null resolves from
  /// this theme's accent colour; see [effectiveMark].
  final KeyboardMarkTheme? mark;

  /// Key group plate styling. Null resolves from this theme's key
  /// colours; see [effectiveKeyGroup].
  final KeyGroupTheme? keyGroup;

  /// Theme tokens of a host's own making, by the type that reads them.
  ///
  /// Register each kind under its type, as
  /// `{MyTokens: MyTokens(...)}`, and read it back with [extension].
  final Map<Object, KeyboardThemeExtension<dynamic>> extensions;

  /// The extension registered under the type [T], or null.
  ///
  /// Custom sensors, panels and key label builders keep their own
  /// tokens here and read them with `theme.extension<MyTokens>()`.
  T? extension<T>() => extensions[T] as T?;

  // --- Resolved accessors ---

  /// Horizontal key spacing falling back to [keySpacing].
  double get effectiveHorizontalKeySpacing =>
      horizontalKeySpacing ?? keySpacing;

  /// Vertical row spacing falling back to [keySpacing].
  double get effectiveVerticalKeySpacing => verticalKeySpacing ?? keySpacing;

  /// [popup], with unset colors and shapes taken from this theme.
  KeyboardPopupTheme get effectivePopup {
    return _popupThemeCache[this] ??= KeyboardPopupTheme(
      backgroundColor: popup?.backgroundColor ?? keyColor,
      textColor: popup?.textColor ?? textColor,
      textStyle: popup?.textStyle,
      borderRadius:
          popup?.borderRadius ?? const BorderRadius.all(Radius.circular(28)),
      highlightColor: popup?.highlightColor ?? keyPressedColor,
      highlightTextColor: popup?.highlightTextColor,
      backdropBlur: popup?.backdropBlur,
      gapAboveKey: popup?.gapAboveKey,
      shouldHighlightSourceKey: popup?.shouldHighlightSourceKey ?? false,
      itemScale: popup?.itemScale,
      minItemSize: popup?.minItemSize,
      padding: popup?.padding,
      screenMargin: popup?.screenMargin,
    );
  }

  /// Resolved background color for an active/toggled action key.
  Color get effectiveActionKeyActiveColor =>
      actionKeyActiveColor ?? effectivePopup.highlightColor ?? keyPressedColor;

  /// Resolved background for a latched modifier that is not an action key.
  Color get effectiveModifierActiveColor =>
      modifierActiveColor ?? effectivePopup.highlightColor ?? keyPressedColor;

  /// Resolved focus theme.
  KeyboardFocusTheme get effectiveFocus {
    return _focusThemeCache[this] ??= KeyboardFocusTheme(
      keyColor: focus?.keyColor ?? keyPressedColor.withValues(alpha: 0.7),
      highlightColor: focus?.highlightColor ?? keyPressedColor,
      border: focus?.border,
      scale: focus?.scale ?? 1.0,
      textStyle: focus?.textStyle ?? keyTextStyle,
    );
  }

  /// [sensor], with unset colors, outline and radius taken from this theme.
  KeyboardSensorTheme get effectiveSensor {
    return _sensorThemeCache[this] ??= _resolveSensor();
  }

  /// A part that stands above [background] catches more light than it.
  ///
  /// Light themes have a brighter key for that. Dark ones often have keys as
  /// dark as the plate, so the part is lifted from the brighter of the two.
  Color _raisedColor(Color background, bool isDark) {
    if (!isDark) return keyColor;
    final brighter = keyColor.computeLuminance() > background.computeLuminance()
        ? keyColor
        : background;
    return Color.lerp(brighter, const Color(0xFFFFFFFF), 0.14)!;
  }

  KeyboardSensorTheme _resolveSensor() {
    final background = sensor?.backgroundColor ?? actionKeyColor ?? keyColor;
    final accent =
        sensor?.accentColor ??
        primaryKeyColor ??
        popup?.highlightColor ??
        textColor;
    // The primary key's text is chosen for the primary colour only.
    final onAccent =
        sensor?.onAccentColor ??
        (accent == primaryKeyColor ? primaryKeyTextColor : null) ??
        (accent.computeLuminance() > 0.4
            ? const Color(0xFF000000)
            : const Color(0xFFFFFFFF));
    final isDark = background.computeLuminance() < 0.2;
    return KeyboardSensorTheme(
      backgroundColor: background,
      pressedColor:
          sensor?.pressedColor ?? actionKeyPressedColor ?? keyPressedColor,
      border: sensor?.border ?? keyBorder,
      borderRadius: sensor?.borderRadius ?? keyBorderRadius,
      accentColor: accent,
      onAccentColor: onAccent,
      controlColor: sensor?.controlColor ?? _raisedColor(background, isDark),
      trackColor:
          sensor?.trackColor ??
          Color.alphaBlend(
            const Color(0xFF000000).withValues(alpha: isDark ? 0.34 : 0.09),
            background,
          ),
      markColor: sensor?.markColor ?? textColor.withValues(alpha: 0.6),
    );
  }

  /// Resolved motion theme: [motion], or an empty one whose fields
  /// all fall back to the built-in timings at their use sites.
  KeyboardMotionTheme get effectiveMotion =>
      _motionThemeCache[this] ??= motion ?? const KeyboardMotionTheme();

  /// [mark], with unset kinds taken from this theme's accent colour.
  KeyboardMarkTheme get effectiveMark {
    return _markThemeCache[this] ??= mark ?? _resolveMark();
  }

  /// Whether the theme's parts should read as dark against what is behind
  /// them.
  ///
  /// A transparent board has a luminance of 0 but is not dark: the page shows
  /// through it, and the keys are what the marks and group plates sit on. So
  /// a clear board takes the keys' brightness instead.
  bool get _isDarkBoard {
    final background = board.backgroundColor;
    if (background.a == 0) return keyColor.computeLuminance() < 0.2;
    return background.computeLuminance() < 0.2;
  }

  KeyboardMarkTheme _resolveMark() {
    final accent =
        primaryKeyColor ?? effectivePopup.highlightColor ?? textColor;
    final isDark = _isDarkBoard;
    final success = isDark ? const Color(0xFF81C784) : const Color(0xFF1E8E3E);
    final warning = isDark ? const Color(0xFFFFB74D) : const Color(0xFFE37400);
    return KeyboardMarkTheme(
      selected: KeyStyle(
        color: accent.withValues(alpha: 0.18),
        border: BorderSide(color: accent, width: 2),
      ),
      success: KeyStyle(
        color: success.withValues(alpha: 0.18),
        border: BorderSide(color: success, width: 2),
      ),
      warning: KeyStyle(
        color: warning.withValues(alpha: 0.18),
        border: BorderSide(color: warning, width: 2),
      ),
      muted: KeyStyle(color: keyColor.withValues(alpha: 0.5)),
    );
  }

  /// [keyGroup], with unset colours and outline taken from this theme.
  KeyGroupTheme get effectiveKeyGroup {
    return _keyGroupThemeCache[this] ??= _resolveKeyGroup();
  }

  KeyGroupTheme _resolveKeyGroup() {
    final theme = keyGroup;
    final base = actionKeyColor ?? keyColor;
    final isDark = _isDarkBoard;
    return KeyGroupTheme(
      plateColor:
          theme?.plateColor ??
          Color.alphaBlend(
            const Color(0xFF000000).withValues(alpha: isDark ? 0.34 : 0.09),
            base,
          ),
      plateBorder: theme?.plateBorder ?? keyBorder,
      plateShadows: theme?.plateShadows ?? const [],
      sectorDividerColor:
          theme?.sectorDividerColor ?? textColor.withValues(alpha: 0.2),
      defaultPadding: theme?.defaultPadding ?? 0.1,
    );
  }

  /// Resolved suggestion strip theme.
  KeyboardSuggestionTheme get effectiveSuggestion {
    return _suggestionThemeCache[this] ??= KeyboardSuggestionTheme(
      backgroundColor: suggestion?.backgroundColor,
      textColor: suggestion?.textColor ?? textColor.withValues(alpha: 0.72),
      emphasisTextColor: suggestion?.emphasisTextColor ?? textColor,
      // No pill by default: the middle word is emphasized by its text
      // style alone unless a theme asks for a background.
      emphasisBackgroundColor: suggestion?.emphasisBackgroundColor,
      textStyle: suggestion?.textStyle,
      emphasisTextStyle: suggestion?.emphasisTextStyle,
      borderRadius: suggestion?.borderRadius,
    );
  }

  /// A copy with spacing and elevation multiplied by [scaleFactor].
  @internal
  KeyboardTheme scaled(double scaleFactor) {
    assert(scaleFactor > 0, 'scaleFactor must be > 0');
    if (scaleFactor == 1.0) return this;
    return copyWith(
      keySpacing: keySpacing * scaleFactor,
      horizontalKeySpacing: horizontalKeySpacing != null
          ? horizontalKeySpacing! * scaleFactor
          : null,
      verticalKeySpacing: verticalKeySpacing != null
          ? verticalKeySpacing! * scaleFactor
          : null,
      keycap: keycap.scaled(scaleFactor),
    );
  }

  /// Creates a copy of this theme with the given fields replaced.
  ///
  /// Nullable fields ([actionKeyColor], [keyTextStyle], [popup] and the rest)
  /// take null to be cleared: omitted fields keep their value, and an explicit
  /// null removes it. The nullable fields are `Object?` so that null can mean
  /// "clear" while an omitted argument means "keep". Each accepts its field's
  /// type or null: [actionKeyColor] a [Color], [keyTextStyle] a [TextStyle],
  /// [popup] a [KeyboardPopupTheme], and so on. The double fields take any
  /// [num]. Any other value throws a [TypeError]. Fields that are never null
  /// are replaced by a value of their own type.
  KeyboardTheme copyWith({
    KeyboardBoardTheme? board,
    Color? keyColor,
    Color? keyPressedColor,
    Color? textColor,
    Object? actionKeyColor = _unset,
    Object? actionKeyPressedColor = _unset,
    Object? actionKeyActiveColor = _unset,
    Object? actionKeyTextColor = _unset,
    Object? actionKeyActiveTextColor = _unset,
    Object? primaryKeyColor = _unset,
    Object? primaryKeyPressedColor = _unset,
    Object? primaryKeyTextColor = _unset,
    BorderRadiusGeometry? keyBorderRadius,
    Object? actionKeyBorderRadius = _unset,
    Object? primaryKeyBorderRadius = _unset,
    Object? layerKeyBorderRadius = _unset,
    double? keySpacing,
    Object? horizontalKeySpacing = _unset,
    Object? verticalKeySpacing = _unset,
    KeycapStyle? keycap,
    Object? hoverColor = _unset,
    Object? keyTextStyle = _unset,
    Object? hintTextStyle = _unset,
    EdgeInsets? keyPadding,
    double? keyHeight,
    Object? iconColor = _unset,
    Object? actionIconColor = _unset,
    Object? spacebarLabelColor = _unset,
    Object? hintColor = _unset,
    Object? hintFontSize = _unset,
    bool? shouldScaleHintWithKey,
    KeyLegendLayout? legendLayout,
    Object? captionColor = _unset,
    Object? captionFontSize = _unset,
    Object? modifierActiveColor = _unset,
    Object? keyBorder = _unset,
    Object? popup = _unset,
    Object? focus = _unset,
    Object? sensor = _unset,
    Object? suggestion = _unset,
    Object? motion = _unset,
    Object? mark = _unset,
    Object? keyGroup = _unset,
    Map<Object, KeyboardThemeExtension<dynamic>>? extensions,
  }) {
    return KeyboardTheme(
      board: board ?? this.board,
      keyColor: keyColor ?? this.keyColor,
      keyPressedColor: keyPressedColor ?? this.keyPressedColor,
      textColor: textColor ?? this.textColor,
      actionKeyColor: identical(actionKeyColor, _unset)
          ? this.actionKeyColor
          : actionKeyColor as Color?,
      actionKeyPressedColor: identical(actionKeyPressedColor, _unset)
          ? this.actionKeyPressedColor
          : actionKeyPressedColor as Color?,
      actionKeyActiveColor: identical(actionKeyActiveColor, _unset)
          ? this.actionKeyActiveColor
          : actionKeyActiveColor as Color?,
      actionKeyTextColor: identical(actionKeyTextColor, _unset)
          ? this.actionKeyTextColor
          : actionKeyTextColor as Color?,
      actionKeyActiveTextColor: identical(actionKeyActiveTextColor, _unset)
          ? this.actionKeyActiveTextColor
          : actionKeyActiveTextColor as Color?,
      primaryKeyColor: identical(primaryKeyColor, _unset)
          ? this.primaryKeyColor
          : primaryKeyColor as Color?,
      primaryKeyPressedColor: identical(primaryKeyPressedColor, _unset)
          ? this.primaryKeyPressedColor
          : primaryKeyPressedColor as Color?,
      primaryKeyTextColor: identical(primaryKeyTextColor, _unset)
          ? this.primaryKeyTextColor
          : primaryKeyTextColor as Color?,
      keyBorderRadius: keyBorderRadius ?? this.keyBorderRadius,
      actionKeyBorderRadius: identical(actionKeyBorderRadius, _unset)
          ? this.actionKeyBorderRadius
          : actionKeyBorderRadius as BorderRadiusGeometry?,
      primaryKeyBorderRadius: identical(primaryKeyBorderRadius, _unset)
          ? this.primaryKeyBorderRadius
          : primaryKeyBorderRadius as BorderRadiusGeometry?,
      layerKeyBorderRadius: identical(layerKeyBorderRadius, _unset)
          ? this.layerKeyBorderRadius
          : layerKeyBorderRadius as BorderRadiusGeometry?,
      keySpacing: keySpacing ?? this.keySpacing,
      horizontalKeySpacing: identical(horizontalKeySpacing, _unset)
          ? this.horizontalKeySpacing
          : (horizontalKeySpacing as num?)?.toDouble(),
      verticalKeySpacing: identical(verticalKeySpacing, _unset)
          ? this.verticalKeySpacing
          : (verticalKeySpacing as num?)?.toDouble(),
      keycap: keycap ?? this.keycap,
      hoverColor: identical(hoverColor, _unset)
          ? this.hoverColor
          : hoverColor as Color?,
      keyTextStyle: identical(keyTextStyle, _unset)
          ? this.keyTextStyle
          : keyTextStyle as TextStyle?,
      hintTextStyle: identical(hintTextStyle, _unset)
          ? this.hintTextStyle
          : hintTextStyle as TextStyle?,
      keyPadding: keyPadding ?? this.keyPadding,
      keyHeight: keyHeight ?? this.keyHeight,
      iconColor: identical(iconColor, _unset)
          ? this.iconColor
          : iconColor as Color?,
      actionIconColor: identical(actionIconColor, _unset)
          ? this.actionIconColor
          : actionIconColor as Color?,
      spacebarLabelColor: identical(spacebarLabelColor, _unset)
          ? this.spacebarLabelColor
          : spacebarLabelColor as Color?,
      hintColor: identical(hintColor, _unset)
          ? this.hintColor
          : hintColor as Color?,
      hintFontSize: identical(hintFontSize, _unset)
          ? this.hintFontSize
          : (hintFontSize as num?)?.toDouble(),
      shouldScaleHintWithKey:
          shouldScaleHintWithKey ?? this.shouldScaleHintWithKey,
      legendLayout: legendLayout ?? this.legendLayout,
      captionColor: identical(captionColor, _unset)
          ? this.captionColor
          : captionColor as Color?,
      captionFontSize: identical(captionFontSize, _unset)
          ? this.captionFontSize
          : (captionFontSize as num?)?.toDouble(),
      modifierActiveColor: identical(modifierActiveColor, _unset)
          ? this.modifierActiveColor
          : modifierActiveColor as Color?,
      keyBorder: identical(keyBorder, _unset)
          ? this.keyBorder
          : keyBorder as BorderSide?,
      popup: identical(popup, _unset)
          ? this.popup
          : popup as KeyboardPopupTheme?,
      focus: identical(focus, _unset)
          ? this.focus
          : focus as KeyboardFocusTheme?,
      sensor: identical(sensor, _unset)
          ? this.sensor
          : sensor as KeyboardSensorTheme?,
      suggestion: identical(suggestion, _unset)
          ? this.suggestion
          : suggestion as KeyboardSuggestionTheme?,
      motion: identical(motion, _unset)
          ? this.motion
          : motion as KeyboardMotionTheme?,
      mark: identical(mark, _unset) ? this.mark : mark as KeyboardMarkTheme?,
      keyGroup: identical(keyGroup, _unset)
          ? this.keyGroup
          : keyGroup as KeyGroupTheme?,
      extensions: extensions ?? this.extensions,
    );
  }

  /// Interpolates between [a] and [b], for a theme animation.
  ///
  /// A field neither side sets stays unset; a field only one side sets
  /// follows the rules of its own kind. The missing side of a null theme
  /// is [materialLight]. [extensions] are blended pairwise by type, and
  /// one only a side has switches over at the middle.
  static KeyboardTheme lerp(KeyboardTheme? a, KeyboardTheme? b, double t) {
    if (identical(a, b)) return a ?? b ?? materialLight;
    final from = a ?? materialLight;
    final to = b ?? materialLight;
    BorderSide? border(BorderSide? x, BorderSide? y) => x == null && y == null
        ? null
        : BorderSide.lerp(x ?? BorderSide.none, y ?? BorderSide.none, t);
    return KeyboardTheme(
      board: KeyboardBoardTheme.lerp(from.board, to.board, t),
      keyColor: Color.lerp(from.keyColor, to.keyColor, t)!,
      keyPressedColor: Color.lerp(from.keyPressedColor, to.keyPressedColor, t)!,
      textColor: Color.lerp(from.textColor, to.textColor, t)!,
      actionKeyColor: Color.lerp(from.actionKeyColor, to.actionKeyColor, t),
      actionKeyPressedColor: Color.lerp(
        from.actionKeyPressedColor,
        to.actionKeyPressedColor,
        t,
      ),
      actionKeyActiveColor: Color.lerp(
        from.actionKeyActiveColor,
        to.actionKeyActiveColor,
        t,
      ),
      actionKeyTextColor: Color.lerp(
        from.actionKeyTextColor,
        to.actionKeyTextColor,
        t,
      ),
      actionKeyActiveTextColor: Color.lerp(
        from.actionKeyActiveTextColor,
        to.actionKeyActiveTextColor,
        t,
      ),
      primaryKeyColor: Color.lerp(from.primaryKeyColor, to.primaryKeyColor, t),
      primaryKeyPressedColor: Color.lerp(
        from.primaryKeyPressedColor,
        to.primaryKeyPressedColor,
        t,
      ),
      primaryKeyTextColor: Color.lerp(
        from.primaryKeyTextColor,
        to.primaryKeyTextColor,
        t,
      ),
      keyBorderRadius: BorderRadiusGeometry.lerp(
        from.keyBorderRadius,
        to.keyBorderRadius,
        t,
      )!,
      actionKeyBorderRadius: BorderRadiusGeometry.lerp(
        from.actionKeyBorderRadius,
        to.actionKeyBorderRadius,
        t,
      ),
      primaryKeyBorderRadius: BorderRadiusGeometry.lerp(
        from.primaryKeyBorderRadius,
        to.primaryKeyBorderRadius,
        t,
      ),
      layerKeyBorderRadius: BorderRadiusGeometry.lerp(
        from.layerKeyBorderRadius,
        to.layerKeyBorderRadius,
        t,
      ),
      keySpacing: lerpDouble(from.keySpacing, to.keySpacing, t)!,
      horizontalKeySpacing: lerpDouble(
        from.horizontalKeySpacing,
        to.horizontalKeySpacing,
        t,
      ),
      verticalKeySpacing: lerpDouble(
        from.verticalKeySpacing,
        to.verticalKeySpacing,
        t,
      ),
      keycap: KeycapStyle.lerp(from.keycap, to.keycap, t),
      hoverColor: Color.lerp(from.hoverColor, to.hoverColor, t),
      keyTextStyle: TextStyle.lerp(from.keyTextStyle, to.keyTextStyle, t),
      hintTextStyle: TextStyle.lerp(from.hintTextStyle, to.hintTextStyle, t),
      keyPadding: EdgeInsets.lerp(from.keyPadding, to.keyPadding, t)!,
      keyHeight: lerpDouble(from.keyHeight, to.keyHeight, t)!,
      iconColor: Color.lerp(from.iconColor, to.iconColor, t),
      actionIconColor: Color.lerp(from.actionIconColor, to.actionIconColor, t),
      spacebarLabelColor: Color.lerp(
        from.spacebarLabelColor,
        to.spacebarLabelColor,
        t,
      ),
      hintColor: Color.lerp(from.hintColor, to.hintColor, t),
      hintFontSize: lerpDouble(from.hintFontSize, to.hintFontSize, t),
      shouldScaleHintWithKey: t < 0.5
          ? from.shouldScaleHintWithKey
          : to.shouldScaleHintWithKey,
      legendLayout: t < 0.5 ? from.legendLayout : to.legendLayout,
      captionColor: Color.lerp(from.captionColor, to.captionColor, t),
      captionFontSize: lerpDouble(from.captionFontSize, to.captionFontSize, t),
      modifierActiveColor: Color.lerp(
        from.modifierActiveColor,
        to.modifierActiveColor,
        t,
      ),
      keyBorder: border(from.keyBorder, to.keyBorder),
      popup: KeyboardPopupTheme.lerp(from.popup, to.popup, t),
      focus: KeyboardFocusTheme.lerp(from.focus, to.focus, t),
      sensor: from.sensor == null && to.sensor == null
          ? null
          : KeyboardSensorTheme.lerp(from.sensor, to.sensor, t),
      suggestion: KeyboardSuggestionTheme.lerp(
        from.suggestion,
        to.suggestion,
        t,
      ),
      motion: KeyboardMotionTheme.lerp(from.motion, to.motion, t),
      mark: KeyboardMarkTheme.lerp(from.mark, to.mark, t),
      keyGroup: from.keyGroup == null && to.keyGroup == null
          ? null
          : KeyGroupTheme.lerp(from.keyGroup, to.keyGroup, t),
      extensions: _lerpExtensions(from.extensions, to.extensions, t),
    );
  }

  static Map<Object, KeyboardThemeExtension<dynamic>> _lerpExtensions(
    Map<Object, KeyboardThemeExtension<dynamic>> a,
    Map<Object, KeyboardThemeExtension<dynamic>> b,
    double t,
  ) {
    if (identical(a, b)) return a;
    final result = <Object, KeyboardThemeExtension<dynamic>>{};
    for (final key in {...a.keys, ...b.keys}) {
      final from = a[key];
      final to = b[key];
      // Through dynamic below: the extension's bound instantiates
      // differently for the map's value type.
      if (from != null && to != null) {
        result[key] = from.lerp(to, t);
      } else if (t < 0.5) {
        if (from != null) result[key] = from as dynamic;
      } else {
        if (to != null) result[key] = to as dynamic;
      }
    }
    return result;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardTheme &&
          other.board == board &&
          other.keyColor == keyColor &&
          other.keyPressedColor == keyPressedColor &&
          other.textColor == textColor &&
          other.actionKeyColor == actionKeyColor &&
          other.actionKeyPressedColor == actionKeyPressedColor &&
          other.actionKeyActiveColor == actionKeyActiveColor &&
          other.actionKeyTextColor == actionKeyTextColor &&
          other.actionKeyActiveTextColor == actionKeyActiveTextColor &&
          other.primaryKeyColor == primaryKeyColor &&
          other.primaryKeyPressedColor == primaryKeyPressedColor &&
          other.primaryKeyTextColor == primaryKeyTextColor &&
          other.keyBorderRadius == keyBorderRadius &&
          other.actionKeyBorderRadius == actionKeyBorderRadius &&
          other.primaryKeyBorderRadius == primaryKeyBorderRadius &&
          other.layerKeyBorderRadius == layerKeyBorderRadius &&
          other.keySpacing == keySpacing &&
          other.horizontalKeySpacing == horizontalKeySpacing &&
          other.verticalKeySpacing == verticalKeySpacing &&
          other.keycap == keycap &&
          other.hoverColor == hoverColor &&
          other.keyTextStyle == keyTextStyle &&
          other.hintTextStyle == hintTextStyle &&
          other.keyPadding == keyPadding &&
          other.keyHeight == keyHeight &&
          other.iconColor == iconColor &&
          other.actionIconColor == actionIconColor &&
          other.spacebarLabelColor == spacebarLabelColor &&
          other.hintColor == hintColor &&
          other.hintFontSize == hintFontSize &&
          other.shouldScaleHintWithKey == shouldScaleHintWithKey &&
          other.legendLayout == legendLayout &&
          other.captionColor == captionColor &&
          other.captionFontSize == captionFontSize &&
          other.modifierActiveColor == modifierActiveColor &&
          other.keyBorder == keyBorder &&
          other.popup == popup &&
          other.focus == focus &&
          other.sensor == sensor &&
          other.suggestion == suggestion &&
          other.motion == motion &&
          other.mark == mark &&
          other.keyGroup == keyGroup &&
          mapEquals(other.extensions, extensions);

  @override
  int get hashCode => Object.hashAll(<Object?>[
    board,
    keyColor,
    keyPressedColor,
    textColor,
    actionKeyColor,
    actionKeyPressedColor,
    actionKeyActiveColor,
    actionKeyTextColor,
    actionKeyActiveTextColor,
    primaryKeyColor,
    primaryKeyPressedColor,
    primaryKeyTextColor,
    keyBorderRadius,
    actionKeyBorderRadius,
    primaryKeyBorderRadius,
    layerKeyBorderRadius,
    keySpacing,
    horizontalKeySpacing,
    verticalKeySpacing,
    keycap,
    hoverColor,
    keyTextStyle,
    hintTextStyle,
    keyPadding,
    keyHeight,
    iconColor,
    actionIconColor,
    spacebarLabelColor,
    hintColor,
    hintFontSize,
    shouldScaleHintWithKey,
    legendLayout,
    captionColor,
    captionFontSize,
    modifierActiveColor,
    keyBorder,
    popup,
    focus,
    sensor,
    suggestion,
    motion,
    mark,
    keyGroup,
    Object.hashAllUnordered(
      extensions.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
  ]);
}
