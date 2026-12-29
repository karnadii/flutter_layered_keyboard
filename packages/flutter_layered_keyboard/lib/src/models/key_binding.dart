import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../copy_with.dart';
import '../behaviors/key_behavior.dart';
import '../icons/keyboard_icons.dart';
import '../theme/key_style.dart';
import 'key_alternate.dart';
import 'key_label_builder.dart';
import 'key_legend.dart';
import 'key_role.dart';
import 'keyboard_action.dart';
import 'keyboard_strings.dart';
import 'spoken_names.dart';
import 'text_case.dart';

/// One entry of a row in `KeyboardLayer.rows`.
///
/// A [KeyBinding] is a row item of one unit, so ordinary rows list bindings
/// directly. [RowSpan] gives one key another width, [RowSplit] shares one cell
/// between several keys, [RowSensor] puts a sensor in a key's place and [RowGap]
/// leaves empty space, so widths, splits and gaps belong to the layout, not to
/// the binding.
///
/// A minor release may add subtypes: end a `switch` with a default case.
sealed class RowItem {}

/// Stands for every [RowItem] a later minor release may add.
///
/// It is never made and not exported, so a `switch` outside this package
/// can't name it and the compiler asks for a default case there. Inside the
/// package a `switch` names it, and the compiler goes on listing the places
/// that a new row item has to be handled in.
@internal
abstract final class UnlistedRowItem implements RowItem {}

/// A key of a row, [flex] units wide.
@immutable
final class RowSpan implements RowItem {
  /// Creates a span of [flex] units around [binding].
  ///
  /// [flex] must be finite and greater than zero.
  const RowSpan(this.binding, this.flex)
    : assert(flex > 0, 'RowSpan.flex must be > 0');

  /// The key shown in the span.
  final KeyBinding binding;

  /// The width in row units.
  final double flex;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RowSpan && other.binding == binding && other.flex == flex;

  @override
  int get hashCode => Object.hash(binding, flex);

  @override
  String toString() => 'RowSpan($binding, $flex)';
}

/// A row cell shared by several keys.
///
/// The parts together take one cell of [units] width. [RowSplit.vertical]
/// stacks them top to bottom and [RowSplit.horizontal] places them left to
/// right. Each part gets an equal share of the cell and the normal key gap
/// around it, so the parts look like smaller keys inside one cell.
///
/// `KeyboardLayer.rows` gives each part its own slot id,
/// `auto:<row>:<column>:<part>`, with zero-based part indexes in reading order.
/// A transparent part therefore falls through to the same part of the layer
/// below.
///
/// ```dart
/// RowSplit.vertical([
///   KeyBinding(action: KeyboardAction.arrowUp(), label: '↑'),
///   KeyBinding(action: KeyboardAction.arrowDown(), label: '↓'),
/// ]),
/// ```
@immutable
final class RowSplit implements RowItem {
  /// Creates a split of [keys] stacked top to bottom.
  ///
  /// [units] is the width of the cell. It must be finite and greater than
  /// zero. [keys] must not be empty.
  const RowSplit.vertical(this.keys, {this.units = 1})
    : assert(units > 0, 'RowSplit.units must be > 0'),
      axis = Axis.vertical;

  /// Creates a split of [keys] placed left to right.
  ///
  /// [units] is the width of the cell. It must be finite and greater than
  /// zero. [keys] must not be empty.
  const RowSplit.horizontal(this.keys, {this.units = 1})
    : assert(units > 0, 'RowSplit.units must be > 0'),
      axis = Axis.horizontal;

  /// The keys of the cell, in reading order.
  final List<KeyBinding> keys;

  /// The width of the cell in row units.
  final double units;

  /// The direction the parts are placed in.
  final Axis axis;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RowSplit &&
          other.axis == axis &&
          other.units == units &&
          listEquals(other.keys, keys);

  @override
  int get hashCode => Object.hash(axis, units, Object.hashAll(keys));

  @override
  String toString() => 'RowSplit.${axis.name}($keys, units: $units)';
}

/// A sensor in the place of a key, [flex] units wide.
///
/// It looks as large as a key of that width: its face has the same gap around
/// it and the same corners. It shows the sensor that `Keymap.sensors`
/// names [id].
///
/// ```dart
/// KeyboardLayer.rows(
///   'letters',
///   [
///     [KeyBinding.character('g'), const RowSensor('stick'), KeyBinding.character('h')],
///   ],
///   sensorBindings: const {'stick': DirectionBinding.arrows()},
/// );
/// ```
@immutable
final class RowSensor implements RowItem {
  /// Creates a place for the sensor [id], [flex] units wide.
  ///
  /// [flex] must be finite and greater than zero.
  const RowSensor(this.id, {this.flex = 1.0})
    : assert(flex > 0, 'RowSensor.flex must be > 0');

  /// The sensor id a layer binds.
  final String id;

