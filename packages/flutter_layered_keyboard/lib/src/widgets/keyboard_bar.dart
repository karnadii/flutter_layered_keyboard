import 'dart:math' show max, min;

import 'package:flutter/widgets.dart';

import '../feedback/keyboard_feedback.dart';
import '../icons/keyboard_icons.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_strings.dart';
import '../theme/keyboard_theme.dart';
import 'layered_keyboard_scope.dart';

/// Height of the toolbar and the suggestion strip, before the keyboard's scale
/// factor. The header of a panel adds the gap to its content.
const double keyboardBarHeight = 44;

/// How long the surface of a bar button takes to change.
const Duration _changeDuration = Duration(milliseconds: 160);

/// Where a bar is, which decides the room around its buttons.
///
/// A minor release may add values: end a `switch` with a default case.
enum KeyboardBarPlacement {
  /// Right above the keys, whose own spacing is part of the gap below.
  aboveKeys,

  /// At the top of a panel. The buttons are where they are above the keys, and
  /// the bar is taller by the gap that the keys would add.
  panelTop,

  /// At the bottom of a panel, with the buttons in the middle.
  panelBottom,
}

/// The sizes that the strips above the keys share, so that one can take the
/// place of another without anything moving.
@immutable
final class KeyboardBarMetrics {
  /// The sizes of a strip that is [height] tall before scaling.
  ///
  /// Strips shrink with the keyboard on narrow screens but never grow, to leave
  /// the room to the keys. The gap above the buttons matches the one to the
  /// keycaps or the panel's content.
  factory KeyboardBarMetrics.of(
    LayeredKeyboardScope scope, {
    double height = keyboardBarHeight,
    KeyboardBarPlacement placement = KeyboardBarPlacement.aboveKeys,
  }) {
    final theme = scope.theme;
    final scale = min(scope.scaleFactor, 1.0);
    final space = min(_verticalSpace, height) * scale;
    // The keycaps already sit half a row gap, plus any padding, below the bar.
    final gapToKeys =
        theme.effectiveVerticalKeySpacing / 2 +
        theme.board.padding.top * scope.scaleFactor;
    final gap = min((space + gapToKeys) / 2, space);
    final (top, bottom) = switch (placement) {
      KeyboardBarPlacement.aboveKeys => (gap, space - gap),
      KeyboardBarPlacement.panelTop => (gap, gap),
      KeyboardBarPlacement.panelBottom => (space / 2, space / 2),
    };
    final buttonSize = height * scale - space;
    final side = _buttonGap / 2 * scale;
    final insets = keycapInsets(scope);
    return KeyboardBarMetrics._(
      scale: scale,
      height: buttonSize + top + bottom,
      buttonSize: buttonSize,
      buttonMargin: EdgeInsets.fromLTRB(side, top, side, bottom),
      padding: EdgeInsets.only(
        left: max(insets.left - side, 0),
        right: max(insets.right - side, 0),
      ),
    );
  }

  const KeyboardBarMetrics._({
    required this.scale,
    required this.height,
    required this.buttonSize,
    required this.buttonMargin,
    required this.padding,
  });

  /// Room between the edges of the keyboard and the outer keycaps.
  static EdgeInsets keycapInsets(LayeredKeyboardScope scope) {
    final padding = scope.theme.board.padding * scope.scaleFactor;
    final gap = scope.theme.effectiveHorizontalKeySpacing;
    return EdgeInsets.only(
      left: padding.left + gap,
      right: padding.right + gap,
    );
  }

  static const double _verticalSpace = 8;
  static const double _buttonGap = 4;

  /// Scale of everything in the bar.
  final double scale;

  /// Height of the bar.
  final double height;

  /// Height of a button, and the diameter of a round one.
  final double buttonSize;

  /// Room around a button. It is part of the button's touch area.
  final EdgeInsets buttonMargin;

  /// Room at the ends of the bar, which lines the outer buttons up with the
  /// outer keycaps.
  final EdgeInsets padding;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardBarMetrics &&
          other.scale == scale &&
          other.height == height &&
          other.buttonSize == buttonSize &&
          other.buttonMargin == buttonMargin &&
          other.padding == padding;

  @override
  int get hashCode =>
      Object.hash(scale, height, buttonSize, buttonMargin, padding);
}

/// A strip of [KeyboardBarButton]s and other [children].
final class KeyboardBar extends StatelessWidget {
  /// Creates a strip that is [height] tall before scaling.
  const KeyboardBar({
    super.key,
    required this.children,
    this.height = keyboardBarHeight,
    this.placement = KeyboardBarPlacement.aboveKeys,
  });

