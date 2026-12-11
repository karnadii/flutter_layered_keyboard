import 'dart:async';

import 'package:flutter/widgets.dart';

import '../feedback/keyboard_feedback.dart';
import '../icons/keyboard_icons.dart';
import '../input/input_types.dart';
import '../input/layered_keyboard_input.dart';
import '../input/text_target.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_panel.dart';
import '../widgets/key_motion.dart';
import '../widgets/keyboard_bar.dart';
import '../widgets/layered_keyboard_scope.dart';

/// A panel for moving the cursor and selecting text, like the text
/// editing panel of Gboard.
///
/// Register it yourself with [panels]; the keyboard does not add it:
///
/// ```dart
/// // Keep the map out of `build`.
/// final editingPanels = TextEditingPanel.panels();
///
/// LayeredKeyboard(
///   controller: controller,
///   panels: editingPanels,
///   toolbar: KeyboardToolbar(
///     items: [
///       KeyboardToolbarItem(
///         semanticLabel: 'Text editing',
///         icon: KeyboardIcons.textFields,
///         action: const KeyboardAction.openPanel(
///           TextEditingPanel.defaultPanelId,
///         ),
///       ),
///     ],
///   ),
/// )
/// ```
///
/// The tall side keys move the cursor left and right, holding one keeps
/// moving; the middle column moves between lines and toggles selecting,
/// where the arrows extend the selection instead of moving the cursor.
/// The side column selects all, copies and pastes, and the bottom row
/// jumps to the start or end of the line and deletes the previous word.
///
/// Every key dispatches the matching [KeyboardAction], so the panel
/// works in the fields of `LayeredKeyboardInput`, through a
/// `TextInputHandler`, and as events for a host of its own. Extending a
/// selection goes through the focused field's own selection actions
/// where it has one; elsewhere the same keys move the cursor.
class TextEditingPanel extends StatefulWidget {
  /// Creates a text editing panel.
  const TextEditingPanel({super.key, required this.panelContext});

  /// Builds a ready-to-register panel map holding [TextEditingPanel].
  static Map<String, KeyboardPanel> panels() {
    return {
      defaultPanelId: KeyboardPanel(
        keepsToolbar: false,
        semanticLabel: 'Text editing',
        builder: (context, panelContext) =>
            TextEditingPanel(panelContext: panelContext),
      ),
    };
  }

  /// Default panel id for the text editing panel.
  static const String defaultPanelId = 'text-editing';

  /// Context provided by `LayeredKeyboard`.
  final KeyboardPanelContext panelContext;

  @override
  State<TextEditingPanel> createState() => _TextEditingPanelState();
}

class _TextEditingPanelState extends State<TextEditingPanel> {
  static const KeyBinding _feedbackKey = KeyBinding(
    action: KeyboardAction.character(''),
  );

  bool _isSelecting = false;
  bool _didBindTarget = false;
  TextTarget? _target;
  StreamSubscription<TextEditingValue>? _targetSubscription;

  /// The input noticing a new focused target, so this panel can follow
  /// which field its keys would edit. Cached in
  /// [didChangeDependencies], as looking it up in [dispose] would find
  /// a deactivated tree.
  LayeredKeyboardInputHandle? _input;

  TextEditingValue? get _value => _target?.value;

  bool get _hasSelection {
    final selection = _value?.selection;
    return selection != null && selection.isValid && !selection.isCollapsed;
  }