  /// The width in row units.
  final double flex;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RowSensor && other.id == id && other.flex == flex;

  @override
  int get hashCode => Object.hash(id, flex);

  @override
  String toString() => 'RowSensor($id, $flex)';
}

/// Empty space in a row, [flex] units wide.
///
/// It takes its share of the row like a key, but draws nothing.
@immutable
final class RowGap implements RowItem {
  /// Creates a gap of [flex] units.
  ///
  /// [flex] must be finite and greater than zero.
  const RowGap({this.flex = 1.0}) : assert(flex > 0, 'RowGap.flex must be > 0');

  /// The width in row units.
  final double flex;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is RowGap && other.flex == flex;

  @override
  int get hashCode => flex.hashCode;

  @override
  String toString() => 'RowGap($flex)';
}

/// One key of a keyboard layer: what it does and how it looks.
///
/// The named constructors cover common keys. Use the unnamed constructor for
/// everything else.
///
/// Every named constructor takes the same presentation parameters -
/// `primaryLegend`, `label`, `icon`, `primaryPosition`, `legends`,
/// `activeIcon`, `style`, `semanticLabel`, `role`, `alternates`,
/// `labelBuilder` and `data` - except `transparent` and `noop`, which show
/// nothing of their own, so presentation parameters would be meaningless on
/// them.
///
/// ```dart
/// final row = [
///   KeyBinding.character('1', shifted: '!'),
///   const KeyBinding.space(),
///   const KeyBinding.backspace(),
/// ];
/// ```
@immutable
final class KeyBinding implements RowItem {
  /// Creates a key that runs [action].
  ///
  /// [primaryLegend] is what the key mainly shows; [label] and [icon] are
  /// shorthands that build one when it is not given. [legends] are printed at
  /// their positions beside it.
  ///
  /// A [primaryLegend] with an icon and text draws both. With the shorthands
  /// only the icon is drawn, and the label names the key.
  const KeyBinding({
    required this.action,
    KeyLegend? primaryLegend,
    String? label,
    IconData? icon,
    this.primaryPosition,
    this.legends = const {},
    this.activeIcon,
    this.style,
    this.alternates = const [],
    this.semanticLabel,
    this.role,
    this.shiftedLabel,
    this.shiftedAction,
    this.labelBuilder,
    this.showPressPopup,
    this.showLongPressSemantics,
    this.shouldTypeKeyOnReleaseWithoutMoving = false,
    this.enableBackspaceWordSwipe = true,
    this.alternatePopupOrientation,
    this.fallThroughId,
    this.data,
  }) : assert(
         primaryLegend == null || (label == null && icon == null),
         'A key takes primaryLegend or label and icon, not both',
       ),
       _legend = primaryLegend,
       _isWhole = primaryLegend != null,
       _label = label,
       _icon = icon;

  /// Creates a slot that shows the key of the layer below (`&trans`).
  ///
  /// With [fallThroughId], the key below is found by that id instead of by
  /// position, so the layers may arrange their keys differently.
  ///
  /// No presentation parameters: a transparent slot shows the key below
  /// it, so a label, icon or legend of its own would never be drawn.
  const KeyBinding.transparent({this.fallThroughId, this.data})
    : action = const KeyboardAction.transparent(),
      _legend = const KeyLegend(''),
      _isWhole = false,
      _label = null,
      _icon = null,
      primaryPosition = null,
      legends = const {},
      activeIcon = null,
      style = null,
      alternates = const [],
      semanticLabel = null,
      role = null,
      shiftedLabel = null,
      shiftedAction = null,
      labelBuilder = null,
      showPressPopup = null,
      showLongPressSemantics = null,
      shouldTypeKeyOnReleaseWithoutMoving = false,
      enableBackspaceWordSwipe = true,
      alternatePopupOrientation = null;

  /// Creates a blank key that does nothing (`&none`).
  ///
  /// No presentation parameters: a blank key shows nothing of its own.
  const KeyBinding.noop({this.data})
    : action = const KeyboardAction.noop(),
      _legend = const KeyLegend(''),
      _isWhole = false,
      _label = null,
      _icon = null,
      primaryPosition = null,
      legends = const {},
      activeIcon = null,
      style = null,
      alternates = const [],
      semanticLabel = null,
      role = KeyRole.action,
      shiftedLabel = null,
      shiftedAction = null,
      labelBuilder = null,
      showPressPopup = null,
      showLongPressSemantics = null,
      shouldTypeKeyOnReleaseWithoutMoving = false,
      enableBackspaceWordSwipe = true,
      alternatePopupOrientation = null,
      fallThroughId = null;