  /// What the strip shows, from the leading to the trailing edge.
  final List<Widget> children;

  /// Height before the keyboard's scale factor.
  final double height;

  /// Where the strip is.
  final KeyboardBarPlacement placement;

  @override
  Widget build(BuildContext context) {
    final metrics = KeyboardBarMetrics.of(
      LayeredKeyboardScope.of(context),
      height: height,
      placement: placement,
    );
    return _KeyboardBarScope(
      metrics: metrics,
      child: SizedBox(
        height: metrics.height,
        child: Padding(
          padding: metrics.padding,
          child: Row(children: children),
        ),
      ),
    );
  }
}

class _KeyboardBarScope extends InheritedWidget {
  const _KeyboardBarScope({required this.metrics, required super.child});

  final KeyboardBarMetrics metrics;

  @override
  bool updateShouldNotify(_KeyboardBarScope oldWidget) =>
      metrics != oldWidget.metrics;
}

/// The top strip of a panel: a round back button, then a [title] or other
/// [children].
///
/// Its buttons are where those of the toolbar are, so a panel with
/// `KeyboardPanel.showToolbar` off takes the toolbar's place without a jump.
/// The gap below them is part of the header, so content can follow right away.
///
/// ```dart
/// KeyboardPanel(
///   showToolbar: false,
///   builder: (context, panel) => Column(
///     children: [
///       KeyboardPanelHeader(onBack: panel.close, title: 'Clipboard'),
///       Expanded(child: ClipboardList(panel: panel)),
///     ],
///   ),
/// )
/// ```
final class KeyboardPanelHeader extends StatelessWidget {
  /// Creates a header. It must be below a `LayeredKeyboard`, as every panel is.
  const KeyboardPanelHeader({
    super.key,
    required this.onBack,
    this.backSemanticLabel,
    this.backIcon = KeyboardIcons.arrowBack,
    this.title,
    this.children = const [],
  });

  /// Called when the back button is pressed, usually
  /// `KeyboardPanelContext.close`.
  final VoidCallback onBack;

  /// Spoken name of the back button. Null takes [KeyboardStrings.back].
  final String? backSemanticLabel;

  /// Icon of the back button. [KeyboardIcons.arrowBack] by default; a panel
  /// in a mode of its own uses [KeyboardIcons.close] there instead.
  final IconData backIcon;

  /// Text after the back button. It pushes [children] to the trailing edge.
  final String? title;

  /// Widgets after the [title], such as [KeyboardBarButton]s.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scope = LayeredKeyboardScope.of(context);
    const placement = KeyboardBarPlacement.panelTop;
    final metrics = KeyboardBarMetrics.of(scope, placement: placement);
    final title = this.title;
    return KeyboardBar(
      placement: placement,
      children: [
        KeyboardBarButton(
          icon: backIcon,
          semanticLabel: backSemanticLabel ?? scope.strings.back,
          isProminent: true,
          onPressed: onBack,
        ),
        if (title != null)
          Expanded(
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                8 * metrics.scale,
                metrics.buttonMargin.top,
                metrics.buttonMargin.right,
                metrics.buttonMargin.bottom,
              ),
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: scope.theme.textColor,
                  fontSize: 15 * metrics.scale,
                  fontWeight: FontWeight.w500,
                  fontFamily: scope.theme.keyTextStyle?.fontFamily,
                  fontFamilyFallback:
                      scope.theme.keyTextStyle?.fontFamilyFallback,
                ),
              ),
            ),
          ),
        ...children,
      ],
    );
  }
}

/// The key a [KeyboardBarButton] below it reports to `KeyboardFeedback`.
///
/// The toolbar places one around the buttons it builds from its items,
/// so each button's press is told about as a press of the item's key.
/// Internal: not exported from `flutter_layered_keyboard.dart`.
class KeyboardBarFeedbackScope extends InheritedWidget {
  /// Creates a scope holding [feedbackKey] for the button in [child].
  const KeyboardBarFeedbackScope({
    super.key,
    required this.feedbackKey,
    required super.child,
  });

  /// The key `KeyboardFeedback` is told about.
  final KeyBinding feedbackKey;

  /// The feedback key above [context], or null for the plain noop key.
  static KeyBinding? maybeOf(BuildContext context) => context
      .getInheritedWidgetOfExactType<KeyboardBarFeedbackScope>()
      ?.feedbackKey;

