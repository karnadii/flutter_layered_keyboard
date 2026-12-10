import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../feedback/keyboard_feedback.dart';
import '../icons/keyboard_icons.dart';
import '../input/layered_keyboard_input.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_panel.dart';
import '../theme/keyboard_theme.dart';
import '../widgets/key_motion.dart';
import '../widgets/keyboard_bar.dart';
import '../widgets/layered_keyboard_scope.dart';
import 'clipboard_actions.dart';
import 'clipboard_panel_controller.dart';

/// A panel of the texts cut or copied with the keyboard.
///
/// Register it yourself with [panels]; the keyboard does not add it:
///
/// ```dart
/// // Keep the map and the controller out of `build`.
/// final clipboard = ClipboardPanelController(store: myStore);
/// final clipboardPanels = ClipboardPanel.panels(controller: clipboard);
///
/// LayeredKeyboardInput(
///   clipboard: clipboard,
///   keyboardBuilder: (context, details) => LayeredKeyboard(
///     controller: details.controller,
///     panels: clipboardPanels,
///     toolbar: KeyboardToolbar(
///       items: [
///         KeyboardToolbarItem(
///           semanticLabel: 'Clipboard',
///           icon: KeyboardIcons.contentPaste,
///           action: const KeyboardAction.openPanel(
///             ClipboardPanel.defaultPanelId,
///           ),
///         ),
///       ],
///     ),
///   ),
///   child: child,
/// );
/// ```
///
/// Tapping a card inserts its text into the focused field, without closing
/// the panel. A long press offers pinning and deleting the card, and both
/// are also custom semantics actions on it. While the keyboard is private
/// nothing is added, and the panel says so in one line; entries from before
/// stay usable.
class ClipboardPanel extends StatefulWidget {
  /// Creates a clipboard panel.
  const ClipboardPanel({
    super.key,
    required this.panelContext,
    this.controller,
  });

  /// Builds a ready-to-register panel map holding [ClipboardPanel] sharing
  /// [controller], or one it creates when left out.
  static Map<String, KeyboardPanel> panels({
    ClipboardPanelController? controller,
  }) {
    final shared = controller ?? ClipboardPanelController();
    return {
      defaultPanelId: KeyboardPanel(
        keepsToolbar: false,
        semanticLabel: 'Clipboard',
        builder: (context, panelContext) =>
            ClipboardPanel(panelContext: panelContext, controller: shared),
      ),
    };
  }

  /// Default panel id for the clipboard panel.
  static const String defaultPanelId = 'clipboard';

  /// Context provided by `LayeredKeyboard`.
  final KeyboardPanelContext panelContext;

  /// Optional controller holding the entries.
  final ClipboardPanelController? controller;

  @override
  State<ClipboardPanel> createState() => _ClipboardPanelState();
}

class _ClipboardPanelState extends State<ClipboardPanel> {
  static const KeyBinding _feedbackSample = KeyBinding(
    action: KeyboardAction.character(''),
  );

  ClipboardPanelController? _ownedController;

  /// The text of the card whose pin and delete actions are shown, if any.
  String? _actionText;

  ClipboardPanelController get _clipboardController =>
      widget.controller ?? (_ownedController ??= ClipboardPanelController());

  @override
  void dispose() {
    _ownedController?.dispose();
    super.dispose();
  }

  void _insert(ClipboardEntry entry) {
    LayeredKeyboardScope.maybeOf(context)?.feedback.perform(
      const KeyboardFeedbackEvent(
        KeyboardFeedbackType.press,
        key: _feedbackSample,
      ),
    );
    final panel = widget.panelContext;
    final redirected = panel.controller.redirectedTextTarget;
    final target =
        redirected ?? LayeredKeyboardInput.maybeOf(context)?.textTarget.value;
    if (target != null) {
      target.commitText(entry.text);
    } else {
      panel.controller.tapKey(
        KeyBinding(
          action: KeyboardAction.character(entry.text),
          label: entry.text,
        ),
      );
    }
  }

  void _showActions(ClipboardEntry entry) {
    LayeredKeyboardScope.maybeOf(context)?.feedback
        .perform(const KeyboardFeedbackEvent(KeyboardFeedbackType.longPress));
    setState(() => _actionText = entry.text);
  }