  /// Creates a Shift key.
  const KeyBinding.shift({
    KeyLegend? primaryLegend,
    String? label = '⇧',
    IconData? icon,
    this.primaryPosition,
    this.legends = const {},
    this.activeIcon,
    this.alternates = const [],
    this.alternatePopupOrientation,
    this.labelBuilder,
    this.role,
    this.style,
    this.semanticLabel,
    this.data,
  }) : _legend = primaryLegend,
       _isWhole = primaryLegend != null,
       // The shorthand fields are private, so their named parameters can't
       // be initializing formals.
       // ignore: prefer_initializing_formals
       _label = label,
       // ignore: prefer_initializing_formals
       _icon = icon,
       action = const KeyboardAction.shift(),
       shiftedLabel = null,
       shiftedAction = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       shouldTypeKeyOnReleaseWithoutMoving = false,
       enableBackspaceWordSwipe = true,
       fallThroughId = 'shift';

  /// Creates a Backspace key.
  const KeyBinding.backspace({
    KeyLegend? primaryLegend,
    String? label = '⌫',
    IconData? icon = KeyboardIcons.backspace,
    this.primaryPosition,
    this.legends = const {},
    this.activeIcon,
    this.alternates = const [],
    this.alternatePopupOrientation,
    this.labelBuilder,
    this.role,
    this.style,
    this.semanticLabel,
    this.data,
  }) : _legend = primaryLegend,
       _isWhole = primaryLegend != null,
       // The shorthand fields are private, so their named parameters can't
       // be initializing formals.
       // ignore: prefer_initializing_formals
       _label = label,
       // ignore: prefer_initializing_formals
       _icon = icon,
       action = const KeyboardAction.backspace(),
       shiftedLabel = null,
       shiftedAction = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       shouldTypeKeyOnReleaseWithoutMoving = false,
       enableBackspaceWordSwipe = true,
       fallThroughId = 'backspace';

  /// Creates an Enter key.
  const KeyBinding.enter({
    KeyLegend? primaryLegend,
    String? label = '↵',
    IconData? icon = KeyboardIcons.enter,
    this.primaryPosition,
    this.legends = const {},
    this.activeIcon,
    this.alternates = const [],
    this.alternatePopupOrientation,
    this.labelBuilder,
    this.role,
    this.style,
    this.semanticLabel,
    this.data,
  }) : _legend = primaryLegend,
       _isWhole = primaryLegend != null,
       // The shorthand fields are private, so their named parameters can't
       // be initializing formals.
       // ignore: prefer_initializing_formals
       _label = label,
       // ignore: prefer_initializing_formals
       _icon = icon,
       action = const KeyboardAction.enter(),
       shiftedLabel = null,
       shiftedAction = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       shouldTypeKeyOnReleaseWithoutMoving = false,
       enableBackspaceWordSwipe = true,
       fallThroughId = 'enter';

  /// Creates a spacebar.
  const KeyBinding.space({
    KeyLegend? primaryLegend,
    String? label = '',
    IconData? icon,
    this.primaryPosition,
    this.legends = const {},
    this.activeIcon,
    this.alternates = const [],
    this.alternatePopupOrientation,
    this.labelBuilder,
    this.role,
    this.style,
    this.semanticLabel,
    this.data,
  }) : _legend = primaryLegend,
       _isWhole = primaryLegend != null,
       // The shorthand fields are private, so their named parameters can't
       // be initializing formals.
       // ignore: prefer_initializing_formals
       _label = label,
       // ignore: prefer_initializing_formals
       _icon = icon,
       action = const KeyboardAction.space(),
       shiftedLabel = null,
       shiftedAction = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       shouldTypeKeyOnReleaseWithoutMoving = false,
       enableBackspaceWordSwipe = true,
       fallThroughId = 'space';

  /// Creates a key that types [character].
  ///
  /// [shifted] is typed instead while Shift is on, such as `!` on `1`.
  KeyBinding.character(
    String character, {
    KeyLegend? primaryLegend,
    String? label,
    IconData? icon,
    this.primaryPosition,
    this.legends = const {},
    String? shifted,
    this.activeIcon,
    this.alternates = const [],
    this.alternatePopupOrientation,
    this.labelBuilder,
    this.role,
    this.style,
    this.semanticLabel,
    this.data,
  }) : _legend = _legendOf(primaryLegend, label ?? character, icon),
       _isWhole = primaryLegend != null,
       _label = null,
       _icon = null,
       action = KeyboardAction.character(character),
       shiftedLabel = shifted,
       shiftedAction = shifted != null
           ? KeyboardAction.character(shifted)
           : null,
       showPressPopup = null,
       showLongPressSemantics = null,
       shouldTypeKeyOnReleaseWithoutMoving = false,
       enableBackspaceWordSwipe = true,
       fallThroughId = null;

