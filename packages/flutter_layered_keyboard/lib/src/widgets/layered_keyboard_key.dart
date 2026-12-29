import 'dart:math' show max, min, sqrt2;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart'
    show LongPressGestureRecognizer, kTouchSlop;
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../behaviors/mod_morph_behavior.dart';
import '../behaviors/tap_dance_behavior.dart';
import '../controller/keyboard_runtime.dart';
import '../controller/layered_keyboard_controller.dart';
import '../feedback/keyboard_feedback.dart';
import '../icons/keyboard_icons.dart';
import '../layout/key_geometry.dart';
import '../layout/key_group.dart';
import '../layout/key_cutout.dart';
import '../layout/key_shape.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/key_label_builder.dart';
import '../models/key_legend.dart';
import '../models/key_mark.dart';
import '../models/key_role.dart';
import '../models/key_selection.dart';
import '../models/keyboard_interaction.dart';
import '../models/keyboard_action.dart';
import '../models/text_case.dart';
import '../popup/popup_overlay_manager.dart';
import '../theme/key_style.dart';
import '../theme/keyboard_theme.dart';
import '../theme/keycap_style.dart';
import 'custom_key_label.dart';
import 'key_face.dart';
import 'keycap_painter.dart';
import 'keycap_shadows.dart';
import 'key_gesture_handler.dart';
import 'key_motion.dart';
import 'layered_keyboard_scope.dart';
import 'rotated_paint.dart';

/// The top-right corner radius of [radius], defaulting to 8.
double _topRightRadius(BorderRadiusGeometry radius) => switch (radius) {
  final BorderRadius value => value.topRight.x,
  final BorderRadiusDirectional value => value.topEnd.x,
  _ => 0,
};

/// How far a corner badge must be from the keycap's edges to stay inside a
/// corner of [radius].
double _cornerClearance(BorderRadiusGeometry radius, double scaleFactor) =>
    // The corner arc's closest point to the corner, plus a hairline.
    (_topRightRadius(radius) * (1 - 1 / sqrt2) + 0.6) * scaleFactor;

/// Where the key below it sits in its keyboard, for the keyboard body
/// that builds it.
///
/// It carries the slot's outline and the anchor of its popups. Without
/// one a key is standalone and paints a plain rectangle. Internal: not
/// exported from `flutter_layered_keyboard.dart`.
class KeyGeometryScope extends InheritedWidget {
  /// Creates a scope holding [geometry] for the key in [child].
  const KeyGeometryScope({
    super.key,
    required this.geometry,
    required super.child,
  });

  /// Where the key below sits in its keyboard.
  final KeyGeometry? geometry;

  /// The geometry above [context], or null for a standalone key.
  static KeyGeometry? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<KeyGeometryScope>()?.geometry;

  @override
  bool updateShouldNotify(KeyGeometryScope oldWidget) =>
      geometry != oldWidget.geometry;
}

/// Where the key below it sits in its key group, for the keyboard body
/// that builds it.
///
/// It carries the group's touch rule and geometry, so a member knows its
/// group for touch coordination and for group selection. Without one a
/// key is in no group. Internal: not exported from
/// `flutter_layered_keyboard.dart`.
class KeyGroupScope extends InheritedWidget {
  /// Creates a scope holding [geometry] for the key in [child].
  const KeyGroupScope({
    super.key,
    required this.geometry,
    required super.child,
  });

  /// The group this key belongs to.
  final KeyGroupGeometry? geometry;

  /// The group above [context], or null for a key in no group.
  static KeyGroupGeometry? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<KeyGroupScope>()?.geometry;

  @override
  bool updateShouldNotify(KeyGroupScope oldWidget) =>
      geometry != oldWidget.geometry;
}

/// One key of a keyboard.
///
/// It reads the controller, theme and settings from the surrounding
/// [LayeredKeyboardScope], so it must be below a `LayeredKeyboard` or a
/// `LayeredKeyboardOverlay`. The whole cell it is given is tappable; the gap to
/// the neighboring keys is drawn inside it.
final class LayeredKeyboardKey extends StatefulWidget {
  /// Creates the key described by [binding].
  const LayeredKeyboardKey({
    super.key,
    required this.binding,
    this.theme,
    this.showHint = true,
    this.slotId,
  });

  /// What the key does and shows.
  final KeyBinding binding;

  /// Whether the key may show a hint and slide down to its first alternate.
  ///
  /// `KeyboardLayer.showKeyHints` sets it for a whole layer.
  final bool showHint;

  /// The slot this key was built from, when the host laid it out by
  /// hand, such as under a `LayeredKeyboardOverlay`.
  ///
  /// Marks, `showPressed` and selection look the key up by it. Inside
  /// a `LayeredKeyboard` the layout geometry names the slot instead.
  final String? slotId;

  /// Overrides the scope's theme for this key.
  ///
  /// Its spacing and elevation are scaled by the scope's `scaleFactor`, so
  /// a theme written at scale 1 looks right on every keyboard width. The
  /// key's own [KeyBinding.style] still merges over it for the fields it
  /// sets.
  ///
  /// Passing the scope's own theme instance back is a no-op: it is already
  /// scaled. Only that exact instance is exempt, so
  /// `scope.theme.copyWith(...)` is scaled again.
  final KeyboardTheme? theme;

  @override
  State<LayeredKeyboardKey> createState() => _LayeredKeyboardKeyState();
}

class _LayeredKeyboardKeyState extends State<LayeredKeyboardKey> {
  PopupOverlayController? _activeOverlay;
  late LayeredKeyboardScope _scope;
  double _scaleFactor = 1.0;
  bool _isFocused = false;

  KeyboardTheme? _cachedTheme;
  KeyboardTheme? _cachedScaledTheme;
  double _cachedThemeScale = -1;

  ValueListenable<Set<KeyBinding>>? _pressedBindingsListenable;
  ValueListenable<Set<String>>? _pressedKeyIdsListenable;
  ValueListenable<String?>? _virtualFocusListenable;
  KeyMarks? _marksListenable;
  bool _isPressedGlobally = false;
  bool _isHovered = false;
  bool _wasVirtuallyFocused = false;

  /// The pointer selecting this key in select mode, until it lifts.
  int? _selectDownPointer;

  /// Where that pointer went down, for the tap slop.
  Offset? _selectDownPosition;

  /// Whether a long press on this pointer already selected its group, so
  /// the lift does not also select this member.
  bool _groupLongPressHandled = false;

  /// The key a select key pressed on this focused key, until its release.
  KeyBinding? _focusPressedKey;