  @override
  bool updateShouldNotify(KeyboardBarFeedbackScope oldWidget) =>
      feedbackKey != oldWidget.feedbackKey;
}

/// A button for the toolbar and the header of a panel.
///
/// An icon is round and a text label is a pill. The fill says what the button
/// is, so use it sparingly:
///
/// - An ordinary button, such as undo or clipboard, has no fill until it is
///   pressed or hovered.
/// - A [isSelected] one, such as the current tab, has a light tint.
/// - A prominent one always has a fill. Keep it for going back and for the one
///   main action of a bar, such as voice input. While [isSelected], for example
///   while recording, it takes the accent color.
///
/// `KeyboardToolbar` makes its own from `KeyboardToolbarItem`s.
final class KeyboardBarButton extends StatefulWidget {
  /// Creates a button. It must be below a `LayeredKeyboard`.
  const KeyboardBarButton({
    super.key,
    required this.semanticLabel,
    required this.onPressed,
    this.icon,
    this.label,
    this.isEnabled = true,
    this.isSelected = false,
    this.isProminent = false,
    this.fill = 0,
    this.onHoldChanged,
  }) : assert(icon != null || label != null, 'A button needs an icon or label');

  /// Spoken name of the button.
  final String semanticLabel;

  /// Callback run on press.
  final VoidCallback onPressed;

  /// Icon shown instead of [label].
  final IconData? icon;

  /// Text shown when [icon] is `null`.
  final String? label;

  /// Whether the button can be pressed.
  final bool isEnabled;

  /// Whether the button is on, such as the current tab.
  final bool isSelected;

  /// Whether the button has a fill also at rest.
  final bool isProminent;

  /// How filled the icon glyph is, 0 (outline) to 1 (solid), on the
  /// Material Symbols fill axis. 0 by default; only [icon] buttons
  /// are affected.
  final double fill;

  /// Called as a pointer goes down on the button and leaves it, for a button
  /// that repeats.
  ///
  /// [onPressed] then runs only for screen readers and the keyboard, and the
  /// callbacks give the feedback.
  final ValueChanged<bool>? onHoldChanged;

  @override
  State<KeyboardBarButton> createState() => _KeyboardBarButtonState();
}