  void _pinOrUnpin(ClipboardEntry entry) {
    final controller = _clipboardController;
    if (entry.isPinned) {
      controller.unpin(entry);
    } else {
      controller.pin(entry);
    }
  }

  /// Reads the system clipboard once and keeps what it holds.
  ///
  /// While private nothing is read or added.
  Future<void> _addFromSystemClipboard() async {
    if (widget.panelContext.controller.isPrivate) return;
    final text = await readSystemClipboardText();
    if (!mounted) return;
    if (widget.panelContext.controller.isPrivate) return;
    if (text == null || text.isEmpty) return;
    _clipboardController.add(text);
  }

  @override
  Widget build(BuildContext context) {
    final panel = widget.panelContext;
    final theme = panel.theme;
    final scale = panel.scaleFactor;

    return ColoredBox(
      color: theme.backgroundColor,
      child: ListenableBuilder(
        listenable: _clipboardController,
        builder: (context, _) {
          final entries = _clipboardController.entries;
          final isPrivate = panel.controller.isPrivate;
          ClipboardEntry? actionEntry;
          final actionText = _actionText;
          if (actionText != null) {
            for (final entry in entries) {
              if (entry.text == actionText) {
                actionEntry = entry;
                break;
              }
            }
          }
          return Column(
            children: [
              KeyboardPanelHeader(
                backSemanticLabel: 'Close clipboard panel',
                onBack: panel.close,
                title: 'Clipboard',
                children: [
                  KeyboardBarButton(
                    key: const ValueKey('clipboard-panel-add'),
                    label: 'Add',
                    semanticLabel: 'Add from clipboard',
                    enabled: !isPrivate,
                    onPressed: () => unawaited(_addFromSystemClipboard()),
                  ),
                  KeyboardBarButton(
                    key: const ValueKey('clipboard-panel-clear'),
                    label: 'Clear',
                    semanticLabel: 'Clear clipboard',
                    enabled: entries.any((entry) => !entry.isPinned),
                    onPressed: _clipboardController.clear,
                  ),
                ],
              ),
              if (isPrivate)
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.0 * scale,
                    vertical: 4.0 * scale,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      'Private mode is on: copies are not kept here',
                      key: const ValueKey('clipboard-panel-private'),
                      style: TextStyle(
                        color:
                            theme.hintColor ??
                            theme.textColor.withValues(alpha: 0.65),
                        fontSize: 12.0 * scale,
                      ),
                    ),
                  ),
                ),
              if (actionEntry != null)
                _buildEntryActions(theme, scale, actionEntry),
              Expanded(
                child: entries.isEmpty
                    ? _buildEmpty(theme, scale)
                    : _buildGrid(theme, scale, entries),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildEntryActions(
    KeyboardTheme theme,
    double scale,
    ClipboardEntry entry,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 8.0 * scale),
      child: Row(
        children: [
          KeyboardBarButton(
            key: const ValueKey('clipboard-entry-pin'),
            label: entry.isPinned ? 'Unpin' : 'Pin',
            semanticLabel: entry.isPinned
                ? 'Unpin clipboard entry'
                : 'Pin clipboard entry',
            onPressed: () => _pinOrUnpin(entry),
          ),
          KeyboardBarButton(
            key: const ValueKey('clipboard-entry-delete'),
            label: 'Delete',
            semanticLabel: 'Delete clipboard entry',
            onPressed: () {
              _clipboardController.remove(entry);
              if (_actionText == entry.text && mounted) {
                setState(() => _actionText = null);
              }
            },
          ),
          const Spacer(),
          KeyboardBarButton(
            key: const ValueKey('clipboard-entry-close'),
            icon: KeyboardIcons.close,
            semanticLabel: 'Close entry actions',
            onPressed: () => setState(() => _actionText = null),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty(KeyboardTheme theme, double scale) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(16.0 * scale),
        child: Text(
          'No copied text yet',
          key: const ValueKey('clipboard-panel-empty'),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: theme.hintColor ?? theme.textColor.withValues(alpha: 0.65),
            fontSize: 14.0 * scale,
          ),
        ),
      ),
    );
  }

  Widget _buildGrid(
    KeyboardTheme theme,
    double scale,
    List<ClipboardEntry> entries,
  ) {
    final fontSize = 14.0 * scale;
    // A card holds three lines at the field's text scale, plus its padding,
    // so large text grows the card instead of overflowing it.
    final lineHeight = MediaQuery.textScalerOf(context).scale(fontSize) * 1.35;
    final extent = 16.0 * scale + 3 * lineHeight;
    return GridView.builder(
      key: const ValueKey('clipboard-panel-grid'),
      primary: false,
      padding: EdgeInsets.all(8.0 * scale),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 6.0 * scale,
        crossAxisSpacing: 6.0 * scale,
        mainAxisExtent: extent,
      ),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        return _ClipboardCard(
          key: ValueKey(entry.text),
          entry: entry,
          theme: theme,
          scale: scale,
          onTap: () => _insert(entry),
          onLongPress: () => _showActions(entry),
          onPinOrUnpin: () => _pinOrUnpin(entry),
          onDelete: () {
            _clipboardController.remove(entry);
            if (_actionText == entry.text && mounted) {
              setState(() => _actionText = null);
            }
          },
        );
      },
    );
  }
}

/// One copied text, which inserts on a tap and offers pinning and deleting
/// on a long press, as custom semantics actions too.
///
/// It answers a press and a mouse like a key.
class _ClipboardCard extends StatefulWidget {
  const _ClipboardCard({
    super.key,
    required this.entry,
    required this.theme,
    required this.scale,
    required this.onTap,
    required this.onLongPress,
    required this.onPinOrUnpin,
    required this.onDelete,
  });

