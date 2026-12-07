import 'package:flutter/widgets.dart';

import '../icons/keyboard_icons.dart';
import '../theme/keyboard_theme.dart';
import 'key_alternate.dart';
import 'key_id.dart';
import 'key_label_builder.dart';
import 'key_role.dart';
import 'keyboard_action.dart';

/// One key of a keyboard layer: what it does and how it looks.
///
/// The named constructors cover common keys. Use the unnamed constructor for
/// everything else.
///
/// ```dart
/// final row = [
///   KeyDefinition.char('1', shifted: '!'),
///   const KeyDefinition.space(),
///   const KeyDefinition.backspace(),
/// ];
/// ```
@immutable
class KeyDefinition {
  /// Creates a key that runs [action].
  ///
  /// [flex] must be greater than zero.
  const KeyDefinition({
    required this.action,
    this.label,
    this.icon,
    this.activeIcon,
    this.flex = 1.0,
    this.themeOverride,
    this.alternates = const [],
    this.semanticLabel,
    this.role,
    this.shiftedLabel,
    this.shiftedAction,
    this.hintLabel,
    this.labelBuilder,
    this.hintBuilder,
    this.caption,
    this.showPressPopup,
    this.showLongPressSemantics,
    this.releaseWithoutMovingTypesKey = false,
    this.enableBackspaceWordSwipe = true,
    this.id,
  }) : assert(flex > 0, 'KeyDefinition.flex must be > 0');

  /// Creates a slot that shows the key of the layer below (`&trans`).
  ///
  /// With [id], the key below is found by id instead of by position, so the
  /// layers may arrange their rows differently. The slot's [flex] then sets
  /// the width of the found key, so borrow a wide key like the spacebar with
  /// its width: `KeyDefinition.transparent(id: KeyId('space'), flex: 5)`.
  const KeyDefinition.transparent({this.flex = 1.0, this.id})
    : action = const KeyboardAction.transparent(),
      label = '',
      icon = null,
      activeIcon = null,
      themeOverride = null,
      alternates = const [],
      semanticLabel = null,
      role = null,
      shiftedLabel = null,
      shiftedAction = null,
      hintLabel = null,
      labelBuilder = null,
      hintBuilder = null,
      caption = null,
      showPressPopup = null,
      showLongPressSemantics = null,
      releaseWithoutMovingTypesKey = false,
      enableBackspaceWordSwipe = true,
      assert(flex > 0, 'KeyDefinition.flex must be > 0');

  /// Creates a blank key that does nothing (`&none`).
  const KeyDefinition.noop({this.flex = 1.0})
    : action = const KeyboardAction.noop(),
      label = '',
      icon = null,
      activeIcon = null,
      themeOverride = null,
      alternates = const [],
      semanticLabel = null,
      role = KeyRole.action,
      shiftedLabel = null,
      shiftedAction = null,
      hintLabel = null,
      labelBuilder = null,
      hintBuilder = null,
      caption = null,
      showPressPopup = null,
      showLongPressSemantics = null,
      releaseWithoutMovingTypesKey = false,
      enableBackspaceWordSwipe = true,
      id = null,
      assert(flex > 0, 'KeyDefinition.flex must be > 0');

  /// Creates an empty space in a row.
  const KeyDefinition.spacer({this.flex = 1.0})
    : action = const KeyboardAction.spacer(),
      label = '',
      icon = null,
      activeIcon = null,
      themeOverride = null,
      alternates = const [],
      semanticLabel = null,
      role = KeyRole.spacer,
      shiftedLabel = null,
      shiftedAction = null,
      hintLabel = null,
      labelBuilder = null,
      hintBuilder = null,
      caption = null,
      showPressPopup = null,
      showLongPressSemantics = null,
      releaseWithoutMovingTypesKey = false,
      enableBackspaceWordSwipe = true,
      id = null,
      assert(flex > 0, 'KeyDefinition.flex must be > 0');

  /// Creates a Shift key.
  const KeyDefinition.shift({
    this.label = '⇧',
    this.icon,
    this.activeIcon,
    this.flex = 1.5,
    this.role,
    this.themeOverride,
    this.semanticLabel,
  }) : action = const KeyboardAction.shift(),
       alternates = const [],
       shiftedLabel = null,
       shiftedAction = null,
       hintLabel = null,
       labelBuilder = null,
       hintBuilder = null,
       caption = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       releaseWithoutMovingTypesKey = false,
       enableBackspaceWordSwipe = true,
       id = const KeyId('shift'),
       assert(flex > 0, 'KeyDefinition.flex must be > 0');