  /// Creates a key that switches to [layerName] (`&to`).
  KeyBinding.layerTo(
    String layerName, {
    KeyLegend? primaryLegend,
    String? label,
    IconData? icon,
    this.primaryPosition,
    this.legends = const {},
    this.activeIcon,
    this.alternates = const [],
    this.alternatePopupOrientation,
    this.labelBuilder,
    this.role,
    this.style,
    this.semanticLabel,
    this.data,
  }) : _legend = _legendOf(primaryLegend, label ?? layerName, icon),
       _isWhole = primaryLegend != null,
       _label = null,
       _icon = null,
       action = KeyboardAction.layerTo(layerName),
       shiftedLabel = null,
       shiftedAction = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       shouldTypeKeyOnReleaseWithoutMoving = false,
       enableBackspaceWordSwipe = true,
       fallThroughId = null;

  /// Creates a key that shows [layerName] while held (`&mo`).
  KeyBinding.layerMomentary(
    String layerName, {
    KeyLegend? primaryLegend,
    String? label,
    IconData? icon,
    this.primaryPosition,
    this.legends = const {},
    this.activeIcon,
    this.alternates = const [],
    this.alternatePopupOrientation,
    this.labelBuilder,
    this.role,
    this.style,
    this.semanticLabel,
    this.data,
  }) : _legend = _legendOf(primaryLegend, label ?? layerName, icon),
       _isWhole = primaryLegend != null,
       _label = null,
       _icon = null,
       action = KeyboardAction.layerMomentary(layerName),
       shiftedLabel = null,
       shiftedAction = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       shouldTypeKeyOnReleaseWithoutMoving = false,
       enableBackspaceWordSwipe = true,
       fallThroughId = null;

  /// Creates a key that turns [layerName] on and off (`&tog`).
  KeyBinding.layerToggle(
    String layerName, {
    KeyLegend? primaryLegend,
    String? label,
    IconData? icon,
    this.primaryPosition,
    this.legends = const {},
    this.activeIcon,
    this.alternates = const [],
    this.alternatePopupOrientation,
    this.labelBuilder,
    this.role,
    this.style,
    this.semanticLabel,
    this.data,
  }) : _legend = _legendOf(primaryLegend, label ?? layerName, icon),
       _isWhole = primaryLegend != null,
       _label = null,
       _icon = null,
       action = KeyboardAction.layerToggle(layerName),
       shiftedLabel = null,
       shiftedAction = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       shouldTypeKeyOnReleaseWithoutMoving = false,
       enableBackspaceWordSwipe = true,
       fallThroughId = null;

  /// Creates a key that shows [layerName] for one key press (`&sl`).
  KeyBinding.layerSticky(
    String layerName, {
    KeyLegend? primaryLegend,
    String? label,
    IconData? icon,
    this.primaryPosition,
    this.legends = const {},
    this.activeIcon,
    this.alternates = const [],
    this.alternatePopupOrientation,
    this.labelBuilder,
    this.role,
    this.style,
    this.semanticLabel,
    this.data,
  }) : _legend = _legendOf(primaryLegend, label ?? layerName, icon),
       _isWhole = primaryLegend != null,
       _label = null,
       _icon = null,
       action = KeyboardAction.layerSticky(layerName),
       shiftedLabel = null,
       shiftedAction = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       shouldTypeKeyOnReleaseWithoutMoving = false,
       enableBackspaceWordSwipe = true,
       fallThroughId = null;

  /// Creates a key that runs [tap] when tapped and [hold] when held, like
  /// `&lt` and `&mt`.
  KeyBinding.holdTap({
    required KeyboardAction tap,
    required KeyboardAction hold,
    Duration? tappingTerm,
    HoldTapFlavor? flavor,
    Duration? requirePriorIdle,
    KeyLegend? primaryLegend,
    String? label,
    this.primaryPosition,
    this.legends = const {},
    IconData? icon,
    this.activeIcon,
    this.alternates = const [],
    this.alternatePopupOrientation,
    this.labelBuilder,
    this.role,
    this.style,
    this.semanticLabel,
    this.data,
  }) : _legend = _legendOf(primaryLegend, label, icon),
       _isWhole = primaryLegend != null,
       _label = null,
       _icon = null,
       action = KeyboardAction.holdTap(
         tap: tap,
         hold: hold,
         tappingTerm: tappingTerm,
         flavor: flavor,
         requirePriorIdle: requirePriorIdle,
       ),
       shiftedLabel = null,
       shiftedAction = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       shouldTypeKeyOnReleaseWithoutMoving = false,
       enableBackspaceWordSwipe = true,
       fallThroughId = null;