class _KeyboardBarButtonState extends State<KeyboardBarButton> {
  bool _isPressed = false;
  bool _isFocused = false;
  bool _isHovered = false;
  int? _holdPointer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isFocused && !LayeredKeyboardScope.of(context).enableFocusNavigation) {
      _isFocused = false;
    }
  }

  @override
  void didUpdateWidget(KeyboardBarButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_holdPointer != null &&
        (!widget.isEnabled || widget.onHoldChanged == null)) {
      _holdPointer = null;
      _isPressed = false;
      oldWidget.onHoldChanged?.call(false);
    } else if (!widget.isEnabled && _isPressed) {
      _isPressed = false;
    }
  }

  @override
  void dispose() {
    if (_holdPointer != null) {
      _holdPointer = null;
      widget.onHoldChanged?.call(false);
    }
    super.dispose();
  }

  void _press() {
    if (!widget.isEnabled) return;
    if (widget.onHoldChanged == null) {
      LayeredKeyboardScope.of(context).feedback.perform(
        KeyboardFeedbackEvent(
          KeyboardFeedbackType.press,
          key:
              KeyboardBarFeedbackScope.maybeOf(context) ??
              const KeyBinding(action: KeyboardAction.noop()),
        ),
      );
    }
    widget.onPressed();
  }

  void _setPressed(bool value) {
    if (mounted && _isPressed != value) setState(() => _isPressed = value);
  }

  void _setHovered(bool value) {
    if (mounted && _isHovered != value) setState(() => _isHovered = value);
  }

  void _startHold(int pointer) {
    if (!widget.isEnabled || _holdPointer != null) return;
    _holdPointer = pointer;
    _setPressed(true);
    widget.onHoldChanged?.call(true);
  }

  void _endHold(int pointer) {
    if (_holdPointer != pointer) return;
    _holdPointer = null;
    _setPressed(false);
    widget.onHoldChanged?.call(false);
  }

  bool get _showHover => _isHovered && widget.isEnabled;

  Color? _background(KeyboardTheme theme) {
    final selected = widget.isSelected;
    if (_isPressed && widget.isEnabled) {
      final pressed = switch ((widget.isProminent, selected)) {
        (true, true) => theme.primaryKeyPressedColor,
        (true, false) => theme.actionKeyPressedColor,
        (false, _) => null,
      };
      return pressed ?? theme.keyPressedColor;
    }
    final surface = theme.actionKeyColor ?? theme.keyColor;
    final rest = switch ((widget.isProminent, selected)) {
      (true, true) => theme.primaryKeyColor ?? surface,
      (true, false) => surface,
      (false, true) =>
        theme.primaryKeyColor?.withValues(alpha: 0.18) ?? theme.keyColor,
      (false, false) => null,
    };
    if (!_showHover) return rest;
    // theme.hoverColor is tuned for keycaps and can vanish against the strip's
    // background, so tint with the text color instead.
    final tint = theme.textColor.withValues(alpha: 0.08);
    return rest == null ? tint : Color.alphaBlend(tint, rest);
  }

  Color _foreground(KeyboardTheme theme) {
    final color = switch ((widget.isProminent, widget.isSelected)) {
      (true, true) when theme.primaryKeyColor != null =>
        theme.primaryKeyTextColor,
      (true, _) => theme.actionIconColor,
      (false, _) => null,
    };
    final alpha = !widget.isEnabled
        ? 0.3
        : widget.isProminent || widget.isSelected || _showHover
        ? 1.0
        : 0.72;
    return (color ?? theme.textColor).withValues(alpha: alpha);
  }

  @override
  Widget build(BuildContext context) {
    final scope = LayeredKeyboardScope.of(context);
    final theme = scope.theme;
    final metrics =
        context
            .dependOnInheritedWidgetOfExactType<_KeyboardBarScope>()
            ?.metrics ??
        KeyboardBarMetrics.of(
          scope,
          placement: KeyboardBarPlacement.panelBottom,
        );
    final scale = metrics.scale;
    final color = _foreground(theme);

    Widget button = AnimatedContainer(
      // A press shows at once, and its end fades.
      duration: _isPressed || MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : theme.effectiveMotion.barColorDuration ?? _changeDuration,
      width: widget.icon == null ? null : metrics.buttonSize,
      height: metrics.buttonSize,
      constraints: BoxConstraints(minWidth: metrics.buttonSize),
      padding: EdgeInsets.symmetric(
        horizontal: widget.icon == null ? 12 * scale : 0,
      ),
      decoration: ShapeDecoration(
        color: _background(theme),
        shape: StadiumBorder(
          side: _isFocused
              ? theme.focus?.border ??
                    BorderSide(color: theme.textColor, width: 2)
              : BorderSide.none,
        ),
      ),
      child: Center(
        widthFactor: 1,
        child: widget.icon != null
            ? Icon(
                scope.resolveIcon(widget.icon!),
                size: 20 * scale,
                color: color,
                fill: widget.fill,
              )
            : Text(
                widget.label!,
                maxLines: 1,
                style: TextStyle(
                  color: color,
                  fontSize: 14 * scale,
                  fontWeight: widget.isSelected
                      ? FontWeight.w600
                      : FontWeight.w500,
                  fontFamily: theme.keyTextStyle?.fontFamily,
                  fontFamilyFallback: theme.keyTextStyle?.fontFamilyFallback,
                ),
              ),
      ),
    );
    // The room around the button takes touches too.
    button = Padding(padding: metrics.buttonMargin, child: button);

    button = widget.onHoldChanged == null
        ? GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => _setPressed(true),
            onTapUp: (_) => _setPressed(false),
            onTapCancel: () => _setPressed(false),
            onTap: _press,
            child: button,
          )
        : Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (event) => _startHold(event.pointer),
            onPointerUp: (event) => _endHold(event.pointer),
            onPointerCancel: (event) => _endHold(event.pointer),
            child: button,
          );

    if (scope.enableFocusNavigation) {
      button = FocusableActionDetector(
        enabled: widget.isEnabled,
        onShowFocusHighlight: (value) => setState(() => _isFocused = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => _press(),
          ),
        },
        child: button,
      );
    }

    return Semantics(
      button: true,
      enabled: widget.isEnabled,
      selected: widget.isSelected,
      label: widget.semanticLabel,
      excludeSemantics: true,
      onTap: widget.isEnabled ? _press : null,
      child: MouseRegion(
        onEnter: (_) => _setHovered(true),
        onExit: (_) => _setHovered(false),
        cursor: widget.isEnabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        child: button,
      ),
    );
  }
}