  /// Creates a Backspace key.
  const KeyDefinition.backspace({
    this.label = '⌫',
    this.icon = KeyboardIcons.backspace,
    this.flex = 1.5,
    this.role,
    this.themeOverride,
    this.semanticLabel,
  }) : action = const KeyboardAction.backspace(),
       activeIcon = null,
       alternates = const [],
       shiftedLabel = null,
       shiftedAction = null,
       hintLabel = null,
       labelBuilder = null,
       hintBuilder = null,
       caption = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       releaseWithoutMovingTypesKey = false,
       enableBackspaceWordSwipe = true,
       id = const KeyId('backspace'),
       assert(flex > 0, 'KeyDefinition.flex must be > 0');

  /// Creates an Enter key.
  const KeyDefinition.enter({
    this.label = '↵',
    this.icon = KeyboardIcons.enter,
    this.flex = 1.5,
    this.role,
    this.themeOverride,
    this.semanticLabel,
  }) : action = const KeyboardAction.enter(),
       activeIcon = null,
       alternates = const [],
       shiftedLabel = null,
       shiftedAction = null,
       hintLabel = null,
       labelBuilder = null,
       hintBuilder = null,
       caption = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       releaseWithoutMovingTypesKey = false,
       enableBackspaceWordSwipe = true,
       id = const KeyId('enter'),
       assert(flex > 0, 'KeyDefinition.flex must be > 0');

  /// Creates a spacebar.
  const KeyDefinition.space({
    this.label = '',
    this.flex = 5.0,
    this.role,
    this.themeOverride,
    this.semanticLabel,
    this.hintLabel,
  }) : action = const KeyboardAction.space(),
       icon = null,
       activeIcon = null,
       alternates = const [],
       shiftedLabel = null,
       shiftedAction = null,
       labelBuilder = null,
       hintBuilder = null,
       caption = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       releaseWithoutMovingTypesKey = false,
       enableBackspaceWordSwipe = true,
       id = const KeyId('space'),
       assert(flex > 0, 'KeyDefinition.flex must be > 0');

  /// Creates a key that types [value].
  ///
  /// [shifted] is typed instead while Shift is on, such as `!` on `1`.
  KeyDefinition.char(
    String value, {
    this.labelBuilder,
    this.hintBuilder,
    this.caption,
    String? label,
    String? shifted,
    String? hintLabel,
    this.flex = 1.0,
    this.alternates = const [],
    this.role,
    this.themeOverride,
    this.semanticLabel,
  }) : action = KeyboardAction.character(value),
       label = label ?? value,
       icon = null,
       activeIcon = null,
       shiftedLabel = shifted,
       shiftedAction = shifted != null
           ? KeyboardAction.character(shifted)
           : null,
       hintLabel = hintLabel ?? (alternates.isEmpty ? shifted : null),
       showPressPopup = null,
       showLongPressSemantics = null,
       releaseWithoutMovingTypesKey = false,
       enableBackspaceWordSwipe = true,
       id = null,
       assert(flex > 0, 'KeyDefinition.flex must be > 0');

  /// Creates a key that switches to [layerName] (`&to`).
  KeyDefinition.layerTo(
    String layerName, {
    String? label,
    this.icon,
    this.flex = 1.5,
    this.role,
    this.themeOverride,
    this.semanticLabel,
  }) : action = KeyboardAction.layerTo(layerName),
       label = label ?? layerName,
       activeIcon = null,
       alternates = const [],
       shiftedLabel = null,
       shiftedAction = null,
       hintLabel = null,
       labelBuilder = null,
       hintBuilder = null,
       caption = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       releaseWithoutMovingTypesKey = false,
       enableBackspaceWordSwipe = true,
       id = null,
       assert(flex > 0, 'KeyDefinition.flex must be > 0');