  /// Creates a key driven by [behavior] deciding over time what its press
  /// means.
  ///
  /// The presentation parameters are the other factories': [primaryLegend]
  /// (or [label] and [icon]) shows at rest, [legends] are printed around it,
  /// and [alternates] are offered by a long press as for any key.
  KeyBinding.behavior(
    KeyBehavior behavior, {
    KeyLegend? primaryLegend,
    String? label,
    IconData? icon,
    this.primaryPosition,
    this.legends = const {},
    this.activeIcon,
    this.alternates = const [],
    this.alternatePopupOrientation,
    this.labelBuilder,
    this.role,
    this.style,
    this.semanticLabel,
    this.data,
  }) : _legend = _legendOf(primaryLegend, label, icon),
       _isWhole = primaryLegend != null,
       _label = null,
       _icon = null,
       action = KeyboardAction.behavior(behavior),
       shiftedLabel = null,
       shiftedAction = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       shouldTypeKeyOnReleaseWithoutMoving = false,
       enableBackspaceWordSwipe = true,
       fallThroughId = null;

  /// Creates a Ctrl, Alt, Meta or Shift key.
  KeyBinding.modifier(
    ModifierType type, {
    KeyLegend? primaryLegend,
    String? label,
    IconData? icon,
    this.primaryPosition,
    this.legends = const {},
    this.activeIcon,
    this.alternates = const [],
    this.alternatePopupOrientation,
    this.labelBuilder,
    this.role,
    this.style,
    this.semanticLabel,
    this.data,
  }) : _legend = _legendOf(primaryLegend, label, icon),
       _isWhole = primaryLegend != null,
       _label = null,
       _icon = null,
       action = KeyboardAction.modifier(type),
       shiftedLabel = null,
       shiftedAction = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       shouldTypeKeyOnReleaseWithoutMoving = false,
       enableBackspaceWordSwipe = true,
       fallThroughId = null;

  /// Creates a key that types all of [value].
  KeyBinding.macro(
    String value, {
    KeyLegend? primaryLegend,
    String? label,
    IconData? icon,
    this.primaryPosition,
    this.legends = const {},
    this.activeIcon,
    this.alternates = const [],
    this.alternatePopupOrientation,
    this.labelBuilder,
    this.role,
    this.style,
    this.semanticLabel,
    this.data,
  }) : _legend = _legendOf(primaryLegend, label ?? value, icon),
       _isWhole = primaryLegend != null,
       _label = null,
       _icon = null,
       action = KeyboardAction.macro(value),
       shiftedLabel = null,
       shiftedAction = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       shouldTypeKeyOnReleaseWithoutMoving = false,
       enableBackspaceWordSwipe = true,
       fallThroughId = null;

  /// Creates a key that runs [actions] in order.
  KeyBinding.macroSequence(
    List<KeyboardAction> actions, {
    required String label,
    KeyLegend? primaryLegend,
    IconData? icon,
    this.primaryPosition,
    this.legends = const {},
    this.activeIcon,
    this.alternates = const [],
    this.alternatePopupOrientation,
    this.labelBuilder,
    this.role,
    this.style,
    this.semanticLabel,
    this.data,
  }) : _legend = _legendOf(primaryLegend, label, icon),
       _isWhole = primaryLegend != null,
       _label = null,
       _icon = null,
       action = KeyboardAction.macroSequence(actions),
       shiftedLabel = null,
       shiftedAction = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       shouldTypeKeyOnReleaseWithoutMoving = false,
       enableBackspaceWordSwipe = true,
       fallThroughId = null;

  /// What the key does.
  final KeyboardAction action;

  /// What the key mainly shows.
  ///
  /// It sits at [primaryPosition], or at the theme's position for the primary
  /// legend when that is null. [label] and [icon] are its text and icon.
  KeyLegend? get primaryLegend =>
      _legend ??
      (_label == null && _icon == null ? null : KeyLegend(_label, icon: _icon));

  /// Whether the key draws its primary legend's text beside its icon.
  ///
  /// Only a legend the author passed as [primaryLegend] does. With the [label]
  /// and [icon] shorthands the icon stands alone and the label names the key,
  /// as on Backspace.
  @internal
  bool get showsIconBesideText {
    final legend = _legend;
    return _isWhole &&
        legend?.icon != null &&
        (legend?.text?.isNotEmpty ?? false);
  }

  /// Whether the author passed [primaryLegend] itself.
  final bool _isWhole;

  /// The legend given whole, or null when the shorthands are used.
  final KeyLegend? _legend;

  /// The text shorthand, used only when [_legend] is null.
  final String? _label;

  /// The icon shorthand, used only when [_legend] is null.
  final IconData? _icon;

  /// A legend from a whole one or its shorthands, whichever is given.
  static KeyLegend? _legendOf(
    KeyLegend? legend,
    String? label,
    IconData? icon,
  ) {
    if (legend != null) return legend;
    if (label == null && icon == null) return null;
    return KeyLegend(label, icon: icon);
  }

  /// Where the primary legend sits, or null for the theme's legend layout.
  final KeyLegendPosition? primaryPosition;