  final ClipboardEntry entry;
  final KeyboardTheme theme;
  final double scale;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onPinOrUnpin;
  final VoidCallback onDelete;

  @override
  State<_ClipboardCard> createState() => _ClipboardCardState();
}

class _ClipboardCardState extends State<_ClipboardCard> {
  static const KeyBinding _key = KeyBinding(action: KeyboardAction.noop());

  bool _isPressed = false;
  bool _isHovered = false;
  bool _isFocused = false;
  Timer? _releaseTimer;

  void _press() {
    _releaseTimer?.cancel();
    setState(() => _isPressed = true);
  }

  /// Ends the press a moment later, for a tap a scrolling grid reports
  /// only once it is over.
  void _release() {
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
    _releaseTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = LayeredKeyboardScope.of(context);
    final theme = widget.theme;
    final entry = widget.entry;
    final scale = widget.scale;
    final isStill = MediaQuery.disableAnimationsOf(context);
    final tint = theme.textColor.withValues(alpha: 0.08);
    final rest = theme.keyColor;
    final color = _isPressed
        ? theme.keyPressedColor
        : !_isHovered
        ? rest
        : Color.alphaBlend(tint, rest);
    final focusBorder =
        theme.focus?.border ??
        BorderSide(color: theme.textColor, width: 2 * scale);

    Widget card = KeyMotion(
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
          borderRadius: BorderRadius.circular(10 * scale),
          border: Border.all(
            color: _isFocused ? focusBorder.color : const Color(0x00000000),
            width: focusBorder.width,
          ),
        ),
        alignment: AlignmentDirectional.topStart,
        child: Padding(
          padding: EdgeInsets.all(8.0 * scale),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (entry.isPinned) ...[
                Icon(
                  KeyboardIcons.pushPin,
                  size: 14.0 * scale,
                  color:
                      theme.hintColor ??
                      theme.textColor.withValues(alpha: 0.65),
                ),
                SizedBox(width: 4.0 * scale),
              ],
              Expanded(
                child: Text(
                  entry.text,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.start,
                  style: TextStyle(
                    color: theme.textColor,
                    fontSize: 14.0 * scale,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    card = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _press(),
      onTapUp: (_) => _release(),
      onTapCancel: _release,
      onTap: widget.onTap,
      onLongPress: () {
        _release();
        widget.onLongPress();
      },
      child: card,
    );

    if (scope.enableFocusNavigation) {
      card = FocusableActionDetector(
        onShowFocusHighlight: (value) => setState(() => _isFocused = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => widget.onTap(),
          ),
        },
        child: card,
      );
    }

    return Semantics(
      button: true,
      label: entry.text,
      excludeSemantics: true,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      customSemanticsActions: {
        CustomSemanticsAction(label: entry.isPinned ? 'Unpin' : 'Pin'):
            widget.onPinOrUnpin,
        const CustomSemanticsAction(label: 'Delete'): widget.onDelete,
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => _setHovered(true),
        onExit: (_) => _setHovered(false),
        child: card,
      ),
    );
  }
}
