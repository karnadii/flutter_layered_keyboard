import 'dart:math' show min;

import 'package:flutter/widgets.dart';

import '../feedback/keyboard_feedback.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../theme/keyboard_theme.dart';
import 'layered_keyboard_scope.dart';

/// A tab in a [KeyboardToolbar] that switches the layer or keymap.
///
/// A tab shows [icon] when set, otherwise [label].
@immutable
class KeyboardToolbarTab {
  /// A tab that switches the current keymap to [layerName].
  ///
  /// The tab is disabled while the current keymap has no such layer.
  const KeyboardToolbarTab.layer(
    String this.layerName, {
    this.label,
    this.icon,
    this.semanticLabel,
  }) : keymap = null,
       assert(label != null || icon != null, 'A tab needs a label or an icon');

  /// A tab that switches to another [keymap].
  ///
  /// Pressing the selected tab returns to the keymap's default layer. Pass
  /// `KeyboardKeymap.bodyUnits` to `LayeredKeyboard.bodyUnits` if your keymaps
  /// differ in height and the keyboard should keep one.
  const KeyboardToolbarTab.keymap(
    KeyboardKeymap this.keymap, {
    this.label,
    this.icon,
    this.semanticLabel,
  }) : layerName = null,
       assert(label != null || icon != null, 'A tab needs a label or an icon');

  /// The layer this tab switches to, or `null` for a keymap tab.
  final String? layerName;

  /// The keymap this tab switches to, or `null` for a layer tab.
  final KeyboardKeymap? keymap;

  /// Text shown when [icon] is `null`.
  final String? label;

  /// Icon shown instead of [label].
  final IconData? icon;

  /// Spoken name. Defaults to [label], then to the layer or keymap name. Set
  /// this for icon-only tabs.
  final String? semanticLabel;
}

/// A button in a [KeyboardToolbar], such as undo, redo or voice input.
///
/// Provide exactly one of [action] or [onPressed]. An [action] is dispatched
/// through the keyboard controller like a key tap, so it reaches the same
/// `onKeyEvent` handler as the keys. Use [onPressed] for work the keyboard
/// knows nothing about.
@immutable
class KeyboardToolbarItem {
  /// Creates a toolbar button.
  const KeyboardToolbarItem({
    required this.semanticLabel,
    this.icon,
    this.label,
    this.action,
    this.onPressed,
    this.enabled = true,
    this.selected = false,
  }) : assert(icon != null || label != null, 'An item needs an icon or label'),
       assert(
         (action == null) != (onPressed == null),
         'Provide exactly one of action or onPressed',
       );

  /// Spoken name of the button.
  final String semanticLabel;

  /// Icon shown instead of [label].
  final IconData? icon;

  /// Text shown when [icon] is `null`.
  final String? label;

  /// Keyboard action dispatched on press.
  final KeyboardAction? action;

  /// Callback run on press.
  final VoidCallback? onPressed;

  /// Whether the button can be pressed.
  final bool enabled;

  /// Whether the button is highlighted, for example while recording.
  final bool selected;
}

/// A single compact strip of layout [tabs] and button [items] above the keys.
///
/// Pass it to `LayeredKeyboard.toolbar`. Tabs scroll sideways when they do not
/// fit, and the buttons stay at the trailing edge.
///
/// Tabs and items are plain values, so rebuild the toolbar to change their state:
///
/// ```dart
/// toolbar: ValueListenableBuilder<UndoHistoryValue>(
///   valueListenable: undoController,
///   builder: (context, history, _) => KeyboardToolbar(
///     items: [
///       KeyboardToolbarItem(
///         semanticLabel: 'Undo',
///         icon: KeyboardIcons.undo,
///         action: const KeyboardAction.undo(),
///         enabled: history.canUndo,
///       ),
///     ],
///   ),
/// ),
/// ```
class KeyboardToolbar extends StatelessWidget {
  /// Creates a toolbar. It must be below a `LayeredKeyboard` or
  /// `LayeredKeyboardHost`.
  const KeyboardToolbar({
    super.key,
    this.tabs = const [],
    this.items = const [],
    this.height = 40,
  });

  /// Layout tabs at the leading edge.
  final List<KeyboardToolbarTab> tabs;

  /// Buttons at the trailing edge.
  final List<KeyboardToolbarItem> items;

  /// Height of the strip. It shrinks with the keyboard on narrow screens but
  /// never grows, to leave the room to the keys.
  final double height;