  /// The legends printed at fixed positions, besides the primary one.
  ///
  /// They always show, whatever `KeyboardBehavior.showKeyHints` and
  /// `showKeyCaptions` say, and they suppress the legend the keyboard would
  /// generate at the same position. An empty legend suppresses it without
  /// drawing anything. The primary position always holds the primary legend,
  /// so an entry there is ignored.
  final Map<KeyLegendPosition, KeyLegend> legends;

  /// The text of [primaryLegend], if it has any.
  String? get label => primaryLegend?.text;

  /// The icon of [primaryLegend], if it has one.
  IconData? get icon => primaryLegend?.icon;

  /// An icon shown while the key is active, such as a latched modifier. Null
  /// keeps [icon].
  final IconData? activeIcon;

  /// Colors and styles for this key only, merged over the theme's values
  /// for the key's role.
  final KeyStyle? style;

  /// The choices offered by a long press.
  ///
  /// The finger slides to one of them and lifts to choose it.
  final List<KeyAlternate> alternates;

  /// Arranges this key's alternates popup as a row or a column.
  ///
  /// Null uses the keyboard's `KeyboardBehavior.alternatePopupOrientation`,
  /// which is horizontal by default. A key's own [style] is not involved:
  /// this is a field of the binding.
  final AlternatePopupOrientation? alternatePopupOrientation;

  /// What screen readers say, in place of the label derived from [action].
  final String? semanticLabel;

  /// The styling role. Null derives it from [action]; see [effectiveRole].
  final KeyRole? role;

  /// The text on the key while Shift is on. Caps Lock alone does not use it.
  final String? shiftedLabel;

  /// What the key does while Shift is on. Caps Lock alone does not use it.
  final KeyboardAction? shiftedAction;

  /// Draws the key's content in place of [icon] and [label], on the keycap and
  /// in its popups.
  ///
  /// It draws the primary legend only; a [KeyLegend.builder] draws any other.
  final KeyLabelBuilder? labelBuilder;

  /// Whether pressing the key shows a preview above it.
  ///
  /// Null shows one for keys that type a character.
  final bool? showPressPopup;

  /// Whether screen readers are offered a long-press action on a key without
  /// alternates.
  ///
  /// Null offers it for [CustomAction] keys only.
  final bool? showLongPressSemantics;

  /// Whether a long press released without moving types the key itself rather
  /// than the first alternate.
  final bool shouldTypeKeyOnReleaseWithoutMoving;

  /// Whether sliding left on a Backspace key deletes whole words.
  final bool enableBackspaceWordSwipe;

  /// Names this key across layers, for transparent keys that fall through by
  /// this id instead of by position. Null falls through by position.
  ///
  /// `KeyBinding.space`, `enter`, `backspace` and `shift` set their own, and
  /// [KeyBinding.transparent] takes one as a parameter. Other named
  /// constructors leave it null, so give a key built from a raw action a
  /// [fallThroughId] with [copyWith]. [copyWith] keeps it when the action
  /// changes, so pass null to drop it.
  final String? fallThroughId;

  /// Arbitrary host metadata for this key.
  ///
  /// The package never reads it: `keyBuilder`, `labelBuilder` (through
  /// `KeyLabelInfo.binding`) and event listeners (`event.binding.data`) can
  /// read it to recognise or annotate the key from their own code. It is part
  /// of equality and hashing, like every other field.
  final Object? data;

  /// [role], or the role that suits [action].
  KeyRole get effectiveRole => role ?? _inferRole(action);

  static KeyRole _inferRole(KeyboardAction action) => switch (action) {
    EnterAction() => KeyRole.primary,
    ShiftAction() || CapsLockAction() || ModifierAction() => KeyRole.modifier,
    LayerToAction() ||
    LayerMomentaryAction() ||
    LayerToggleAction() ||
    LayerStickyAction() => KeyRole.layer,
    SpaceAction() => KeyRole.space,
    CharacterAction() ||
    MultiTapAction() ||
    MacroAction() ||
    MacroSequenceAction() => KeyRole.character,
    HoldTapAction(:final tap) => _inferRole(tap),
    _ => KeyRole.action,
  };

  /// The action a tap runs while Shift is [isShifted].
  ///
  /// [shiftedAction] is left alone while [isShiftAutomatic], since
  /// auto-capitalization is about letters: a sentence may start with a digit
  /// or a period.
  KeyboardAction resolveTapAction({
    required bool isShifted,
    bool isShiftAutomatic = false,
  }) {
    if (isShifted && !isShiftAutomatic && shiftedAction != null) {
      return shiftedAction!;
    }
    if (action case HoldTapAction(:final tap)) return tap;
    return action;
  }

  /// The long-press choices in the given Shift state.
  ///
  /// While Shift makes the key type one of its [alternates], the key's own
  /// [action] takes that place in the list, so it stays within reach.
  List<KeyAlternate> resolveAlternates({
    required bool isShifted,
    bool isShiftAutomatic = false,
  }) {
    final shifted = shiftedAction;
    if (!isShifted || isShiftAutomatic || shifted == null) return alternates;
    final index = alternates.indexWhere((a) => a.action == shifted);
    if (index < 0) return alternates;
    return List.of(alternates)
      ..[index] = KeyAlternate(action: action, label: label);
  }