  /// The controller that press went to, which may no longer be the scope's.
  LayeredKeyboardController? _focusPressedController;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scope = LayeredKeyboardScope.of(context);
    _scaleFactor = _scope.scaleFactor;
    if (_focusPressedKey != null &&
        !identical(_focusPressedController, _scope.controller)) {
      _releaseFocusPressSafely();
    }
    final listenable = _scope.pressedBindings;
    if (!identical(listenable, _pressedBindingsListenable)) {
      _pressedBindingsListenable?.removeListener(_onPressedBindingsChanged);
      _pressedBindingsListenable = listenable;
      listenable?.addListener(_onPressedBindingsChanged);
    }
    final idsListenable = _scope.pressedKeyIds;
    if (!identical(idsListenable, _pressedKeyIdsListenable)) {
      _pressedKeyIdsListenable?.removeListener(_onPressedIdsChanged);
      _pressedKeyIdsListenable = idsListenable;
      idsListenable?.addListener(_onPressedIdsChanged);
    }
    final marks = _scope.marks;
    if (!identical(marks, _marksListenable)) {
      _marksListenable?.removeListener(_onMarksChanged);
      _marksListenable = marks;
      marks?.addListener(_onMarksChanged);
    }
    final virtualFocus = _runtime.virtualFocusChanges;
    if (!identical(virtualFocus, _virtualFocusListenable)) {
      _virtualFocusListenable?.removeListener(_onVirtualFocusChanged);
      _virtualFocusListenable = virtualFocus;
      virtualFocus.addListener(_onVirtualFocusChanged);
    }
    _wasVirtuallyFocused = _isVirtuallyFocused;
    _isPressedGlobally = _computeGlobalPressed();
    if (_scope.interaction == KeyboardInteraction.typing) {
      _selectDownPointer = null;
      _selectDownPosition = null;
    }
  }

  /// The slot this key was built from, by hand or from the layout.
  String? get _slotId => widget.slotId ?? _geometry?.slotId;

  /// Whether virtual focus, from the D-pad, is on this key.
  ///
  /// It looks focused without owning a [Focus] node, so the text field keeps
  /// the real focus while the D-pad moves across the keys.
  bool get _isVirtuallyFocused {
    final slot = _slotId;
    return slot != null && _runtime.virtualFocusSlotId == slot;
  }

  /// Whether this key paints the focus look, from real or virtual focus.
  bool get _isVisuallyFocused => _isFocused || _isVirtuallyFocused;

  /// Whether this key looks pressed from code or by `showPressed`,
  /// as well as from a touch.
  bool _computeGlobalPressed() {
    if (_pressedBindingsListenable?.value.contains(widget.binding) ?? false) {
      return true;
    }
    final ids = _pressedKeyIdsListenable?.value;
    if (ids == null) return false;
    final slot = _slotId ?? widget.binding.fallThroughId;
    return slot != null && ids.contains(slot);
  }

  /// The mark on this key, if the scope carries marks.
  KeyMark? get _mark {
    final id = _slotId ?? widget.binding.fallThroughId;
    if (id == null) return null;
    return _scope.marks?[id];
  }

  /// The mark's style over its kind's theme style, or null.
  KeyStyle? get _markStyle {
    final mark = _mark;
    if (mark == null) return null;
    final kindStyle = mark.kind == null
        ? null
        : _effectiveTheme.effectiveMark.styleFor(mark.kind!);
    final own = mark.style;
    if (kindStyle == null) return own;
    if (own == null) return kindStyle;
    return own.over(kindStyle);
  }

  /// Where this key sits in its keyboard, when a keyboard body builds it.
  KeyGeometry? get _geometry => KeyGeometryScope.maybeOf(context);

  /// The group this key belongs to, when a keyboard body builds it.
  KeyGroupGeometry? get _groupGeometry => KeyGroupScope.maybeOf(context);

  /// The group id of this key, if any.
  String? get _groupId => _groupGeometry?.id ?? _geometry?.groupId;

  LayeredKeyboardController get _controller => _scope.controller;

  KeyboardRuntime get _runtime => KeyboardRuntime.of(_controller);

  /// The theme the gesture handler gets.
  ///
  /// It only reads popup colors and [KeyboardPopupTheme.gapAboveKey], which
  /// [KeyboardTheme.scaled] never changes, so the widget theme as given is
  /// enough; the key's own metrics use [_effectiveTheme].
  KeyboardTheme get _baseTheme => widget.theme ?? _scope.theme;

  bool get _isActionKey {
    final role = widget.binding.effectiveRole;
    return role != KeyRole.character && role != KeyRole.space;
  }

  @override
  void didUpdateWidget(covariant LayeredKeyboardKey oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.binding, widget.binding)) {
      _releaseFocusPressSafely();
      _activeOverlay?.hidePressPopup(owner: oldWidget.binding);
      _activeOverlay = null;
      _isPressedGlobally = _computeGlobalPressed();
      _runtime.replaceFocusedBinding(
        oldWidget.binding,
        _isFocused ? widget.binding : null,
      );
    }
  }

  /// Whether a frame is in progress, where notifying a listener could rebuild
  /// a widget in the middle of a build.
  bool get _isInFrame {
    final phase = SchedulerBinding.instance.schedulerPhase;
    return phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks;
  }

  /// Releases the press of a select key on this focused key, without a tap.
  void _releaseFocusPress() {
    final key = _focusPressedKey;
    final controller = _focusPressedController;
    if (key == null || controller == null) return;
    _focusPressedKey = null;
    _focusPressedController = null;
    KeyboardRuntime.of(controller).releaseBinding(key);
  }

  /// Releases the select press after the frame.
  ///
  /// A host listening to [LayeredKeyboardController.pressedBindings] may
  /// rebuild on the notification, and must not be asked to during a build
  /// or while the tree is locked.
  void _releaseFocusPressAfterFrame() {
    final key = _focusPressedKey;
    final controller = _focusPressedController;
    if (key == null || controller == null) return;
    _focusPressedKey = null;
    _focusPressedController = null;
    SchedulerBinding.instance
      ..addPostFrameCallback(
        (_) => KeyboardRuntime.of(controller).releaseBinding(key),
      )
      ..ensureVisualUpdate();
  }

  /// Releases the select press now, or after the frame during a build.
  void _releaseFocusPressSafely() {
    if (_isInFrame) {
      _releaseFocusPressAfterFrame();
    } else {
      _releaseFocusPress();
    }
  }

  void _onPressedBindingsChanged() {
    if (!mounted) return;
    _syncGlobalPressedState();
  }

  void _onPressedIdsChanged() {
    if (!mounted) return;
    _syncGlobalPressedState();
  }

  void _onVirtualFocusChanged() {
    if (!mounted) return;
    final focused = _isVirtuallyFocused;
    if (focused == _wasVirtuallyFocused) return;
    _wasVirtuallyFocused = focused;
    setState(() {});
  }

  /// The mark that was last drawn, so another key's mark rebuilds nothing.
  KeyMark? _shownMark;

  void _onMarksChanged() {
    if (mounted && _mark != _shownMark) setState(() {});
  }

  void _syncGlobalPressedState() {
    final isPressed = _computeGlobalPressed();
    if (isPressed == _isPressedGlobally) return;
    setState(() => _isPressedGlobally = isPressed);
  }

  @override
  void dispose() {
    // Always deferred: disposal happens inside a tree update, and the release
    // notifies hosts that may rebuild.
    _releaseFocusPressAfterFrame();
    _pressedBindingsListenable?.removeListener(_onPressedBindingsChanged);
    _pressedKeyIdsListenable?.removeListener(_onPressedIdsChanged);
    _virtualFocusListenable?.removeListener(_onVirtualFocusChanged);
    _marksListenable?.removeListener(_onMarksChanged);
    _removePressPopup();
    _runtime.replaceFocusedBinding(widget.binding, null);
    super.dispose();
  }

  /// The key's own style, merged over [_effectiveTheme]'s role values.
  KeyStyle? get _keyStyle => widget.binding.style;

  /// The cap this key draws: its mark's, its style's, or the theme's, which is
  /// scaled already.
  KeycapStyle get _keycapStyle =>
      (_markStyle?.keycap ?? _keyStyle?.keycap)?.scaled(_scaleFactor) ??
      _effectiveTheme.keycap;

  /// Whether this key has a homing bump.
  bool get _isHoming => _keyStyle?.isHoming ?? _markStyle?.isHoming ?? false;

  KeyboardTheme get _effectiveTheme {
    final override = widget.theme;
    if (override == null) return _baseTheme;
    // The scope's theme already carries its scale, so passing it back must
    // not scale its spacing a second time.
    if (identical(override, _scope.theme)) return override;
    if (identical(override, _cachedTheme) &&
        _cachedThemeScale == _scaleFactor &&
        _cachedScaledTheme != null) {
      return _cachedScaledTheme!;
    }
    final scaled = override.scaled(_scaleFactor);
    _cachedTheme = override;
    _cachedThemeScale = _scaleFactor;
    _cachedScaledTheme = scaled;
    return scaled;
  }

  bool get _isPrimaryRole =>
      widget.binding.effectiveRole == KeyRole.primary &&
      _effectiveTheme.primaryKeyColor != null;

  bool get _isToggleActive {
    final action = widget.binding.action;
    final c = _controller;
    return switch (action) {
      ModifierAction(:final type) => c.isModifierActive(type),
      ShiftAction() => c.isShifted || c.isCapsLockShown,
      CapsLockAction() => c.isCapsLockShown,
      LayerToggleAction(:final layerName) => c.toggledLayerNames.contains(
        layerName,
      ),
      LayerStickyAction(:final layerName) => c.stickyLayerName == layerName,
      LayerMomentaryAction(:final layerName) =>
        _runtime.heldMomentaryKeys.any((k) => identical(k, widget.binding)) ||
            c.isLayerActive(layerName),
      HoldTapAction(hold: LayerMomentaryAction(:final layerName)) =>
        c.isLayerActive(layerName),
      HoldTapAction(hold: ModifierAction(:final type)) => c.isModifierActive(
        type,
      ),
      _ => false,
    };
  }

  bool get _isToggleKey {
    final action = widget.binding.action;
    return action is ShiftAction ||
        action is CapsLockAction ||
        action is ModifierAction ||
        action is LayerToggleAction ||
        action is LayerStickyAction;
  }

  Color _getKeyColor(bool isPressed, bool isHovered, bool isFocused) {
    final theme = _effectiveTheme;
    final focusTheme = theme.effectiveFocus;
    final isPrimary = _isPrimaryRole;

    if (isPressed) {
      // Layering, bottom to top: base, the binding's style, the mark,
      // the pressed look, then the focus ring (handled below).
      if (_markStyle?.pressedColor != null) {
        return _markStyle!.pressedColor!;
      }
      if (_keyStyle?.pressedColor != null) {
        return _keyStyle!.pressedColor!;
      }
      if (isPrimary && theme.primaryKeyPressedColor != null) {
        return theme.primaryKeyPressedColor!;
      }
      if (_isActionKey && theme.actionKeyPressedColor != null) {
        return theme.actionKeyPressedColor!;
      }
      return theme.keyPressedColor;
    }

    if (isFocused) {
      return focusTheme.keyColor!;
    }

    if (_isToggleActive) {
      return _isActionKey
          ? theme.effectiveActionKeyActiveColor
          : theme.effectiveModifierActiveColor;
    }

    if (_markStyle?.color != null) {
      return _markStyle!.color!;
    }

    if (isHovered) {
      return theme.hoverColor ?? theme.keyPressedColor.withValues(alpha: 0.4);
    }

    // The key's own colour replaces its resting colour only, so focus,
    // active toggles and hover still show on a styled key.
    if (_keyStyle?.color != null) {
      return _keyStyle!.color!;
    }

    if (isPrimary) {
      return theme.primaryKeyColor!;
    }

    if (_isActionKey && theme.actionKeyColor != null) {
      return theme.actionKeyColor!;
    }
    return theme.keyColor;
  }

  Color get _foregroundColor {
    if (_markStyle?.textColor != null) {
      return _markStyle!.textColor!;
    }
    if (_keyStyle?.textColor != null) {
      return _keyStyle!.textColor!;
    }
    final theme = _effectiveTheme;
    if (_isPrimaryRole && theme.primaryKeyTextColor != null) {
      return theme.primaryKeyTextColor!;
    }
    if (_isToggleActive && theme.actionKeyActiveTextColor != null) {
      return theme.actionKeyActiveTextColor!;
    }
    if (_isActionKey && theme.actionKeyTextColor != null) {
      return theme.actionKeyTextColor!;
    }
    return theme.textColor;
  }

  /// The icon to draw: the key's own (or its toggle's, or the Enter
  /// key's action icon), mapped through the scope's icon resolver
  /// when the host selected an icon pack.
  IconData? _resolveIcon(LayeredKeyboardScope scope) {
    final icon = _resolveIconForAction(scope);
    if (icon == null) return null;
    return scope.iconResolver?.call(icon) ?? icon;
  }

  IconData? _resolveIconForAction(LayeredKeyboardScope scope) {
    final activeIcon = widget.binding.activeIcon;
    if (_isToggleActive && activeIcon != null) return activeIcon;

    final actionLabel = scope.textInputActionLabel;
    if (widget.binding.action is EnterAction &&
        actionLabel != null &&
        actionLabel.isNotEmpty) {
      return null;
    }

    if (widget.binding.action is EnterAction && scope.textInputAction != null) {
      return _iconForTextInputAction(scope.textInputAction!) ??
          widget.binding.icon;
    }

    final action = widget.binding.action;
    return widget.binding.icon ?? (action is CustomAction ? action.icon : null);
  }

  static IconData? _iconForTextInputAction(TextInputAction action) =>
      switch (action) {
        TextInputAction.search => KeyboardIcons.search,
        TextInputAction.send => KeyboardIcons.send,
        TextInputAction.done => KeyboardIcons.done,
        TextInputAction.go => KeyboardIcons.go,
        TextInputAction.next => KeyboardIcons.next,
        TextInputAction.previous => KeyboardIcons.chevronLeft,
        TextInputAction.newline ||
        TextInputAction.none ||
        TextInputAction.unspecified => KeyboardIcons.enter,
        _ => null,
      };

  static String? _textForTextInputAction(TextInputAction action) =>
      switch (action) {
        TextInputAction.continueAction => 'Continue',
        TextInputAction.join => 'Join',
        TextInputAction.route => 'Route',
        TextInputAction.emergencyCall => 'Emergency',
        _ => null,
      };

  static String? _semanticForTextInputAction(TextInputAction action) =>
      switch (action) {
        TextInputAction.search => 'Search',
        TextInputAction.send => 'Send',
        TextInputAction.done => 'Done',
        TextInputAction.go => 'Go',
        TextInputAction.next => 'Next',
        TextInputAction.previous => 'Previous',
        TextInputAction.continueAction => 'Continue',
        TextInputAction.join => 'Join',
        TextInputAction.route => 'Route',
        TextInputAction.emergencyCall => 'Emergency call',
        TextInputAction.newline ||
        TextInputAction.none ||
        TextInputAction.unspecified => 'Return',
      };

  List<KeyAlternate> get _alternates => widget.binding.resolveAlternates(
    isShifted: _controller.isShifted,
    isShiftAutomatic: _controller.isShiftAutomatic,
  );

  String get _label {
    final binding = widget.binding;
    final action = binding.action;
    if (action is BehaviorAction && binding.labelBuilder == null) {
      final behavior = action.behavior;
      if (behavior is ModMorphBehavior) {
        // The label follows the morphed action while the morph applies.
        if (behavior.applies(
          isShifted: _controller.isShifted,
          activeModifiers: _controller.activeModifiers,
        )) {
          return _behaviorActionLabel(behavior.morphed);
        }
        if (binding.label == null) {
          return _behaviorActionLabel(behavior.normal);
        }
      } else if (behavior is TapDanceBehavior &&
          binding.label == null &&
          behavior.taps.isNotEmpty) {
        return _behaviorActionLabel(behavior.taps.first);
      }
    }
    if (_effectiveTheme.legendLayout.isPrinted) return _printedLabel;
    return binding.resolveLabel(
      isShifted: _controller.isShifted,
      isShiftAutomatic: _controller.isShiftAutomatic,
      isCapsLocked: _controller.isCapsLockShown,
    );
  }

  /// The primary legend as a physical keycap prints it: the unshifted
  /// form, and a letter once, in upper case.
  String get _printedLabel {
    final label = widget.binding.resolveLabel(
      isShifted: false,
      isShiftAutomatic: false,
      isCapsLocked: false,
    );
    return _isPrintedLetter ? upperCaseSingleGrapheme(label) : label;
  }

  /// Whether the key is a letter, whose shifted form is its upper case,
  /// so a printed keycap shows it once.
  bool get _isPrintedLetter {
    final binding = widget.binding;
    if (binding.action is! CharacterAction) return false;
    final label = binding.label;
    if (label == null || label.isEmpty) return false;
    final upper = label.toUpperCase();
    if (upper == label.toLowerCase()) return false;
    final shifted = binding.effectiveShiftedLabel;
    return shifted == null || shifted == upper;
  }

  /// The text a Shift key's author gave its primary legend, or null when the
  /// key shows the arrow glyph.
  ///
  /// The glyph itself is not text: a Shift key labelled `⇧` still draws the
  /// arrow the built-in keymaps have always shown.
  String? get _shiftLegendText {
    if (widget.binding.action is! ShiftAction) return null;
    final text = widget.binding.primaryLegend?.text;
    if (text == null || text.isEmpty || text == '⇧' || text == '⇪') {
      return null;
    }
    return text;
  }

  /// [action] as a key label, with the casing a character key shows.
  String _behaviorActionLabel(KeyboardAction action) {
    if (action is CharacterAction &&
        action.character.characters.length == 1 &&
        _controller.isUpperCase) {
      return upperCaseSingleGrapheme(action.character);
    }
    return action.defaultLabel;
  }

  /// The spoken name of the action a built-in behaviour shows now, or null.
  String? _behaviorSemanticLabel() {
    final action = widget.binding.action;
    if (action is! BehaviorAction || widget.binding.semanticLabel != null) {
      return null;
    }
    final behavior = action.behavior;
    final KeyboardAction? chosen;
    if (behavior is ModMorphBehavior) {
      chosen =
          behavior.applies(
            isShifted: _controller.isShifted,
            activeModifiers: _controller.activeModifiers,
          )
          ? behavior.morphed
          : behavior.normal;
    } else {
      return null;
    }
    if (chosen is CharacterAction &&
        chosen.character.characters.length == 1 &&
        _controller.isUpperCase) {
      return upperCaseSingleGrapheme(chosen.character);
    }
    return chosen.defaultSemanticLabel;
  }

  String _resolvedLabel(LayeredKeyboardScope scope) {
    final shiftText = _shiftLegendText;
    if (shiftText != null) return shiftText;
    if (widget.binding.action is EnterAction) {
      final actionLabel = scope.textInputActionLabel;
      if (actionLabel != null && actionLabel.isNotEmpty) return actionLabel;
      final action = scope.textInputAction;
      if (action != null) {
        final text = _textForTextInputAction(action);
        if (text != null) return text;
      }
    }
    return _label;
  }

  void _activateFromSemantics() {
    if (!mounted) return;
    final binding = widget.binding;
    final feedback = _scope.feedback;
    feedback.perform(
      KeyboardFeedbackEvent(KeyboardFeedbackType.press, key: binding),
    );
    if (binding.action is BehaviorAction) {
      // A semantics tap runs the press and release at once; the behaviour's
      // own tap between them would run its press a second time.
      _runtime.pressBinding(binding);
      _runtime.releaseBinding(binding);
    } else if (_runtime.isDeviceKey(binding)) {
      _runtime.activateDeviceKey(binding);
    } else {
      _runtime.pressBinding(binding);
      _runtime.tapBinding(binding);
      _runtime.releaseBinding(binding);
    }
    feedback.perform(
      KeyboardFeedbackEvent(KeyboardFeedbackType.release, key: binding),
    );
  }

  /// The margin between the key's cell and its painted keycap.
  ///
  /// An outline-spaced (polygon) key has none: its keycap is the whole
  /// cell, and the spacing is the inset of its outline inside the cell,
  /// which the shape's border below applies. Every other key is inset by
  /// half a gap on each side, as its resolved keycap is.
  EdgeInsets get _keycapMargin {
    final shape = _geometry?.shape;
    if (shape != null && shape.usesOutlineSpacing) return EdgeInsets.zero;
    return EdgeInsets.symmetric(
      horizontal: _effectiveTheme.effectiveHorizontalKeySpacing / 2,
      vertical: _effectiveTheme.effectiveVerticalKeySpacing / 2,
    );
  }

  /// The part of the cell popups anchor to, in this key's coordinates.
  ///
  /// A turned key's popups stay upright and anchor to the top centre of
  /// its [KeyGeometry.bounds], so the rectangle handed to the gesture
  /// handler is those bounds in the key's unrotated frame. An upright
  /// key anchors to its [KeyGeometry.anchor] as before.
  Rect? get _anchorLocalRect {
    final geometry = _geometry;
    if (geometry == null) return null;
    if (geometry.rotation != 0) {
      return geometry.bounds.shift(-geometry.hitBounds.topLeft);
    }
    return geometry.anchor.shift(-geometry.hitBounds.topLeft);
  }

  ({Offset offset, Size size})? _resolveAnchorRect() {
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return null;
    final geometry = _geometry;
    if (geometry != null && geometry.rotation != 0) {
      // This key's box is its bounds, so the bounds start at its origin
      // and popups anchor to their top centre from there.
      return (
        offset: renderObject.localToGlobal(Offset.zero),
        size: geometry.bounds.size,
      );
    }
    final anchor = _anchorLocalRect;
    if (anchor != null) {
      return (
        offset: renderObject.localToGlobal(anchor.topLeft),
        size: anchor.size,
      );
    }
    final margin = _keycapMargin;
    return (
      offset: renderObject.localToGlobal(Offset(margin.left, margin.top)),
      size: Size(
        max(0.0, renderObject.size.width - margin.horizontal),
        max(0.0, renderObject.size.height - margin.vertical),
      ),
    );
  }

  void _openAlternatesFromSemantics() {
    final manager = PopupOverlayController.maybeOf(context);
    final rect = _resolveAnchorRect();
    if (manager == null || rect == null || !mounted) {
      _runtime.longPressBinding(widget.binding);
      return;
    }
    manager.showAlternatePopup(
      owner: widget.binding,
      alternates: _alternates,
      highlightedIndex: 0,
      theme: _effectiveTheme,
      offset: rect.offset,
      size: rect.size,
      scaleFactor: _scaleFactor,
      isUpperCase: _controller.isUpperCase,
      enableFocusNavigation: _scope.enableFocusNavigation,
      showDismissBarrier: true,
      orientation:
          widget.binding.alternatePopupOrientation ??
          _scope.alternatePopupOrientation,
    );
  }

  /// What the press popup shows.
  ///
  /// A printed cap keeps its legend, so the popup previews what releasing the
  /// key will type instead: Shift and Caps Lock applied, and a character key
  /// from its action rather than its printed text.
  String get _popupLabel {
    if (!_effectiveTheme.legendLayout.isPrinted) return _label;
    final binding = widget.binding;
    final action = binding.resolveTapAction(
      isShifted: _controller.isShifted,
      isShiftAutomatic: _controller.isShiftAutomatic,
    );
    final isExplicitShifted =
        _controller.isShifted &&
        !_controller.isShiftAutomatic &&
        binding.shiftedAction != null &&
        action == binding.shiftedAction;
    if (action is CharacterAction && action.character.characters.length == 1) {
      final character = action.character;
      return _controller.isUpperCase && !isExplicitShifted
          ? upperCaseSingleGrapheme(character)
          : character;
    }
    return binding.resolveLabel(
      isShifted: _controller.isShifted,
      isShiftAutomatic: _controller.isShiftAutomatic,
      isCapsLocked: _controller.isCapsLockShown,
    );
  }

  void _showPressPopup([KeyAlternate? alternate]) {
    if (!_scope.showPressPopups || !mounted) return;
    final manager = PopupOverlayController.maybeOf(context);
    if (manager == null) return;
    final rect = _resolveAnchorRect();
    if (rect == null) return;
    final isUpperCase = _controller.isUpperCase;
    _activeOverlay = manager;
    manager.showPressPopup(
      owner: widget.binding,
      label: alternate == null
          ? _popupLabel
          : resolveAlternateDisplayLabel(alternate, isUpperCase: isUpperCase),
      theme: _effectiveTheme,
      offset: rect.offset,
      size: rect.size,
      scaleFactor: _scaleFactor,
      builder: _scope.pressPopupBuilder,
      labelBuilder: alternate != null
          ? alternate.labelBuilder
          : widget.binding.labelBuilder,
      isUpperCase: isUpperCase,
      isAlternate: alternate != null,
    );
  }

  void _removePressPopup() {
    final active = _activeOverlay;
    if (active != null) {
      _activeOverlay = null;
      try {
        active.hidePressPopup(owner: widget.binding);
      } catch (_) {}
    }
    if (mounted) {
      try {
        PopupOverlayController.maybeOf(
          context,
        )?.hidePressPopup(owner: widget.binding);
      } catch (_) {}
    }
  }

  /// The bites out of this keycap, relative to its top-left corner.
  ///
  /// The cutouts are resolved in body coordinates between the key's
  /// turned outline and the floating sensor; mapping each centre back
  /// into this key's frame puts the same bite where the unrotated
  /// keycap is painted, and the key's own turn carries it back out.
  List<KeyCutout> get _localCutouts {
    final geometry = _geometry;
    if (geometry == null || geometry.cutouts.isEmpty) return const [];
    return [
      for (final cutout in geometry.cutouts)
        KeyCutout(
          center: geometry.toLocal(cutout.center) - geometry.keycap.topLeft,
          radius: cutout.radius,
        ),
    ];
  }

  /// Where the hint goes: the theme's choice, or another top place when a
  /// bite of a floating sensor takes it.
  KeyLegendPosition? get _hintPosition {
    final wanted = _effectiveTheme.legendLayout.hintPosition;
    if (wanted == null) return null;
    if (!_isTopPosition(wanted)) return wanted;
    final cutouts = _localCutouts;
    if (cutouts.isEmpty) return wanted;
    final size = _geometry!.keycap.size;
    final corner = Size(size.width * 0.4, size.height * 0.3);
    bool isFree(KeyLegendPosition place) {
      final left = switch (place) {
        KeyLegendPosition.topLeft => 0.0,
        KeyLegendPosition.topCenter => (size.width - corner.width) / 2,
        _ => size.width - corner.width,
      };
      // Two bites leave the middle narrower than a corner.
      final area = Offset(left, 0) & corner;
      final probe = place == KeyLegendPosition.topCenter
          ? Rect.fromLTRB(
              area.left + corner.width / 4,
              area.top,
              area.right - corner.width / 4,
              area.bottom,
            )
          : area;
      return !cutouts.any((cutout) => cutout.overlaps(probe));
    }

    return <KeyLegendPosition>[
          wanted,
          KeyLegendPosition.topRight,
          KeyLegendPosition.topLeft,
          KeyLegendPosition.topCenter,
        ].where(isFree).firstOrNull ??
        wanted;
  }

  /// Where the primary legend sits: the key's own choice, or the theme's.
  KeyLegendPosition get _primaryPosition =>
      widget.binding.primaryPosition ??
      _effectiveTheme.legendLayout.primaryPosition;

  static bool _isTopPosition(KeyLegendPosition position) =>
      position == KeyLegendPosition.topLeft ||
      position == KeyLegendPosition.topCenter ||
      position == KeyLegendPosition.topRight;

  static bool _isMiddlePosition(KeyLegendPosition position) =>
      position == KeyLegendPosition.centerLeft ||
      position == KeyLegendPosition.center ||
      position == KeyLegendPosition.centerRight;

  /// Whether a generated legend at [position] is a caption, which
  /// [LayeredKeyboardScope.showKeyCaptions] hides, rather than a hint, which
  /// [LayeredKeyboardScope.showKeyHints] does.
  static bool _isCaptionPosition(KeyLegendPosition position) =>
      !_isTopPosition(position) && !_isMiddlePosition(position);

  BorderRadiusGeometry _scaledBorderRadius(double scaleFactor) {
    final theme = _effectiveTheme;
    final br =
        _markStyle?.borderRadius ??
        _keyStyle?.borderRadius ??
        (_isPrimaryRole && theme.primaryKeyBorderRadius != null
            ? theme.primaryKeyBorderRadius!
            : widget.binding.effectiveRole == KeyRole.layer &&
                  theme.layerKeyBorderRadius != null
            ? theme.layerKeyBorderRadius!
            : (_isActionKey && theme.actionKeyBorderRadius != null
                  ? theme.actionKeyBorderRadius!
                  : theme.keyBorderRadius));
    return switch (br) {
      final BorderRadius b => BorderRadius.only(
        topLeft: _scaleRadius(b.topLeft, scaleFactor),
        topRight: _scaleRadius(b.topRight, scaleFactor),
        bottomLeft: _scaleRadius(b.bottomLeft, scaleFactor),
        bottomRight: _scaleRadius(b.bottomRight, scaleFactor),
      ),
      final BorderRadiusDirectional b => BorderRadiusDirectional.only(
        topStart: _scaleRadius(b.topStart, scaleFactor),
        topEnd: _scaleRadius(b.topEnd, scaleFactor),
        bottomStart: _scaleRadius(b.bottomStart, scaleFactor),
        bottomEnd: _scaleRadius(b.bottomEnd, scaleFactor),
      ),
      _ => BorderRadius.zero,
    };
  }

  Radius _scaleRadius(Radius r, double sf) =>
      Radius.elliptical(r.x * sf, r.y * sf);

  List<BoxShadow> _buildShadows(
    bool isPressed,
    double scaleFactor,
    bool isFocused,
  ) {
    final keycap = _keycapStyle;
    final elevation = keycap is FlatKeycap ? keycap.elevation : scaleFactor;
    if (isFocused) {
      return [
        BoxShadow(
          color: const Color(0xFF000000).withValues(alpha: 0.25),
          blurRadius: elevation * 4,
          offset: Offset(0, elevation * 2),
          spreadRadius: 1 * scaleFactor,
        ),
      ];
    }
    final styleShadow = _markStyle?.shadow ?? _keyStyle?.shadow;
    if (styleShadow != null) {
      return [
        for (final shadow in styleShadow)
          BoxShadow(
            color: shadow.color,
            blurRadius: shadow.blurRadius * scaleFactor,
            offset: Offset(
              shadow.offset.dx * scaleFactor,
              shadow.offset.dy * scaleFactor,
            ),
            spreadRadius: shadow.spreadRadius * scaleFactor,
          ),
      ];
    }
    return switch (keycap) {
      final FlatKeycap flat => keycapShadows(
        flat,
        isPressed: isPressed,
        scaleFactor: scaleFactor,
      ),
      SculptedKeycap() => sculptedKeycapShadows(
        isPressed: isPressed,
        scaleFactor: scaleFactor,
      ),
      CustomKeycap() => const [],
      UnlistedKeycapStyle() => throw StateError('Never made.'),
    };
  }

  /// The hint legend the keyboard generates, or null.
  ///
  /// This is what the corner hint showed before legends existed: the other
  /// case of a shifted character, a tap dance's pending count, or the first
  /// alternate.
  KeyLegend? _resolveGeneratedHint(LayeredKeyboardScope scope) {
    final binding = widget.binding;
    final isShifted = _controller.isShifted && !_controller.isShiftAutomatic;
    final showsShiftPair =
        _effectiveTheme.legendLayout.shiftedPosition == null &&
        _primaryPosition == KeyLegendPosition.center;
    if (showsShiftPair && binding.effectiveShiftedLabel != null) {
      final text = isShifted ? binding.label : binding.effectiveShiftedLabel;
      if (text != null && text.isNotEmpty) return KeyLegend(text);
    }
    final action = binding.action;
    if (action is BehaviorAction && action.behavior is TapDanceBehavior) {
      final behavior = action.behavior as TapDanceBehavior;
      final count =
          _runtime.behaviorSharedValue(behavior, TapDanceBehavior.countKey)
              as int? ??
          0;
      if (count > 0) {
        final hint = behavior.hintLabelForCount(count);
        if (hint != null && hint.isNotEmpty) {
          return KeyLegend(
            _controller.isUpperCase && hint.characters.length == 1
                ? upperCaseSingleGrapheme(hint)
                : hint,
          );
        }
      }
    }
    if (binding.alternates.isNotEmpty) {
      final first = binding.alternates.first;
      // Without a label, a custom action only has its id, and a custom widget
      // is not text.
      if (first.label == null &&
          (first.action is CustomAction || first.labelBuilder != null)) {
        return null;
      }
      final text = resolveAlternateDisplayLabel(
        first,
        isUpperCase: _controller.isUpperCase,
      );
      if (text.isNotEmpty) return KeyLegend(text);
    }
    return null;
  }

  /// The other case of the key's character as its own legend, or null.
  ///
  /// A stacked or centred layout shows it above the primary legend, so both
  /// forms stay visible whichever Shift state the keyboard is in.
  KeyLegend? _resolveShiftedLegend(TextStyle primaryStyle) {
    final binding = widget.binding;
    final layout = _effectiveTheme.legendLayout;
    if (layout.isPrinted) {
      final shifted = binding.effectiveShiftedLabel;
      if (shifted == null || shifted.isEmpty || _isPrintedLetter) return null;
      // Printed legends share one ink: the shifted form is the primary's
      // style, only its size differs.
      return KeyLegend(
        shifted,
        style: primaryStyle.copyWith(
          fontSize: (primaryStyle.fontSize ?? 10) * layout.shiftedScale,
        ),
      );
    }
    final isShifted = _controller.isShifted && !_controller.isShiftAutomatic;
    String? text;
    if (binding.effectiveShiftedLabel != null) {
      text = isShifted ? binding.label : binding.effectiveShiftedLabel;
    } else {
      final action = binding.action;
      if (action is CharacterAction &&
          action.character.characters.length == 1) {
        final lower = action.character;
        final upper = upperCaseSingleGrapheme(lower);
        if (upper != lower) text = isShifted ? lower : upper;
      }
    }
    if (text == null || text.isEmpty) return null;
    return KeyLegend(text, scale: layout.shiftedScale);
  }

  /// Whether [legend] is already printed by the key's own legends.
  ///
  /// A printed `!` and `1` are not drawn twice by the automatic hint or the
  /// shifted legend above them.
  bool _isPrinted(KeyLegend legend) {
    final text = legend.text;
    if (text == null || text.isEmpty) return false;
    return widget.binding.legends.values.any((printed) => printed.text == text);
  }

  KeyLabelInfo _labelInfo(
    Color color,
    LayeredKeyboardScope scope, [
    KeyLabelSurface surface = KeyLabelSurface.key,
  ]) => KeyLabelInfo(
    color: color,
    scaleFactor: scope.scaleFactor,
    isUpperCase: _controller.isUpperCase,
    surface: surface,
  );

  /// [legend]'s style merged over [base], with its colour and relative size.
  ///
  /// Every legend position resolves its text style here, so an explicit size
  /// is honoured and scaled the same way wherever the legend sits.
  TextStyle _legendStyle(
    KeyLegend legend,
    TextStyle base,
    Color fallbackColor,
  ) {
    final merged = base
        .merge(legend.style)
        .copyWith(color: legend.style?.color ?? fallbackColor);
    return merged.copyWith(fontSize: (merged.fontSize ?? 10) * legend.scale);
  }

  /// The legend at [position] as a widget, for a key [keyWidth] wide when
  /// the theme scales hints with it.
  Widget _buildLegend(
    KeyLegend legend,
    KeyLegendPosition position,
    LayeredKeyboardScope scope,
    double? keyWidth,
  ) {
    final theme = _effectiveTheme;
    final scale = scope.scaleFactor;
    final isCaption = _isCaptionPosition(position);
    final textScaler = MediaQuery.textScalerOf(context);
    final color =
        legend.style?.color ??
        (isCaption
            ? (theme.captionColor ?? _foregroundColor.withValues(alpha: 0.62))
            : _markStyle?.hintTextStyle?.color ??
                  _keyStyle?.hintTextStyle?.color ??
                  theme.hintColor ??
                  theme.hintTextStyle?.color ??
                  _foregroundColor.withValues(alpha: 0.62));

    final TextStyle style;
    if (isCaption) {
      final base = (theme.captionFontSize ?? 8.5) * scale;
      style = _legendStyle(
        legend,
        TextStyle(
          color: theme.captionColor ?? _foregroundColor.withValues(alpha: 0.62),
          fontSize: base,
          height: 1,
        ),
        color,
      );
    } else {
      final base = theme.hintFontSize;
      final double? sized;
      if (theme.shouldScaleHintWithKey && keyWidth != null) {
        final largest = textScaler.scale(1) > 1 ? 8.0 : base ?? 12.0;
        sized = (keyWidth * 0.26).clamp(8.0, max(8.0, largest));
      } else {
        sized = base == null
            ? null
            : (base * scale).clamp(base * 0.8, base * 1.2);
      }
      final mergedStyle =
          TextStyle(
                fontSize: (9.5 * scale).clamp(8.0, 11.0),
                fontWeight: FontWeight.w600,
                height: 1,
              )
              .merge(theme.hintTextStyle)
              .merge(_keyStyle?.hintTextStyle)
              .merge(_markStyle?.hintTextStyle)
              .copyWith(fontSize: sized);
      style = _legendStyle(legend, mergedStyle, color);
    }

    final builder = legend.builder;
    if (builder != null) {
      final size = (style.fontSize ?? 10) * 1.6;
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: size, maxWidth: size * 1.5),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: DefaultTextStyle.merge(
            style: style,
            child: CustomKeyLabel(
              builder: builder,
              info: _labelInfo(color, scope, KeyLabelSurface.hint),
            ),
          ),
        ),
      );
    }

    final scaler = isCaption || !theme.shouldScaleHintWithKey
        ? textScaler.clamp(maxScaleFactor: 1.2)
        : TextScaler.noScaling;
    final text = legend.text ?? '';
    Widget label(String value) => Text(
      value,
      maxLines: 1,
      softWrap: false,
      style: style,
      // A hint is a badge, not a second label, so it must not grow into the
      // main one at large text sizes.
      textScaler: scaler,
    );
    if (legend.icon == null) {
      return FittedBox(fit: BoxFit.scaleDown, child: label(text));
    }
    final icon = Icon(legend.icon, color: style.color, size: style.fontSize);
    if (text.isEmpty) {
      return FittedBox(fit: BoxFit.scaleDown, child: icon);
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        // Legends are physical positions: icon then text, left to right,
        // in a right-to-left app too.
        textDirection: TextDirection.ltr,
        children: [
          icon,
          SizedBox(width: (style.fontSize ?? 10) * 0.2),
          label(text),
        ],
      ),
    );
  }

  /// The secondary legends of the key, by position.
  ///
  /// Printed legends come first and always show. Generated ones fill the
  /// positions the theme's layout names, when the key has content for them
  /// and nothing is printed there.
  Map<KeyLegendPosition, KeyLegend> _resolveLegends(
    LayeredKeyboardScope scope,
    TextStyle primaryStyle,
  ) {
    final layout = _effectiveTheme.legendLayout;
    final primary = _primaryPosition;
    final printed = widget.binding.legends;
    final legends = <KeyLegendPosition, KeyLegend>{};
    for (final entry in printed.entries) {
      if (entry.key == primary || entry.value.isEmpty) continue;
      legends[entry.key] = entry.value;
    }
    void generate(KeyLegendPosition? position, KeyLegend? legend) {
      if (position == null || legend == null) return;
      if (position == primary || printed.containsKey(position)) return;
      if (!_showsGenerated(position, scope)) return;
      if (_isPrinted(legend)) return;
      legends[position] = legend;
    }

    generate(_hintPosition, _resolveGeneratedHint(scope));
    generate(layout.shiftedPosition, _resolveShiftedLegend(primaryStyle));
    return legends;
  }

  /// Whether the keyboard may generate a legend at [position].
  bool _showsGenerated(KeyLegendPosition position, LayeredKeyboardScope scope) {
    if (_isCaptionPosition(position)) return scope.showKeyCaptions;
    return scope.showKeyHints && widget.showHint;
  }

  /// [alternate] as large as the label, with the same Shift casing as in the
  /// popup.
  Widget _buildAlternateLabel(
    KeyAlternate alternate,
    LayeredKeyboardScope scope,
    TextStyle style,
  ) {
    final builder = alternate.labelBuilder;
    if (builder != null) {
      return CustomKeyLabel(
        builder: builder,
        info: _labelInfo(_foregroundColor, scope),
      );
    }
    if (alternate.icon != null) {
      return Icon(
        alternate.icon,
        color: _foregroundColor,
        size: 20 * scope.scaleFactor,
      );
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        resolveAlternateDisplayLabel(
          alternate,
          isUpperCase: _controller.isUpperCase,
        ),
        style: style,
      ),
    );
  }

  /// The primary legend's font size on a key at [scaleFactor], with the
  /// theme's legend layout applied.
  double _primaryFontSize(double scaleFactor, {required bool isSmallText}) {
    final theme = _effectiveTheme;
    final base =
        theme.keyTextStyle?.fontSize ??
        (isSmallText ? 14.0 : 20.0) * scaleFactor;
    return base * theme.legendLayout.primaryScale;
  }

  Widget _buildKeyContent(
    double scaleFactor,
    bool isFocused,
    LayeredKeyboardScope scope,
    bool isSpacebarTrackpad,
    KeyAlternate? alternatePreview,
    Animation<double>? slide, {
    Rect? faceBounds,
    Rect? frontLegendBounds,
  }) {
    final theme = _effectiveTheme;
    final fgColor = _foregroundColor;
    final icon = _resolveIcon(scope);
    final label = _resolvedLabel(scope);
    final primaryLegend = widget.binding.primaryLegend;

    final isMultiLine = label.contains('\n');
    // A short word on an action key is set smaller. Printed keycaps set
    // every word at that size, except the ones a key types.
    final isSmallText =
        label.length >= 2 &&
        (theme.legendLayout.isPrinted
            ? widget.binding.effectiveRole != KeyRole.character
            : _isActionKey && label.length <= 4);
    final primaryScale = theme.legendLayout.primaryScale;
    final defaultFontSize = isMultiLine
        ? 13.0 * scaleFactor * primaryScale
        : _primaryFontSize(scaleFactor, isSmallText: isSmallText);
    final keyTextStyle = theme.keyTextStyle;
    final baseStyle = keyTextStyle != null
        ? keyTextStyle.copyWith(
            fontSize: keyTextStyle.fontSize != null
                ? keyTextStyle.fontSize! * primaryScale
                : defaultFontSize,
          )
        : TextStyle(
            color: fgColor,
            fontSize: defaultFontSize,
            height: isMultiLine ? 1.2 : null,
            fontWeight: _isActionKey ? FontWeight.w500 : FontWeight.w400,
            letterSpacing: -0.2,
          );

    final focusTheme = theme.effectiveFocus;
    final mergedStyle =
        (isFocused && focusTheme.textStyle != null
                ? baseStyle.merge(focusTheme.textStyle)
                : baseStyle)
            .merge(_keyStyle?.textStyle)
            .merge(_markStyle?.textStyle)
            .copyWith(color: fgColor);
    // The primary legend styles and sizes the main content the way a
    // secondary legend does at its position.
    final mainStyle = primaryLegend == null
        ? mergedStyle
        : _legendStyle(primaryLegend, mergedStyle, fgColor);

    final isSpaceKey =
        widget.binding.action is SpaceAction ||
        (widget.binding.action is HoldTapAction &&
            (widget.binding.action as HoldTapAction).tap is SpaceAction);

    final labelBuilder = widget.binding.labelBuilder ?? primaryLegend?.builder;
    final Widget mainLabel;
    if (alternatePreview != null) {
      // The finger slid down to the default alternate: the key face shows what
      // lifting would type.
      mainLabel = _buildAlternateLabel(alternatePreview, scope, mergedStyle);
    } else if (labelBuilder != null) {
      mainLabel = CustomKeyLabel(
        builder: labelBuilder,
        info: _labelInfo(mainStyle.color ?? fgColor, scope),
      );
    } else if (widget.binding.action is ShiftAction &&
        widget.binding.icon == null &&
        _shiftLegendText == null) {
      mainLabel = CustomPaint(
        size: Size.square(19.0 * scaleFactor * primaryScale),
        painter: _ShiftGlyphPainter(
          color: fgColor,
          isShifted: _controller.isShifted,
          isCapsLocked: _controller.isCapsLockShown,
        ),
      );
    } else if (icon != null) {
      final resolvedIconColor =
          primaryLegend?.style?.color ??
          _markStyle?.iconColor ??
          _keyStyle?.iconColor ??
          (_isPrimaryRole || _isToggleActive
              ? fgColor
              : (_isActionKey
                    ? theme.actionIconColor ?? fgColor
                    : theme.iconColor ?? fgColor));
      final iconSize = primaryLegend?.style?.fontSize != null
          ? mainStyle.fontSize!
          : 20 * scaleFactor * primaryScale * (primaryLegend?.scale ?? 1);
      final iconWidget = Icon(icon, color: resolvedIconColor, size: iconSize);
      final legendText = primaryLegend?.text ?? '';
      mainLabel = legendText.isEmpty || !widget.binding.showsIconBesideText
          ? iconWidget
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                // Legends are physical positions: icon then text, left to
                // right, in a right-to-left app too.
                textDirection: TextDirection.ltr,
                children: [
                  iconWidget,
                  SizedBox(width: iconSize * 0.2),
                  Text(
                    legendText,
                    maxLines: 1,
                    softWrap: false,
                    style: mainStyle,
                  ),
                ],
              ),
            );
    } else if (isSpaceKey &&
        label.isEmpty &&
        !isSpacebarTrackpad &&
        scope.spacebarLabel != null &&
        scope.spacebarLabel!.isNotEmpty) {
      mainLabel = FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          scope.spacebarLabel!,
          style: TextStyle(
            color:
                theme.spacebarLabelColor ??
                theme.textColor.withValues(alpha: 0.45),
            fontSize: 12.5 * scaleFactor,
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    } else {
      mainLabel = FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, style: mainStyle, textAlign: TextAlign.center),
      );
    }

    final padding = theme.keyPadding;
    final clearance = _cornerClearance(theme.keyBorderRadius, scaleFactor);
    final primary = _primaryPosition;
    final resolvedLegends = _resolveLegends(scope, mainStyle);
    // A key that can slide always has the same tree, so the slide does not
    // rebuild its label from scratch.
    if (primary == KeyLegendPosition.center &&
        _alternates.isEmpty &&
        resolvedLegends.isEmpty) {
      return Center(child: mainLabel);
    }

    Widget face(double? keyWidth) {
      final legends = <KeyLegendPosition, Widget>{
        for (final entry in resolvedLegends.entries)
          entry.key: _buildLegend(entry.value, entry.key, scope, keyWidth),
      };
      final hintPosition = _hintPosition;
      return KeyFace(
        primaryPosition: primary,
        label: mainLabel,
        legends: legends,
        bleed: padding * scaleFactor,
        scaleFactor: scaleFactor,
        hintInset: Offset(
          max(clearance, 2.5 * scaleFactor),
          max(clearance, 1.5 * scaleFactor),
        ),
        edgeInset: theme.legendLayout.edgeInset,
        slideOrigin: hintPosition != null && legends.containsKey(hintPosition)
            ? hintPosition
            : null,
        incoming: slide == null || _alternates.isEmpty
            ? null
            : _buildAlternateLabel(_alternates.first, scope, mergedStyle),
        slide: slide,
        faceBounds: faceBounds,
        frontLegendBounds: frontLegendBounds,
      );
    }

    if (!theme.shouldScaleHintWithKey) return face(null);
    return LayoutBuilder(
      builder: (context, constraints) =>
          face(constraints.maxWidth + padding.horizontal * scaleFactor),
    );
  }

  /// What the keycap showed in the last build.
  KeyBinding? _paintedKey;
  KeyboardTheme? _paintedTheme;

  /// The keycap with everything on it.
  Widget _buildKeycap(
    LayeredKeyboardScope scope, {
    required bool isPressed,
    required bool isHovered,
    required bool isSpacebarTrackpad,
    required KeyAlternate? alternatePreview,
    required Animation<double>? slide,
    required Animation<double>? press,
  }) {
    final focusBorder = _effectiveTheme.effectiveFocus.border;
    final inset = _effectiveTheme.keyPadding;
    final scaledInset = EdgeInsets.only(
      left: inset.left * _scaleFactor,
      top: inset.top * _scaleFactor,
      right: inset.right * _scaleFactor,
      bottom: inset.bottom * _scaleFactor,
    );
    final releaseDuration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Duration(milliseconds: scope.enableKeyPressAnimation ? 140 : 75);
    // Another layer or keymap can put another key in this place. Easing from
    // the colors of the old one would look like a press of the new one.
    final isSameKey =
        _paintedKey == null ||
        (_paintedKey == widget.binding && _paintedTheme == _effectiveTheme);
    _paintedKey = widget.binding;
    _paintedTheme = _effectiveTheme;
    final containerDuration = isPressed || !isSameKey
        ? Duration.zero
        : releaseDuration;

    final KeycapStyle keycap = _keycapStyle;
    final bool isFlat = keycap is FlatKeycap;
    final List<KeyCutout> cutouts = _localCutouts;
    final KeyShape? shape = _geometry?.shape;
    final usesShape = shape != null && shape is! RectangleKeyShape;
    // How far an outline-spaced shape's outline sits inside its cell, and
    // how round its corners are: geometry the resolver settled when the
    // spacing was known, so paint and touch agree on the same outline.
    final outlineInset = _geometry?.outlineInset ?? 0.0;
    final outlineCornerRadius = _geometry?.outlineCornerRadius ?? 0.0;
    final borderRadius = _scaledBorderRadius(_scaleFactor);
    final BorderSide? border = _isVisuallyFocused && focusBorder != null
        ? focusBorder
        : _markStyle?.border ?? _keyStyle?.border ?? _effectiveTheme.keyBorder;
    final keyColor = isSpacebarTrackpad
        ? (_effectiveTheme.actionKeyPressedColor ??
              _effectiveTheme.keyPressedColor)
        : _getKeyColor(isPressed, isHovered, _isVisuallyFocused);
    final shadows = _buildShadows(isPressed, _scaleFactor, _isVisuallyFocused);
    final mark = _mark;
    final badge = mark?.badge;
    final turn = _geometry;

    // The content over the cap, with the legends in [faceBounds] when the
    // cap has a smaller face than the key.
    Widget content({
      Rect? faceBounds,
      Rect? frontLegendBounds,
      Rect? homingBounds,
      EdgeInsets homingInset = EdgeInsets.zero,
    }) {
      Widget keyContent = Padding(
        padding: scaledInset,
        child: _buildKeyContent(
          _scaleFactor,
          _isVisuallyFocused,
          scope,
          isSpacebarTrackpad,
          alternatePreview,
          slide,
          faceBounds: faceBounds,
          frontLegendBounds: frontLegendBounds,
        ),
      );
      if (isSpacebarTrackpad) {
        keyContent = Stack(
          children: [
            keyContent,
            Positioned.fill(
              child: Center(
                child: Icon(
                  KeyboardIcons.swapHoriz,
                  color: (_effectiveTheme.actionIconColor ?? _foregroundColor)
                      .withValues(alpha: 0.85),
                  size: 20 * _scaleFactor,
                ),
              ),
            ),
          ],
        );
      }
      if (badge != null) {
        // Paint only: the badge sits in a square a quarter of the
        // keycap's shorter side, inside the keycap at the mark's
        // alignment. It never moves the label or resizes the key.
        final content = keyContent;
        keyContent = LayoutBuilder(
          builder: (context, constraints) {
            final shortSide =
                constraints.hasBoundedWidth && constraints.hasBoundedHeight
                ? min(constraints.maxWidth, constraints.maxHeight)
                : 0.0;
            final side = shortSide > 0 ? shortSide / 4 : 16.0 * _scaleFactor;
            return Stack(
              children: [
                content,
                Positioned.fill(
                  child: Align(
                    alignment: mark!.badgeAlignment,
                    child: SizedBox.square(dimension: side, child: badge),
                  ),
                ),
              ],
            );
          },
        );
      }
      if (_isHoming) {
        keyContent = Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: HomingPainter(
                  bounds: homingBounds,
                  inset: homingInset,
                  color: _foregroundColor,
                ),
              ),
            ),
            keyContent,
          ],
        );
      }
      // A turned key whose label stays upright counter-rotates its
      // content about the keycap's centre: the cap turns with the key,
      // the label and hints inside it do not.
      if (turn != null && turn.rotation != 0 && turn.isLabelUpright) {
        keyContent = Transform.rotate(
          angle: -turn.rotation,
          alignment: Alignment.center,
          child: keyContent,
        );
      }
      return keyContent;
    }

    Widget clipped(Widget child) => usesShape
        ? ClipPath(
            clipper: ShapeBorderClipper(
              shape: _KeyShapeBorder(
                shape: shape,
                side: BorderSide.none,
                inset: outlineInset,
                cornerRadius: outlineCornerRadius,
              ),
            ),
            child: child,
          )
        : child;

    if (isFlat) {
      return AnimatedContainer(
        duration: containerDuration,
        curve: Curves.easeOutCubic,
        decoration: cutouts.isNotEmpty
            ? ShapeDecoration(
                color: keyColor,
                shape: _CutKeycapBorder(
                  base: usesShape
                      ? _KeyShapeBorder(
                          shape: shape,
                          side: BorderSide.none,
                          inset: outlineInset,
                          cornerRadius: outlineCornerRadius,
                        )
                      : RoundedRectangleBorder(borderRadius: borderRadius),
                  cutouts: cutouts,
                  side: border ?? BorderSide.none,
                ),
                shadows: shadows,
              )
            : usesShape
            ? ShapeDecoration(
                color: keyColor,
                shape: _KeyShapeBorder(
                  shape: shape,
                  side: border ?? BorderSide.none,
                  inset: outlineInset,
                  cornerRadius: outlineCornerRadius,
                ),
                shadows: shadows,
              )
            : BoxDecoration(
                color: keyColor,
                borderRadius: borderRadius,
                border: border == null ? null : Border.fromBorderSide(border),
                boxShadow: shadows,
              ),
        child: clipped(content(homingInset: scaledInset)),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final geometry = _resolvedKeycapGeometry(
          _KeycapGeometryInputs(
            size: constraints.biggest,
            style: keycap,
            shape: shape,
            cutouts: cutouts,
            outlineInset: outlineInset,
            outlineCornerRadius: outlineCornerRadius,
            borderRadius: borderRadius,
            textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
          ),
        );
        final paddingOffset = Offset(scaledInset.left, scaledInset.top);
        final faceBounds = geometry.legendBounds.shift(-paddingOffset);
        final frontBounds = geometry.frontLegendBounds.shift(-paddingOffset);
        final state = KeycapState(
          press: press == null && isPressed ? 1 : 0,
          isActive: isPressed || _isToggleActive,
          isHovered: isHovered,
          isFocused: _isVisuallyFocused,
          isMarked: mark != null,
          focusScale: _isVisuallyFocused
              ? (_effectiveTheme.effectiveFocus.scale ?? 1)
              : 1,
        );
        final colors = KeycapColors(
          key: _getKeyColor(false, isHovered, _isVisuallyFocused),
          rim: _rimColor(_getKeyColor(false, isHovered, _isVisuallyFocused)),
          pressed: _getKeyColor(true, isHovered, _isVisuallyFocused),
          legend: _foregroundColor,
        );
        final keyContent = _withPressTravel(
          content(
            faceBounds: faceBounds,
            frontLegendBounds: frontBounds,
            homingBounds: geometry.legendBounds,
          ),
          keycap: keycap,
          size: geometry.outline.getBounds().size,
          press: press,
          isPressed: isPressed,
        );
        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: KeycapPainter(
                  style: keycap,
                  geometry: geometry,
                  state: state,
                  colors: colors,
                  border: border,
                  shadows: shadows,
                  roundedRect:
                      (shape == null || shape is RectangleKeyShape) &&
                          cutouts.isEmpty
                      ? borderRadius
                            .resolve(Directionality.maybeOf(context))
                            .toRRect(Offset.zero & constraints.biggest)
                      : null,
                  press: press,
                ),
              ),
            ),
            clipped(keyContent),
          ],
        );
      },
    );
  }

  /// [child] moved with the cap's face while it is pressed.
  ///
  /// The travel is paint only, from the same press animation the cap paints
  /// with: the offset is asked of [keycap] at the press being painted, so a
  /// face that moves by more than a straight line still carries its legends,
  /// without a relayout.
  Widget _withPressTravel(
    Widget child, {
    required KeycapStyle keycap,
    required Size size,
    required Animation<double>? press,
    required bool isPressed,
  }) {
    // A cap whose face does not move keeps its legends bare.
    if (keycap.pressOffset(size, 1) == Offset.zero) return child;
    if (press == null) {
      if (!isPressed) return child;
      return Transform.translate(
        offset: keycap.pressOffset(size, 1),
        child: child,
      );
    }
    return AnimatedBuilder(
      animation: press,
      child: child,
      builder: (context, child) => Transform.translate(
        offset: keycap.pressOffset(size, easedPress(press)),
        child: child,
      ),
    );
  }

  /// The side wall's colour under [key]: the key colour darkened.
  Color _rimColor(Color key) => Color.alphaBlend(const Color(0x38000000), key);

  _KeycapGeometryInputs? _keycapInputs;
  KeycapGeometry? _keycapGeometry;

  /// The cap's geometry for [inputs], resolved once per size, shape and
  /// style.
  KeycapGeometry _resolvedKeycapGeometry(_KeycapGeometryInputs inputs) {
    final cached = _keycapGeometry;
    if (cached != null && _keycapInputs == inputs) return cached;
    final rect = Offset.zero & inputs.size;
    final shape = inputs.shape;
    Path outline;
    if (shape == null || shape is RectangleKeyShape) {
      outline = Path()
        ..addRRect(
          inputs.borderRadius.resolve(inputs.textDirection).toRRect(rect),
        );
    } else if (shape.usesOutlineSpacing) {
      outline = shape.outlinePathFor(
        rect,
        inputs.outlineInset,
        inputs.outlineCornerRadius,
      );
    } else {
      outline = shape.pathFor(rect);
    }
    if (inputs.cutouts.isNotEmpty) {
      outline = cutKeycap(
        outline,
        rect,
        inputs.cutouts,
        isRectangular: shape == null || shape is RectangleKeyShape,
      );
    }
    final geometry = inputs.style.geometry(outline, rect);
    _keycapInputs = inputs;
    _keycapGeometry = geometry;
    return geometry;
  }

  /// This key's bounds for a selection: its keycap in the keyboard's
  /// coordinates, its turned bounds when it turns, its outline's bounds
  /// for an outline-spaced (polygon) key — whose cell overlaps its
  /// neighbours' in a tessellation — or its own rect when it was laid out
  /// by hand.
  Rect get _selectionBounds {
    final geometry = _geometry;
    if (geometry != null) {
      return selectionBoundsOf(geometry);
    }
    final renderObject = context.findRenderObject();
    if (renderObject is RenderBox && renderObject.hasSize) {
      final margin = _keycapMargin;
      return Rect.fromLTWH(
        margin.left,
        margin.top,
        max(0.0, renderObject.size.width - margin.horizontal),
        max(0.0, renderObject.size.height - margin.vertical),
      );
    }
    return Rect.zero;
  }

  /// Selects this key in select mode. No action runs and no event is
  /// sent; the host's `onKeySelected` hears of the slot instead.
  void _selectThis() {
    if (!mounted || _scope.interaction != KeyboardInteraction.select) {
      return;
    }
    final onSelected = _scope.onKeySelected;
    if (onSelected == null) return;
    onSelected(
      KeySelection(
        slotId: _slotId ?? widget.binding.fallThroughId ?? '',
        layerName: _controller.currentLayerName,
        bounds: _selectionBounds,
        binding: widget.binding,
        groupId: _groupId,
      ),
    );
  }

  /// Selects this key's group in select mode, when the host asked to
  /// hear of group selections. True when the group was selected.
  bool _selectGroup() {
    if (!mounted || _scope.interaction != KeyboardInteraction.select) {
      return false;
    }
    final group = _groupGeometry;
    final onGroupSelected = _scope.onGroupSelected;
    if (group == null || onGroupSelected == null) return false;
    onGroupSelected(
      KeyGroupSelection(
        groupId: group.id,
        layerName: _controller.currentLayerName,
        memberIds: List.unmodifiable(group.memberIds),
        bounds: group.bounds,
      ),
    );
    return true;
  }

  void _handleSelectDown(PointerDownEvent event) {
    if (_selectDownPointer != null) return;
    setState(() {
      _selectDownPointer = event.pointer;
      _selectDownPosition = event.position;
      _groupLongPressHandled = false;
    });
  }

  /// A long press in select mode selects the group, when the host asked
  /// to hear of group selections; without one it selects nothing here
  /// and the lift selects this member, as before.
  void _handleSelectLongPress() {
    if (_selectGroup()) _groupLongPressHandled = true;
  }

  void _handleSelectUp(PointerUpEvent event) {
    if (_selectDownPointer != event.pointer) return;
    final down = _selectDownPosition;
    final groupHandled = _groupLongPressHandled;
    setState(() {
      _selectDownPointer = null;
      _selectDownPosition = null;
      _groupLongPressHandled = false;
    });
    if (groupHandled) return;
    if (down != null && (event.position - down).distance <= kTouchSlop) {
      _selectThis();
    }
  }

  void _handleSelectCancel(PointerCancelEvent event) {
    if (_selectDownPointer != event.pointer) return;
    setState(() {
      _selectDownPointer = null;
      _selectDownPosition = null;
      _groupLongPressHandled = false;
    });
  }

  /// Enter or Space on the focused key selects it in select mode.
  KeyEventResult _handleSelectFocusKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final isSelect =
        event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.select ||
        event.logicalKey == LogicalKeyboardKey.space;
    if (!isSelect) return KeyEventResult.ignored;
    _selectThis();
    return KeyEventResult.handled;
  }

  /// The keycap with its margin and motion, drawn by [isPressed] and
  /// [alternatePreview] in every interaction mode.
  Widget _buildVisual(
    LayeredKeyboardScope scope, {
    required bool isPressed,
    required bool isHovered,
    required bool isSpacebarTrackpad,
    required KeyAlternate? alternatePreview,
    required double slideProgress,
  }) {
    final isMoving =
        scope.enableKeyPressAnimation &&
        !MediaQuery.disableAnimationsOf(context);
    final motion = KeyMotion(
      binding: widget.binding,
      isEnabled: isMoving,
      isPressed: isPressed,
      slide: slideProgress,
      depth: (scope.theme.effectiveMotion.keyPressDepth ?? 1.5) * _scaleFactor,
      builder: (context, motion) => _buildKeycap(
        scope,
        isPressed: isPressed,
        isHovered: isHovered,
        isSpacebarTrackpad: isSpacebarTrackpad,
        alternatePreview: isMoving ? null : alternatePreview,
        slide: motion.slide,
        press: motion.press,
      ),
    );
    // The turn is paint only: the keycap and its press motion turn
    // about the key's centre, and nothing's layout moves.
    final geometry = _geometry;
    return Padding(
      padding: _keycapMargin,
      child: geometry != null && geometry.rotation != 0
          ? RotatedPaint(rotation: geometry.rotation, child: motion)
          : motion,
    );
  }

  /// What the key is called before a host's label builder and its mark.
  String _defaultSemanticLabel(LayeredKeyboardScope scope) {
    final binding = widget.binding;
    var label = binding.resolveSemanticLabel(
      isShifted: _controller.isShifted,
      isShiftAutomatic: _controller.isShiftAutomatic,
      isCapsLocked: _controller.isCapsLockShown,
    );
    final behaviorLabel = _behaviorSemanticLabel();
    if (behaviorLabel != null && behaviorLabel.isNotEmpty) {
      label = behaviorLabel;
    }
    if (binding.semanticLabel != null || binding.action is! EnterAction) {
      return label;
    }
    final actionLabel = scope.textInputActionLabel;
    if (actionLabel != null && actionLabel.isNotEmpty) return actionLabel;
    final inputAction = scope.textInputAction;
    return inputAction == null
        ? label
        : _semanticForTextInputAction(inputAction) ?? label;
  }

  @override
  Widget build(BuildContext context) {
    _shownMark = _mark;
    final scope = _scope;
    final hasAlternates = widget.binding.alternates.isNotEmpty;
    final animationsDisabled = MediaQuery.disableAnimationsOf(context);
    final focusAnimationDuration = animationsDisabled
        ? Duration.zero
        : const Duration(milliseconds: 150);

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        var semanticsLabel = _defaultSemanticLabel(scope);
        semanticsLabel =
            scope.semanticLabelBuilder?.call(
              KeySemanticLabelDetails(
                binding: widget.binding,
                defaultLabel: semanticsLabel,
                isShifted: _controller.isShifted,
                isCapsLocked: _controller.isCapsLockShown,
                slotId: _slotId,
              ),
            ) ??
            semanticsLabel;

        final markLabel = _mark?.resolvedSemanticLabel(scope.strings);
        if (markLabel != null && markLabel.isNotEmpty) {
          semanticsLabel = semanticsLabel.isEmpty
              ? markLabel
              : '$semanticsLabel, $markLabel';
        }
        final interaction = scope.interaction;
        final isSelectMode = interaction == KeyboardInteraction.select;
        final isDisplayMode = interaction == KeyboardInteraction.display;
        final canFocus =
            !isDisplayMode && (scope.enableFocusNavigation || isSelectMode);

        final keycapMargin = _keycapMargin;

        return Semantics(
          button: !isDisplayMode,
          enabled: !isDisplayMode,
          excludeSemantics: true,
          label: semanticsLabel,
          toggled: isDisplayMode
              ? null
              : _isToggleKey
              ? _isToggleActive
              : null,
          onTap: isSelectMode
              ? _selectThis
              : isDisplayMode
              ? null
              : _activateFromSemantics,
          customSemanticsActions: isSelectMode
              ? {
                  CustomSemanticsAction(label: scope.strings.select):
                      _selectThis,
                  if (_groupGeometry != null && scope.onGroupSelected != null)
                    CustomSemanticsAction(
                      label: scope.strings.selectGroup,
                    ): () {
                      _selectGroup();
                    },
                }
              : null,
          onLongPress: isDisplayMode
              ? null
              : isSelectMode
              ? (_groupGeometry != null && scope.onGroupSelected != null
                    ? () {
                        _selectGroup();
                      }
                    : null)
              : hasAlternates
              ? _openAlternatesFromSemantics
              : widget.binding.showLongPressSemantics ??
                    widget.binding.action is CustomAction
              ? () => _runtime.longPressBinding(widget.binding)
              : null,
          child: Focus(
            canRequestFocus: canFocus,
            skipTraversal: !canFocus,
            autofocus: false,
            onFocusChange: (focused) {
              if (!mounted) return;
              setState(() => _isFocused = focused);
              if (focused) {
                _runtime.focusedBinding = widget.binding;
              } else {
                // The release belongs to the key that was pressed, not to
                // whatever the focus moves to.
                _releaseFocusPressSafely();
                if (identical(_controller.focusedBinding, widget.binding)) {
                  _runtime.focusedBinding = null;
                }
              }
            },
            onKeyEvent: interaction == KeyboardInteraction.typing
                ? (node, event) {
                    final isSelect =
                        event.logicalKey == LogicalKeyboardKey.enter ||
                        event.logicalKey == LogicalKeyboardKey.select ||
                        event.logicalKey == LogicalKeyboardKey.space;

                    if (!isSelect) return KeyEventResult.ignored;

                    if (event is KeyUpEvent) {
                      // The focus may have moved since the press; only the key it
                      // started on may tap, and it always releases.
                      final key = _focusPressedKey;
                      final controller = _focusPressedController;
                      _focusPressedKey = null;
                      _focusPressedController = null;
                      if (key != null && controller != null) {
                        if (identical(key, widget.binding) &&
                            !KeyboardRuntime.of(controller).isDeviceKey(key) &&
                            key.action is! BehaviorAction) {
                          // A behaviour press already ran onPress on the way down.
                          KeyboardRuntime.of(controller).tapBinding(key);
                        }
                        KeyboardRuntime.of(controller).releaseBinding(key);
                        scope.feedback.perform(
                          KeyboardFeedbackEvent(
                            KeyboardFeedbackType.release,
                            key: key,
                          ),
                        );
                      }
                      return KeyEventResult.handled;
                    }

                    if (event is KeyRepeatEvent) {
                      final key = _focusPressedKey;
                      final controller = _focusPressedController;
                      if (key != null &&
                          controller != null &&
                          identical(key, widget.binding) &&
                          !KeyboardRuntime.of(controller).isDeviceKey(key)) {
                        KeyboardRuntime.of(controller).repeatBinding(key);
                      }
                      return KeyEventResult.handled;
                    }

                    // A down without its up, such as another select key while one
                    // is held: let the old press go first.
                    _releaseFocusPressSafely();
                    _focusPressedKey = widget.binding;
                    _focusPressedController = _controller;
                    _runtime.pressBinding(widget.binding);
                    scope.feedback.perform(
                      KeyboardFeedbackEvent(
                        KeyboardFeedbackType.press,
                        key: widget.binding,
                      ),
                    );
                    return KeyEventResult.handled;
                  }
                : _handleSelectFocusKey,
            child: AnimatedScale(
              scale: _isVisuallyFocused
                  ? (_effectiveTheme.effectiveFocus.scale ?? 1.0)
                  : 1.0,
              duration: focusAnimationDuration,
              curve: Curves.easeOutCubic,
              child: _centeredInBounds(
                interaction == KeyboardInteraction.typing
                    ? KeyGestureHandler(
                        canSlideToAlternate: widget.showHint,
                        slotId: _slotId,
                        groupId: _groupId,
                        binding: widget.binding,
                        controller: _controller,
                        theme: _baseTheme,
                        scaleFactor: _scaleFactor,
                        onPressPopupShow: _showPressPopup,
                        onPressPopupRemove: _removePressPopup,
                        isPressedOverride: _isPressedGlobally,
                        keycapMargin: keycapMargin,
                        anchorRect: _anchorLocalRect,
                        rotation: _geometry?.rotation ?? 0,
                        builder:
                            (
                              context,
                              isPressed,
                              isLongPressing,
                              highlightedIndex,
                              isHovered,
                              isSpacebarTrackpad,
                              slideProgress,
                            ) {
                              final previewAlternate =
                                  !isLongPressing &&
                                      highlightedIndex >= 0 &&
                                      highlightedIndex < _alternates.length
                                  ? _alternates[highlightedIndex]
                                  : null;
                              final behaviorPreview = _runtime
                                  .behaviorPreviewForBinding(widget.binding);
                              // Visual margin lives INSIDE the gesture handler so the
                              // entire flex cell stays tappable edge-to-edge.
                              return _buildVisual(
                                scope,
                                isPressed: isPressed,
                                isHovered: isHovered,
                                isSpacebarTrackpad: isSpacebarTrackpad,
                                alternatePreview:
                                    behaviorPreview ?? previewAlternate,
                                slideProgress: slideProgress,
                              );
                            },
                      )
                    : MouseRegion(
                        cursor: SystemMouseCursors.click,
                        onEnter: (_) => setState(() => _isHovered = true),
                        onExit: (_) => setState(() => _isHovered = false),
                        child: Listener(
                          behavior: HitTestBehavior.opaque,
                          onPointerDown: isSelectMode
                              ? _handleSelectDown
                              : null,
                          onPointerUp: isSelectMode ? _handleSelectUp : null,
                          onPointerCancel: isSelectMode
                              ? _handleSelectCancel
                              : null,
                          child: isSelectMode
                              ? RawGestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  gestures: {
                                    LongPressGestureRecognizer:
                                        GestureRecognizerFactoryWithHandlers<
                                          LongPressGestureRecognizer
                                        >(
                                          () => LongPressGestureRecognizer(
                                            duration: scope.longPressDuration,
                                          ),
                                          (instance) {
                                            instance.onLongPress =
                                                _handleSelectLongPress;
                                          },
                                        ),
                                  },
                                  child: _buildVisual(
                                    scope,
                                    isPressed:
                                        _isPressedGlobally ||
                                        _selectDownPointer != null,
                                    isHovered: _isHovered,
                                    isSpacebarTrackpad: false,
                                    alternatePreview: null,
                                    slideProgress: 0,
                                  ),
                                )
                              : _buildVisual(
                                  scope,
                                  isPressed:
                                      _isPressedGlobally ||
                                      _selectDownPointer != null,
                                  isHovered: _isHovered,
                                  isSpacebarTrackpad: false,
                                  alternatePreview: null,
                                  slideProgress: 0,
                                ),
                        ),
                      ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// [child] centred in this key's bounds, for a turned key.
  ///
  /// A turned key's box is the axis-aligned bounds of its turned cell,
  /// so its semantics rectangle and its focus rectangle are those
  /// bounds; the key itself keeps its unrotated size, centred inside.
  /// An upright key is its own box, unchanged.
  Widget _centeredInBounds(Widget child) {
    final geometry = _geometry;
    if (geometry == null || geometry.rotation == 0) return child;
    return Center(
      child: SizedBox.fromSize(size: geometry.hitBounds.size, child: child),
    );
  }
}

/// Draws the Shift arrow: outlined when off, filled when shifted, and filled
/// with a bar below under Caps Lock.
class _ShiftGlyphPainter extends CustomPainter {
  const _ShiftGlyphPainter({
    required this.color,
    required this.isShifted,
    required this.isCapsLocked,
  });

  final Color color;
  final bool isShifted;
  final bool isCapsLocked;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final filled = isShifted || isCapsLocked;
    final arrowBottom = isCapsLocked ? h * 0.72 : h * 0.84;

    final arrow = Path()
      ..moveTo(w * 0.50, h * 0.14)
      ..lineTo(w * 0.86, h * 0.50)
      ..lineTo(w * 0.66, h * 0.50)
      ..lineTo(w * 0.66, arrowBottom)
      ..lineTo(w * 0.34, arrowBottom)
      ..lineTo(w * 0.34, h * 0.50)
      ..lineTo(w * 0.14, h * 0.50)
      ..close();

    if (filled) {
      canvas.drawPath(
        arrow,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill,
      );
    }

    canvas.drawPath(
      arrow,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = (w * 0.095).clamp(1.4, 2.4)
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    if (isCapsLocked) {
      final barY = h * 0.88;
      canvas.drawLine(
        Offset(w * 0.30, barY),
        Offset(w * 0.70, barY),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = (w * 0.105).clamp(1.6, 2.6)
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_ShiftGlyphPainter oldDelegate) =>
      color != oldDelegate.color ||
      isShifted != oldDelegate.isShifted ||
      isCapsLocked != oldDelegate.isCapsLocked;
}

/// Draws a [KeyShape] and its border for a keycap.
///
/// An outline-spaced shape is drawn as its inset outline inside the rect
/// (which is then the whole cell): [inset] on every edge, corners rounded
/// by [cornerRadius]. A border stroke follows that outline, moved inward
/// by half its width. Other shapes keep drawing [KeyShape.pathFor] inside
/// the rectangle they are given, inset by the keycap margin outside.
class _KeyShapeBorder extends ShapeBorder {
  const _KeyShapeBorder({
    required this.shape,
    required this.side,
    this.inset = 0,
    this.cornerRadius = 0,
  });

  final KeyShape shape;
  final BorderSide side;

  /// How far an outline-spaced outline sits inside its cell.
  final double inset;

  /// How round an outline-spaced outline's corners are.
  final double cornerRadius;

  /// The outline [extra] further inward than this border's own outline.
  Path _outline(Rect rect, double extra) => shape.usesOutlineSpacing
      ? shape.outlinePathFor(
          rect,
          inset + extra,
          max(0.0, cornerRadius - extra),
        )
      : shape.pathFor(rect.deflate(extra));

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      _outline(rect, 0);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    final insetBy = side.width;
    if (rect.width <= insetBy * 2 || rect.height <= insetBy * 2) return Path();
    return _outline(rect, insetBy);
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.width <= 0) return;
    final path = rect.width > side.width && rect.height > side.width
        ? _outline(rect, side.width / 2)
        : _outline(rect, 0);
    canvas.drawPath(
      path,
      Paint()
        ..color = side.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = side.width,
    );
  }

  @override
  ShapeBorder scale(double t) => _KeyShapeBorder(
    shape: shape,
    side: side.scale(t),
    inset: inset * t,
    cornerRadius: cornerRadius * t,
  );

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) {
    if (a is _KeyShapeBorder) {
      return _KeyShapeBorder(
        shape: t < 0.5 ? a.shape : shape,
        side: BorderSide.lerp(a.side, side, t),
        inset: t < 0.5 ? a.inset : inset,
        cornerRadius: t < 0.5 ? a.cornerRadius : cornerRadius,
      );
    }
    return super.lerpFrom(a, t);
  }

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) {
    if (b is _KeyShapeBorder) {
      return _KeyShapeBorder(
        shape: t < 0.5 ? shape : b.shape,
        side: BorderSide.lerp(side, b.side, t),
        inset: t < 0.5 ? inset : b.inset,
        cornerRadius: t < 0.5 ? cornerRadius : b.cornerRadius,
      );
    }
    return super.lerpTo(b, t);
  }

  @override
  bool operator ==(Object other) =>
      other is _KeyShapeBorder &&
      other.shape == shape &&
      other.side == side &&
      other.inset == inset &&
      other.cornerRadius == cornerRadius;

  @override
  int get hashCode =>
      Object.hash(_KeyShapeBorder, shape, side, inset, cornerRadius);
}

/// Draws the keycap of [base] without the bites floating sensors take.
class _CutKeycapBorder extends ShapeBorder {
  const _CutKeycapBorder({
    required this.base,
    required this.cutouts,
    required this.side,
  });

  final ShapeBorder base;

  /// The bites, relative to the top-left corner of the keycap.
  final List<KeyCutout> cutouts;

  final BorderSide side;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => cutKeycap(
    base.getOuterPath(rect, textDirection: textDirection),
    rect,
    cutouts.map((cutout) => cutout.shift(rect.topLeft)),
    isRectangular: base is! _KeyShapeBorder,
  );

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect, textDirection: textDirection);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.width <= 0) return;
    final path = getOuterPath(rect, textDirection: textDirection);
    // Twice the width, clipped to the key, keeps the line inside the keycap.
    canvas
      ..save()
      ..clipPath(path)
      ..drawPath(
        path,
        Paint()
          ..color = side.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = side.width * 2,
      )
      ..restore();
  }

  @override
  ShapeBorder scale(double t) =>
      _CutKeycapBorder(base: base, cutouts: cutouts, side: side.scale(t));

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is _CutKeycapBorder
      ? _CutKeycapBorder(
          base: base,
          cutouts: cutouts,
          side: BorderSide.lerp(a.side, side, t),
        )
      : super.lerpFrom(a, t);

  @override
  bool operator ==(Object other) =>
      other is _CutKeycapBorder &&
      other.base == base &&
      listEquals(other.cutouts, cutouts) &&
      other.side == side;

  @override
  int get hashCode => Object.hash(base, Object.hashAll(cutouts), side);
}

/// What a keycap's geometry depends on, so it is resolved once.
@immutable
class _KeycapGeometryInputs {
  const _KeycapGeometryInputs({
    required this.size,
    required this.style,
    required this.shape,
    required this.cutouts,
    required this.outlineInset,
    required this.outlineCornerRadius,
    required this.borderRadius,
    required this.textDirection,
  });

  final Size size;
  final KeycapStyle style;
  final KeyShape? shape;
  final List<KeyCutout> cutouts;
  final double outlineInset;
  final double outlineCornerRadius;
  final BorderRadiusGeometry borderRadius;
  final TextDirection textDirection;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _KeycapGeometryInputs &&
          other.size == size &&
          other.style == style &&
          other.shape == shape &&
          listEquals(other.cutouts, cutouts) &&
          other.outlineInset == outlineInset &&
          other.outlineCornerRadius == outlineCornerRadius &&
          other.borderRadius == borderRadius &&
          other.textDirection == textDirection;

  @override
  int get hashCode => Object.hash(
    size,
    style,
    shape,
    Object.hashAll(cutouts),
    outlineInset,
    outlineCornerRadius,
    borderRadius,
    textDirection,
  );
}