  @override
  Widget build(BuildContext context) {
    final scope = LayeredKeyboardScope.of(context);
    final controller = scope.controller;
    final theme = scope.theme;
    final padding = theme.effectiveHorizontalKeySpacing;

    return SizedBox(
      height: height * min(scope.scaleFactor, 1),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: padding),
        child: LayoutBuilder(
          builder: (context, constraints) => ListenableBuilder(
            listenable: controller,
            builder: (context, _) => Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [for (final tab in tabs) _tab(scope, tab)],
                    ),
                  ),
                ),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * (tabs.isEmpty ? 1 : 0.6),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    // Keeps the last button, usually voice input, in view.
                    reverse: true,
                    child: Row(
                      children: [for (final item in items) _item(scope, item)],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Space around a button, placed so the gap above it matches the gap to the
  /// keys, which already sit half a row gap (plus any padding) below the strip.
  EdgeInsets _buttonMargin(LayeredKeyboardScope scope) {
    final space = min(scope.scaleFactor, 1.0) * 8;
    final gapToKeys =
        scope.theme.effectiveVerticalKeySpacing / 2 +
        scope.theme.keyboardPadding.top * scope.scaleFactor;
    final top = min((space + gapToKeys) / 2, space);
    return EdgeInsets.fromLTRB(1, top, 1, space - top);
  }

  Widget _tab(LayeredKeyboardScope scope, KeyboardToolbarTab tab) {
    final controller = scope.controller;
    final keymap = tab.keymap;
    final layerName = tab.layerName;
    // Keymaps with builders are not equal once rebuilt, so the name counts.
    final isShown =
        keymap != null &&
        (identical(controller.keymap, keymap) ||
            controller.keymap.name == keymap.name);
    final selected = keymap != null
        ? isShown
        : controller.baseLayerName == layerName;
    final enabled =
        keymap != null || controller.keymap.layers.containsKey(layerName);

    return _ToolbarButton(
      scope: scope,
      margin: _buttonMargin(scope),
      semanticLabel:
          tab.semanticLabel ?? tab.label ?? layerName ?? keymap!.name,
      icon: tab.icon,
      label: tab.label,
      selected: selected,
      enabled: enabled,
      feedbackKey: const KeyBinding(action: KeyboardAction.noop()),
      onPressed: () {
        if (keymap == null) {
          controller.switchLayer(layerName!);
        } else if (isShown) {
          controller.switchLayer(keymap.defaultLayerName);
        } else {
          controller.keymap = keymap;
        }
      },
    );
  }

  Widget _item(LayeredKeyboardScope scope, KeyboardToolbarItem item) {
    final key = KeyBinding(
      action: item.action ?? const KeyboardAction.noop(),
      semanticLabel: item.semanticLabel,
    );
    return _ToolbarButton(
      scope: scope,
      margin: _buttonMargin(scope),
      semanticLabel: item.semanticLabel,
      icon: item.icon,
      label: item.label,
      selected: item.selected,
      enabled: item.enabled,
      feedbackKey: key,
      onPressed: item.onPressed ?? () => scope.controller.tapKey(key),
    );
  }
}

class _ToolbarButton extends StatefulWidget {
  const _ToolbarButton({
    required this.scope,
    required this.margin,
    required this.semanticLabel,
    required this.icon,
    required this.label,
    required this.selected,
    required this.enabled,
    required this.feedbackKey,
    required this.onPressed,
  });

  final LayeredKeyboardScope scope;
  final EdgeInsets margin;
  final String semanticLabel;
  final IconData? icon;
  final String? label;
  final bool selected;
  final bool enabled;
  final KeyBinding feedbackKey;
  final VoidCallback onPressed;

  @override
  State<_ToolbarButton> createState() => _ToolbarButtonState();
}

class _ToolbarButtonState extends State<_ToolbarButton> {
  bool _pressed = false;
  bool _focused = false;
  bool _hovered = false;

  void _press() {
    if (!widget.enabled) return;
    widget.scope.feedback.perform(
      KeyboardFeedbackType.press,
      key: widget.feedbackKey,
    );
    widget.onPressed();
  }

  void _setPressed(bool value) {
    if (mounted && _pressed != value) setState(() => _pressed = value);
  }

  void _setHovered(bool value) {
    if (mounted && _hovered != value) setState(() => _hovered = value);
  }

  bool get _showHover => _hovered && widget.enabled;

  Color? _background(KeyboardTheme theme) {
    if (_pressed && widget.enabled) return theme.keyPressedColor;
    final selected = widget.selected
        ? theme.primaryKeyColor?.withValues(alpha: 0.18) ?? theme.keyColor
        : null;
    if (!_showHover) return selected;
    // theme.hoverColor is tuned for keycaps and can vanish against the strip's
    // background, so tint with the text color instead.
    final tint = theme.textColor.withValues(alpha: 0.08);
    return selected == null ? tint : Color.alphaBlend(tint, selected);
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.scope.theme;
    final scale = min(widget.scope.scaleFactor, 1.0);
    final alpha = !widget.enabled
        ? 0.3
        : widget.selected || _showHover
        ? 1.0
        : 0.72;
    final color = theme.textColor.withValues(alpha: alpha);
    final focusSide = theme.focus?.border;

    Widget button = Container(
      constraints: BoxConstraints(minWidth: 40 * scale),
      margin: widget.margin,
      padding: EdgeInsets.symmetric(horizontal: 10 * scale),
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: _background(theme),
        shape: StadiumBorder(
          side: _focused
              ? focusSide ?? BorderSide(color: theme.textColor, width: 2)
              : BorderSide.none,
        ),
      ),
      child: widget.icon != null
          ? Icon(widget.icon, size: 20 * scale, color: color)
          : Text(
              widget.label!,
              maxLines: 1,
              style: TextStyle(
                color: color,
                fontSize: 14 * scale,
                fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
    );
    // A Container with an alignment would otherwise fill the strip's width.
    button = IntrinsicWidth(child: button);

    button = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: _press,
      child: button,
    );

    if (widget.scope.enableFocusNavigation) {
      button = FocusableActionDetector(
        enabled: widget.enabled,
        onShowFocusHighlight: (value) => setState(() => _focused = value),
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
      enabled: widget.enabled,
      selected: widget.selected,
      label: widget.semanticLabel,
      excludeSemantics: true,
      onTap: widget.enabled ? _press : null,
      child: MouseRegion(
        onEnter: (_) => _setHovered(true),
        onExit: (_) => _setHovered(false),
        cursor: widget.enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        child: button,
      ),
    );
  }
}