  /// The label of the shifted form: [shiftedLabel], or else the character
  /// [shiftedAction] types when that is not just the capital of the key's own,
  /// so the key never shows one letter and types another.
  @internal
  String? get effectiveShiftedLabel {
    if (shiftedLabel != null) return shiftedLabel;
    final base = switch (action) {
      HoldTapAction(:final tap) => tap,
      _ => action,
    };
    final shifted = shiftedAction;
    if (base is! CharacterAction || shifted is! CharacterAction) return null;
    if (shifted.character == upperCaseSingleGrapheme(base.character)) {
      return null;
    }
    return shifted.character;
  }

  /// What screen readers say for this key.
  ///
  /// This is [semanticLabel] if set, then a name for the shifted or main
  /// action in the language of [strings], then [label].
  String resolveSemanticLabel({
    required bool isShifted,
    required bool isCapsLocked,
    bool isShiftAutomatic = false,
    KeyboardStrings strings = KeyboardStrings.english,
  }) => resolveSpokenName(
    SpokenNames(strings),
    isShifted: isShifted,
    isCapsLocked: isCapsLocked,
    isShiftAutomatic: isShiftAutomatic,
  );

  /// What screen readers say for this key, by [names].
  @internal
  String resolveSpokenName(
    SpokenNames names, {
    required bool isShifted,
    required bool isCapsLocked,
    bool isShiftAutomatic = false,
  }) {
    final explicit = semanticLabel;
    if (explicit != null) return explicit;

    if (isShifted && !isShiftAutomatic) {
      final sa = shiftedAction;
      if (sa != null) {
        final name = names.of(sa);
        if (name.isNotEmpty) return name;
      }
      if (shiftedLabel != null && shiftedLabel!.isNotEmpty) {
        return shiftedLabel!;
      }
    }

    final resolvedAction = switch (action) {
      HoldTapAction(:final tap) => tap,
      _ => action,
    };

    if (resolvedAction is CharacterAction && (isShifted || isCapsLocked)) {
      final value = resolvedAction.character;
      if (value.characters.length == 1) return upperCaseSingleGrapheme(value);
    }

    final actionLabel = names.of(resolvedAction);
    if (actionLabel.isNotEmpty) return actionLabel;

    return label ?? '';
  }

  /// The text to draw on the key in the given Shift state.
  ///
  /// Shift keys show `⇧` or `⇪`, and single letters are capitalized under Shift
  /// or Caps Lock.
  String resolveLabel({
    required bool isShifted,
    required bool isCapsLocked,
    bool isShiftAutomatic = false,
  }) {
    final action = this.action;
    if (action is ShiftAction) {
      return isCapsLocked ? '⇪' : '⇧';
    }
    if (action is CapsLockAction && isCapsLocked) return '⇪';
    if (isShifted && !isShiftAutomatic) {
      final shifted = effectiveShiftedLabel;
      if (shifted != null) return shifted;
    }
    final resolvedAction = switch (action) {
      HoldTapAction(:final tap) => tap,
      _ => action,
    };
    final customLabel = resolvedAction is CustomAction
        ? (resolvedAction.label ?? resolvedAction.semanticLabel)
        : null;
    final label = this.label ?? customLabel ?? '';
    if (resolvedAction is CharacterAction &&
        (isShifted || isCapsLocked) &&
        resolvedAction.character.characters.length == 1) {
      return upperCaseSingleGrapheme(label);
    }
    return label;
  }

  /// A copy with the given fields replaced.
  ///
  /// A field left out keeps its value, and null clears one that may be null.
  ///
  /// [label] and [icon] replace the text and the icon of [primaryLegend].
  /// Clear both, or [primaryLegend] itself, to show what [action] types or
  /// does.
  KeyBinding Function({
    KeyboardAction action,
    KeyLegend? primaryLegend,
    KeyLegendPosition? primaryPosition,
    Map<KeyLegendPosition, KeyLegend> legends,
    String? label,
    IconData? icon,
    IconData? activeIcon,
    KeyStyle? style,
    List<KeyAlternate> alternates,
    AlternatePopupOrientation? alternatePopupOrientation,
    String? semanticLabel,
    KeyRole? role,
    String? shiftedLabel,
    KeyboardAction? shiftedAction,
    KeyLabelBuilder? labelBuilder,
    bool? showPressPopup,
    bool? showLongPressSemantics,
    bool shouldTypeKeyOnReleaseWithoutMoving,
    bool enableBackspaceWordSwipe,
    String? fallThroughId,
    Object? data,
  })
  get copyWith => _copyWith;