  /// Creates a key that shows [layerName] while held (`&mo`).
  KeyDefinition.layerMomentary(
    String layerName, {
    String? label,
    this.icon,
    this.flex = 1.5,
    this.role,
    this.themeOverride,
    this.semanticLabel,
  }) : action = KeyboardAction.layerMomentary(layerName),
       label = label ?? layerName,
       activeIcon = null,
       alternates = const [],
       shiftedLabel = null,
       shiftedAction = null,
       hintLabel = null,
       labelBuilder = null,
       hintBuilder = null,
       caption = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       releaseWithoutMovingTypesKey = false,
       enableBackspaceWordSwipe = true,
       id = null,
       assert(flex > 0, 'KeyDefinition.flex must be > 0');

  /// Creates a key that turns [layerName] on and off (`&tog`).
  KeyDefinition.layerToggle(
    String layerName, {
    String? label,
    this.icon,
    this.flex = 1.5,
    this.role,
    this.themeOverride,
    this.semanticLabel,
  }) : action = KeyboardAction.layerToggle(layerName),
       label = label ?? layerName,
       activeIcon = null,
       alternates = const [],
       shiftedLabel = null,
       shiftedAction = null,
       hintLabel = null,
       labelBuilder = null,
       hintBuilder = null,
       caption = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       releaseWithoutMovingTypesKey = false,
       enableBackspaceWordSwipe = true,
       id = null,
       assert(flex > 0, 'KeyDefinition.flex must be > 0');

  /// Creates a key that shows [layerName] for one key press (`&sl`).
  KeyDefinition.layerSticky(
    String layerName, {
    String? label,
    this.icon,
    this.flex = 1.5,
    this.role,
    this.themeOverride,
    this.semanticLabel,
  }) : action = KeyboardAction.layerSticky(layerName),
       label = label ?? layerName,
       activeIcon = null,
       alternates = const [],
       shiftedLabel = null,
       shiftedAction = null,
       hintLabel = null,
       labelBuilder = null,
       hintBuilder = null,
       caption = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       releaseWithoutMovingTypesKey = false,
       enableBackspaceWordSwipe = true,
       id = null,
       assert(flex > 0, 'KeyDefinition.flex must be > 0');

  /// Creates a key that runs [tap] when tapped and [hold] when held, like
  /// `&lt` and `&mt`.
  KeyDefinition.holdTap({
    required KeyboardAction tap,
    required KeyboardAction hold,
    Duration? tappingTerm,
    this.label,
    this.hintLabel,
    this.icon,
    this.flex = 1.0,
    this.role,
    this.themeOverride,
    this.semanticLabel,
  }) : action = KeyboardAction.holdTap(
         tap: tap,
         hold: hold,
         tappingTerm: tappingTerm,
       ),
       activeIcon = null,
       alternates = const [],
       shiftedLabel = null,
       shiftedAction = null,
       labelBuilder = null,
       hintBuilder = null,
       caption = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       releaseWithoutMovingTypesKey = false,
       enableBackspaceWordSwipe = true,
       id = null,
       assert(flex > 0, 'KeyDefinition.flex must be > 0');

  /// Creates a Ctrl, Alt, Meta or Shift key.
  KeyDefinition.modifier(
    ModifierType type, {
    this.label,
    this.icon,
    this.flex = 1.0,
    this.role,
    this.themeOverride,
    this.semanticLabel,
  }) : action = KeyboardAction.modifier(type),
       activeIcon = null,
       alternates = const [],
       shiftedLabel = null,
       shiftedAction = null,
       hintLabel = null,
       labelBuilder = null,
       hintBuilder = null,
       caption = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       releaseWithoutMovingTypesKey = false,
       enableBackspaceWordSwipe = true,
       id = null,
       assert(flex > 0, 'KeyDefinition.flex must be > 0');

  /// Creates a key that types all of [value].
  KeyDefinition.macro(
    String value, {
    String? label,
    this.icon,
    this.flex = 1.0,
    this.role,
    this.themeOverride,
    this.semanticLabel,
  }) : action = KeyboardAction.macro(value),
       label = label ?? value,
       activeIcon = null,
       alternates = const [],
       shiftedLabel = null,
       shiftedAction = null,
       hintLabel = null,
       labelBuilder = null,
       hintBuilder = null,
       caption = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       releaseWithoutMovingTypesKey = false,
       enableBackspaceWordSwipe = true,
       id = null,
       assert(flex > 0, 'KeyDefinition.flex must be > 0');