  bool get _isObscured => _target?.hints.isObscured ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didBindTarget) return;
    _didBindTarget = true;
    _input = LayeredKeyboardInput.maybeOf(context);
    _input?.textTarget.addListener(_rebindTarget);
    _rebindTarget();
  }

  @override
  void dispose() {
    _input?.textTarget.removeListener(_rebindTarget);
    _targetSubscription?.cancel();
    super.dispose();
  }

  void _rebindTarget() {
    final target = _input?.textTarget.value;
    if (identical(target, _target)) return;
    _targetSubscription?.cancel();
    _target = target;
    _targetSubscription = _target?.externalChanges.listen((_) {
      if (mounted) setState(() {});
    });
    if (mounted) setState(() {});
  }

  void _performFeedback() {
    LayeredKeyboardScope.maybeOf(context)?.feedback.perform(
      const KeyboardFeedbackEvent(
        KeyboardFeedbackType.press,
        key: _feedbackKey,
      ),
    );
  }

  /// Dispatches [action] to the keyboard, as a key press would.
  void _dispatch(KeyboardAction action) {
    _performFeedback();
    widget.panelContext.controller.tapKey(
      KeyBinding(action: action, label: ''),
    );
  }

  /// Moves the cursor with [action]. While selecting, [intent] extends
  /// the selection in the focused field instead, when it has one.
  void _move(KeyboardAction action, Intent intent) {
    if (_isSelecting && _invoke(intent)) {
      _performFeedback();
      return;
    }
    _dispatch(action);
  }

  /// Whether the focused field handled [intent].
  bool _invoke<T extends Intent>(T intent) {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null) return false;
    final action = Actions.maybeFind<T>(context, intent: intent);
    if (action == null) return false;
    final enabled = action is ContextAction<T>
        ? action.isEnabled(intent, context)
        : action.isEnabled(intent);
    if (!enabled) return false;
    Actions.maybeInvoke<T>(context, intent);
    return true;
  }

  void _toggleSelecting() {
    _performFeedback();
    setState(() => _isSelecting = !_isSelecting);
  }

  @override
  Widget build(BuildContext context) {
    final panel = widget.panelContext;
    final strings = panel.strings;
    final theme = panel.theme;
    final scale = panel.scaleFactor;
    final gap = 8.0 * scale;
    final canCopy = _hasSelection && !_isObscured;

    _EditingKey key({
      required IconData icon,
      required String label,
      required VoidCallback onPressed,
      bool repeat = false,
      bool isEnabled = true,
      bool isSelected = false,
      bool isActionSurface = false,
    }) => _EditingKey(
      semanticLabel: label,
      scale: scale,
      icon: icon,
      isEnabled: isEnabled,
      isSelected: isSelected,
      isActionSurface: isActionSurface,
      repeat: repeat,
      onPressed: onPressed,
    );

    return ColoredBox(
      color: theme.backgroundColor,
      child: Column(
        children: [
          KeyboardPanelHeader(
            backSemanticLabel: strings.back,
            onBack: panel.close,
            title: strings.textEditing,
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(gap, 4.0 * scale, gap, gap),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // One row unit: the bottom row is one unit tall and
                  // the side columns divide the rest into three, so
                  // Delete is exactly the size of Paste beside it.
                  final rawUnit = (constraints.maxHeight - 3 * gap) / 4;
                  final unit = rawUnit > 0 ? rawUnit : 0.0;
                  // One top-row column unit wide, so the bottom row
                  // lines up with the columns above it. Home and End
                  // split what is left of Delete's column equally.
                  final columnUnit = (constraints.maxWidth - 3 * gap) / 19;
                  final homeEndWidth = 7 * columnUnit + gap / 2;
                  return Column(
                    children: [
                      SizedBox(
                        height: 3 * unit + 2 * gap,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              flex: 5,
                              child: key(
                                icon: KeyboardIcons.chevronLeft,
                                label: strings.moveCursorLeft,
                                repeat: true,
                                onPressed: () => _move(
                                  const KeyboardAction.arrowLeft(),
                                  const ExtendSelectionByCharacterIntent(
                                    forward: false,
                                    collapseSelection: false,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: gap),
                            Expanded(
                              flex: 4,
                              child: Column(
                                children: [
                                  Expanded(
                                    child: key(
                                      icon: KeyboardIcons.chevronUp,
                                      label: strings.moveCursorUp,
                                      repeat: true,
                                      onPressed: () => _move(
                                        const KeyboardAction.arrowUp(),
                                        const ExtendSelectionVerticallyToAdjacentLineIntent(
                                          forward: false,
                                          collapseSelection: false,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: gap),
                                  Expanded(
                                    child: _EditingKey(
                                      semanticLabel: strings.select,
                                      scale: scale,
                                      label: strings.select,
                                      isSelected: _isSelecting,
                                      onPressed: _toggleSelecting,
                                    ),
                                  ),
                                  SizedBox(height: gap),
                                  Expanded(
                                    child: key(
                                      icon: KeyboardIcons.chevronDown,
                                      label: strings.moveCursorDown,
                                      repeat: true,
                                      onPressed: () => _move(
                                        const KeyboardAction.arrowDown(),
                                        const ExtendSelectionVerticallyToAdjacentLineIntent(
                                          forward: true,
                                          collapseSelection: false,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(width: gap),
                            Expanded(
                              flex: 5,
                              child: key(
                                icon: KeyboardIcons.chevronRight,
                                label: strings.moveCursorRight,
                                repeat: true,
                                onPressed: () => _move(
                                  const KeyboardAction.arrowRight(),
                                  const ExtendSelectionByCharacterIntent(
                                    forward: true,
                                    collapseSelection: false,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: gap),
                            Expanded(
                              flex: 5,
                              child: Column(
                                children: [
                                  Expanded(
                                    child: _EditingKey(
                                      semanticLabel: strings.selectAll,
                                      scale: scale,
                                      label: strings.selectAll,
                                      isActionSurface: true,
                                      onPressed: () => _dispatch(
                                        const KeyboardAction.selectAll(),
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: gap),
                                  Expanded(
                                    child: _EditingKey(
                                      semanticLabel: strings.copy,
                                      scale: scale,
                                      label: strings.copy,
                                      isActionSurface: true,
                                      isEnabled: canCopy,
                                      onPressed: () => _dispatch(
                                        const KeyboardAction.copy(),
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: gap),
                                  Expanded(
                                    child: _EditingKey(
                                      semanticLabel: strings.paste,
                                      scale: scale,
                                      label: strings.paste,
                                      isActionSurface: true,
                                      onPressed: () => _dispatch(
                                        const KeyboardAction.paste(),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: gap),
                      SizedBox(
                        height: unit,
                        child: Row(
                          children: [
                            SizedBox(
                              width: homeEndWidth,
                              child: key(
                                icon: KeyboardIcons.firstPage,
                                label: strings.moveToStartOfLine,
                                repeat: true,
                                onPressed: () => _move(
                                  const KeyboardAction.home(),
                                  const ExtendSelectionToLineBreakIntent(
                                    forward: false,
                                    collapseSelection: false,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: gap),
                            SizedBox(
                              width: homeEndWidth,
                              child: key(
                                icon: KeyboardIcons.lastPage,
                                label: strings.moveToEndOfLine,
                                repeat: true,
                                onPressed: () => _move(
                                  const KeyboardAction.end(),
                                  const ExtendSelectionToLineBreakIntent(
                                    forward: true,
                                    collapseSelection: false,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: gap),
                            SizedBox(
                              width: 5 * columnUnit,
                              child: key(
                                icon: KeyboardIcons.backspace,
                                label: strings.deletePreviousWord,
                                repeat: true,
                                onPressed: () => _dispatch(
                                  const KeyboardAction.deleteWord(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One key of the panel: a large cap that answers a press and a mouse
/// like a key, and repeats while held when [repeat] is set.
class _EditingKey extends StatefulWidget {
  const _EditingKey({
    required this.semanticLabel,
    required this.scale,
    required this.onPressed,
    this.icon,
    this.label,
    this.isEnabled = true,
    this.isSelected = false,
    this.isActionSurface = false,
    this.repeat = false,
  }) : assert(icon != null || label != null, 'A key needs an icon or label');

  /// Spoken name of the key.
  final String semanticLabel;

  /// The keyboard's scale.
  final double scale;

  /// What the key shows. Exactly one of [icon] and [label] is set.
  final IconData? icon;

  /// Text shown when [icon] is null.
  final String? label;

  /// Whether the key can be pressed.
  final bool isEnabled;

  /// Whether the key is on, such as the Select toggle while selecting.
  final bool isSelected;

  /// Whether the key sits on the action surface, like the keys beside it
  /// in the side column.
  final bool isActionSurface;

  /// Whether holding the key keeps pressing it.
  final bool repeat;

  /// Called when the key goes down, and while held when [repeat] is set.
  final VoidCallback onPressed;

  @override
  State<_EditingKey> createState() => _EditingKeyState();
}

class _EditingKeyState extends State<_EditingKey> {
  static const KeyBinding _key = KeyBinding(action: KeyboardAction.noop());

  bool _isPressed = false;
  bool _isHovered = false;
  bool _isFocused = false;
  Timer? _repeatTimer;
  Timer? _releaseTimer;

  void _pressDown() {
    if (!widget.isEnabled) return;
    _releaseTimer?.cancel();
    _repeatTimer?.cancel();
    setState(() => _isPressed = true);
    widget.onPressed();
    if (widget.repeat) {
      _repeatTimer = Timer(const Duration(milliseconds: 400), () {
        _repeatTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
          if (mounted) widget.onPressed();
        });
      });
    }
  }

  void _pressUp() {
    _repeatTimer?.cancel();
    _repeatTimer = null;
    _releaseTimer?.cancel();
    _releaseTimer = Timer(const Duration(milliseconds: 60), () {
      if (mounted) setState(() => _isPressed = false);
    });
  }

  void _setHovered(bool value) {
    if (mounted && value != _isHovered) setState(() => _isHovered = value);
  }

  @override
  void dispose() {
    _repeatTimer?.cancel();
    _releaseTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = LayeredKeyboardScope.of(context);
    final theme = scope.theme;
    final scale = widget.scale;
    final isEnabled = widget.isEnabled;
    final isStill = MediaQuery.disableAnimationsOf(context);
    final rest = widget.isActionSurface
        ? theme.actionKeyColor ?? theme.keyColor
        : theme.keyColor;
    final Color color;
    if (_isPressed && isEnabled) {
      color = theme.keyPressedColor;
    } else if (widget.isSelected) {
      color =
          theme.primaryKeyColor?.withValues(alpha: 0.18) ??
          theme.keyPressedColor;
    } else if (_isHovered && isEnabled) {
      color = Color.alphaBlend(theme.textColor.withValues(alpha: 0.08), rest);
    } else {
      color = rest;
    }
    final foreground = isEnabled
        ? widget.isActionSurface
              ? theme.actionIconColor ?? theme.textColor
              : theme.textColor
        : theme.textColor.withValues(alpha: 0.35);

    Widget key = KeyMotion(
      definition: _key,
      isEnabled: scope.enableKeyPressAnimation && !isStill,
      isPressed: _isPressed,
      slide: 0,
      depth: 1.5 * scale,
      builder: (context, _) => AnimatedContainer(
        duration: _isPressed || isStill
            ? Duration.zero
            : const Duration(milliseconds: 140),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12.0 * scale),
          border: Border.all(
            color: _isFocused
                ? (theme.focus?.border ??
                          BorderSide(color: theme.textColor, width: 2 * scale))
                      .color
                : const Color(0x00000000),
            width: 2.0 * scale,
          ),
        ),
        alignment: Alignment.center,
        child: widget.icon != null
            ? Icon(
                LayeredKeyboardScope.of(context).resolveIcon(widget.icon!),
                size: 24.0 * scale,
                color: foreground,
              )
            : Text(
                widget.label!,
                maxLines: 1,
                style: TextStyle(
                  color: foreground,
                  fontSize: 15.0 * scale,
                  fontWeight: widget.isSelected ? FontWeight.w600 : null,
                ),
              ),
      ),
    );

    key = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _pressDown(),
      onTapUp: (_) => _pressUp(),
      onTapCancel: _pressUp,
      child: key,
    );

    if (scope.enableFocusNavigation) {
      key = FocusableActionDetector(
        enabled: isEnabled,
        onShowFocusHighlight: (value) => setState(() => _isFocused = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => widget.onPressed(),
          ),
        },
        child: key,
      );
    }

    return Semantics(
      button: true,
      enabled: isEnabled,
      selected: widget.isSelected,
      label: widget.semanticLabel,
      excludeSemantics: true,
      onTap: isEnabled ? widget.onPressed : null,
      child: MouseRegion(
        cursor: isEnabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => _setHovered(true),
        onExit: (_) => _setHovered(false),
        child: key,
      ),
    );
  }
}