  KeyBinding _copyWith({
    Object? action = unset,
    Object? primaryLegend = unset,
    Object? primaryPosition = unset,
    Object? legends = unset,
    Object? label = unset,
    Object? icon = unset,
    Object? activeIcon = unset,
    Object? style = unset,
    Object? alternates = unset,
    Object? alternatePopupOrientation = unset,
    Object? semanticLabel = unset,
    Object? role = unset,
    Object? shiftedLabel = unset,
    Object? shiftedAction = unset,
    Object? labelBuilder = unset,
    Object? showPressPopup = unset,
    Object? showLongPressSemantics = unset,
    Object? shouldTypeKeyOnReleaseWithoutMoving = unset,
    Object? enableBackspaceWordSwipe = unset,
    Object? fallThroughId = unset,
    Object? data = unset,
  }) {
    final legend = _legendWith(primaryLegend, label, icon);
    final isWhole =
        legend != null &&
        (identical(primaryLegend, unset) ? _isWhole : primaryLegend != null);
    return KeyBinding(
      action: given(action, this.action),
      primaryLegend: isWhole ? legend : null,
      label: isWhole ? null : legend?.text,
      icon: isWhole ? null : legend?.icon,
      primaryPosition: given(primaryPosition, this.primaryPosition),
      legends: given(legends, this.legends),
      activeIcon: given(activeIcon, this.activeIcon),
      style: given(style, this.style),
      alternates: given(alternates, this.alternates),
      alternatePopupOrientation: given(
        alternatePopupOrientation,
        this.alternatePopupOrientation,
      ),
      semanticLabel: given(semanticLabel, this.semanticLabel),
      role: given(role, this.role),
      shiftedLabel: given(shiftedLabel, this.shiftedLabel),
      shiftedAction: given(shiftedAction, this.shiftedAction),
      labelBuilder: given(labelBuilder, this.labelBuilder),
      showPressPopup: given(showPressPopup, this.showPressPopup),
      showLongPressSemantics: given(
        showLongPressSemantics,
        this.showLongPressSemantics,
      ),
      shouldTypeKeyOnReleaseWithoutMoving: given(
        shouldTypeKeyOnReleaseWithoutMoving,
        this.shouldTypeKeyOnReleaseWithoutMoving,
      ),
      enableBackspaceWordSwipe: given(
        enableBackspaceWordSwipe,
        this.enableBackspaceWordSwipe,
      ),
      fallThroughId: given(fallThroughId, this.fallThroughId),
      data: given(data, this.data),
    );
  }

  /// The legend [copyWith] gives the copy, or null for none of its own.
  KeyLegend? _legendWith(Object? primaryLegend, Object? label, Object? icon) {
    final legend = given(primaryLegend, this.primaryLegend);
    if (identical(label, unset) && identical(icon, unset)) return legend;
    final text = given(label, legend?.text);
    final glyph = given(icon, legend?.icon);
    if (text == null && glyph == null && legend?.builder == null) return null;
    return KeyLegend(
      text,
      icon: glyph,
      style: legend?.style,
      scale: legend?.scale ?? 1,
      builder: legend?.builder,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyBinding &&
          other.action == action &&
          other.primaryLegend == primaryLegend &&
          other.showsIconBesideText == showsIconBesideText &&
          other.primaryPosition == primaryPosition &&
          mapEquals(other.legends, legends) &&
          other.activeIcon == activeIcon &&
          other.style == style &&
          other.semanticLabel == semanticLabel &&
          other.role == role &&
          other.shiftedLabel == shiftedLabel &&
          other.shiftedAction == shiftedAction &&
          other.labelBuilder == labelBuilder &&
          other.showPressPopup == showPressPopup &&
          other.showLongPressSemantics == showLongPressSemantics &&
          other.shouldTypeKeyOnReleaseWithoutMoving ==
              shouldTypeKeyOnReleaseWithoutMoving &&
          other.enableBackspaceWordSwipe == enableBackspaceWordSwipe &&
          other.alternatePopupOrientation == alternatePopupOrientation &&
          other.fallThroughId == fallThroughId &&
          other.data == data &&
          _alternatesEqual(other.alternates);

  bool _alternatesEqual(List<KeyAlternate> other) {
    if (other.length != alternates.length) return false;
    for (var i = 0; i < alternates.length; i++) {
      if (alternates[i] != other[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    action,
    primaryLegend,
    showsIconBesideText,
    primaryPosition,
    Object.hashAllUnordered(
      legends.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
    activeIcon,
    style,
    semanticLabel,
    role,
    shiftedLabel,
    shiftedAction,
    labelBuilder,
    showPressPopup,
    showLongPressSemantics,
    shouldTypeKeyOnReleaseWithoutMoving,
    enableBackspaceWordSwipe,
    alternatePopupOrientation,
    Object.hash(fallThroughId, data),
    Object.hashAll(alternates),
  );
}