  /// Creates a key that runs [actions] in order.
  KeyDefinition.macroSequence(
    List<KeyboardAction> actions, {
    required String this.label,
    this.icon,
    this.flex = 1.0,
    this.role,
    this.themeOverride,
    this.semanticLabel,
  }) : action = KeyboardAction.macroSequence(actions),
       activeIcon = null,
       alternates = const [],
       shiftedLabel = null,
       shiftedAction = null,
       hintLabel = null,
       labelBuilder = null,
       hintBuilder = null,
       caption = null,
       showPressPopup = null,
       showLongPressSemantics = null,
       releaseWithoutMovingTypesKey = false,
       enableBackspaceWordSwipe = true,
       id = null,
       assert(flex > 0, 'KeyDefinition.flex must be > 0');

  /// What the key does.
  final KeyboardAction action;

  /// The text on the key.
  final String? label;

  /// An icon shown instead of [label].
  final IconData? icon;

  /// An icon shown while the key is active, such as a latched modifier. Null
  /// keeps [icon].
  final IconData? activeIcon;

  /// The width of the key relative to its neighbours.
  final double flex;

  /// Colors and styles for this key only.
  final KeyboardTheme? themeOverride;

  /// The choices offered by a long press.
  ///
  /// The finger slides to one of them and lifts to choose it.
  final List<KeyAlternate> alternates;

  /// What screen readers say, in place of the label derived from [action].
  final String? semanticLabel;

  /// The styling role. Null derives it from [action]; see [effectiveRole].
  final KeyRole? role;

  /// The text on the key while Shift is on. Caps Lock alone does not use it.
  final String? shiftedLabel;

  /// What the key does while Shift is on. Caps Lock alone does not use it.
  final KeyboardAction? shiftedAction;

  /// The small text in the top right corner.
  ///
  /// When null, keys with [alternates] fall back to the first alternate's
  /// [KeyAlternate.label], or to the character or text it types. An empty
  /// string hides the hint.
  ///
  /// A hint that would touch the label shrinks, and is left out if it would
  /// become unreadable.
  final String? hintLabel;

  /// Draws the key's content in place of [icon] and [label], on the keycap and
  /// in its popups.
  final KeyLabelBuilder? labelBuilder;

  /// Draws the corner hint in place of [hintLabel].
  final KeyLabelBuilder? hintBuilder;

  /// A small name under the label, such as `gamma` under `γ`.
  ///
  /// It never moves the label or changes the key's size. It shrinks to fit, and
  /// is left out if it would become unreadable. Screen readers skip it, so put
  /// the name in [semanticLabel] too.
  final String? caption;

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
  final bool releaseWithoutMovingTypesKey;

  /// Whether sliding left on a Backspace key deletes whole words.
  final bool enableBackspaceWordSwipe;

  /// Names this key across layers, for transparent keys that fall through by
  /// id instead of by position. Null falls through by position.
  ///
  /// `KeyDefinition.space`, `enter`, `backspace` and `shift` set their own, and
  /// [KeyDefinition.transparent] takes one as a parameter. Other named
  /// constructors leave it null, so give a key built from a raw action an id
  /// with [copyWith]. [copyWith] keeps the id when the action changes, and
  /// cannot clear it; build a new key to drop it.
  final KeyId? id;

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
    SpacerAction() => KeyRole.spacer,
    CharacterAction() ||
    MacroAction() ||
    MacroSequenceAction() => KeyRole.character,
    HoldTapAction(:final tap) => _inferRole(tap),
    _ => KeyRole.action,
  };

  /// The action a tap runs while Shift is [isShifted].
  KeyboardAction resolveTapAction({required bool isShifted}) {
    if (isShifted && shiftedAction != null) return shiftedAction!;
    if (action case HoldTapAction(:final tap)) return tap;
    return action;
  }

  /// What screen readers say for this key.
  ///
  /// This is [semanticLabel] if set, then a name for the shifted or main
  /// action, then [label].
  String resolveSemanticLabel({
    required bool isShifted,
    required bool isCapsLocked,
  }) {
    final explicit = semanticLabel;
    if (explicit != null) return explicit;

    if (isShifted) {
      final sa = shiftedAction;
      if (sa != null && sa.defaultSemanticLabel.isNotEmpty) {
        return sa.defaultSemanticLabel;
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
      final value = resolvedAction.value;
      if (value.length == 1) return value.toUpperCase();
    }

    final actionLabel = resolvedAction.defaultSemanticLabel;
    if (actionLabel.isNotEmpty) return actionLabel;

    return label ?? '';
  }

  /// The text to draw on the key in the given Shift state.
  ///
  /// Shift keys show `⇧` or `⇪`, and single letters are capitalized under Shift
  /// or Caps Lock.
  String resolveLabel({required bool isShifted, required bool isCapsLocked}) {
    final action = this.action;
    if (action is ShiftAction) {
      return isCapsLocked ? '⇪' : '⇧';
    }
    if (action is CapsLockAction && isCapsLocked) return '⇪';
    if (isShifted && shiftedLabel != null) {
      return shiftedLabel!;
    }
    final resolvedAction = switch (action) {
      HoldTapAction(:final tap) => tap,
      _ => action,
    };
    final label = this.label ?? '';
    if (resolvedAction is CharacterAction &&
        (isShifted || isCapsLocked) &&
        resolvedAction.value.length == 1) {
      return label.toUpperCase();
    }
    return label;
  }

  /// A copy with the given fields replaced. Null arguments change nothing.
  KeyDefinition copyWith({
    KeyboardAction? action,
    String? label,
    IconData? icon,
    IconData? activeIcon,
    double? flex,
    KeyboardTheme? themeOverride,
    List<KeyAlternate>? alternates,
    String? semanticLabel,
    KeyRole? role,
    String? shiftedLabel,
    KeyboardAction? shiftedAction,
    String? hintLabel,
    KeyLabelBuilder? labelBuilder,
    KeyLabelBuilder? hintBuilder,
    String? caption,
    bool? showPressPopup,
    bool? showLongPressSemantics,
    bool? releaseWithoutMovingTypesKey,
    bool? enableBackspaceWordSwipe,
    KeyId? id,
  }) {
    return KeyDefinition(
      action: action ?? this.action,
      label: label ?? this.label,
      icon: icon ?? this.icon,
      activeIcon: activeIcon ?? this.activeIcon,
      flex: flex ?? this.flex,
      themeOverride: themeOverride ?? this.themeOverride,
      alternates: alternates ?? this.alternates,
      semanticLabel: semanticLabel ?? this.semanticLabel,
      role: role ?? this.role,
      shiftedLabel: shiftedLabel ?? this.shiftedLabel,
      shiftedAction: shiftedAction ?? this.shiftedAction,
      hintLabel: hintLabel ?? this.hintLabel,
      labelBuilder: labelBuilder ?? this.labelBuilder,
      hintBuilder: hintBuilder ?? this.hintBuilder,
      caption: caption ?? this.caption,
      showPressPopup: showPressPopup ?? this.showPressPopup,
      showLongPressSemantics:
          showLongPressSemantics ?? this.showLongPressSemantics,
      releaseWithoutMovingTypesKey:
          releaseWithoutMovingTypesKey ?? this.releaseWithoutMovingTypesKey,
      enableBackspaceWordSwipe:
          enableBackspaceWordSwipe ?? this.enableBackspaceWordSwipe,
      id: id ?? this.id,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyDefinition &&
          other.action == action &&
          other.label == label &&
          other.icon == icon &&
          other.activeIcon == activeIcon &&
          other.flex == flex &&
          other.themeOverride == themeOverride &&
          other.semanticLabel == semanticLabel &&
          other.role == role &&
          other.shiftedLabel == shiftedLabel &&
          other.shiftedAction == shiftedAction &&
          other.hintLabel == hintLabel &&
          other.labelBuilder == labelBuilder &&
          other.hintBuilder == hintBuilder &&
          other.caption == caption &&
          other.showPressPopup == showPressPopup &&
          other.showLongPressSemantics == showLongPressSemantics &&
          other.releaseWithoutMovingTypesKey == releaseWithoutMovingTypesKey &&
          other.enableBackspaceWordSwipe == enableBackspaceWordSwipe &&
          other.id == id &&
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
    label,
    icon,
    activeIcon,
    flex,
    themeOverride,
    semanticLabel,
    role,
    shiftedLabel,
    shiftedAction,
    hintLabel,
    labelBuilder,
    hintBuilder,
    caption,
    showPressPopup,
    showLongPressSemantics,
    releaseWithoutMovingTypesKey,
    enableBackspaceWordSwipe,
    id,
    Object.hashAll(alternates),
  );
}
