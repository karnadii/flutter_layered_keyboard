import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../widgets/key_motion.dart';
import '../widgets/layered_keyboard_scope.dart';

/// One emoji or kaomoji of a grid, which answers a press and a mouse like a
/// key.
@internal
class EmojiButton extends StatefulWidget {
  /// Creates a button that shows [child].
  const EmojiButton({
    super.key,
    required this.semanticLabel,
    required this.scale,
    required this.onPressed,
    required this.child,
    this.color,
  });

  /// Spoken name of the emoji.
  final String semanticLabel;

  /// The keyboard's scale.
  final double scale;

  /// Called on a tap.
  final VoidCallback onPressed;

  /// The emoji itself.
  final Widget child;

  /// The surface at rest. Null has none.
  final Color? color;

  @override
  State<EmojiButton> createState() => _EmojiButtonState();
}

class _EmojiButtonState extends State<EmojiButton> {
  static const KeyBinding _key = KeyBinding(action: KeyboardAction.noop());

  bool _isPressed = false;
  bool _isHovered = false;
  Timer? _releaseTimer;

  void _press() {
    _releaseTimer?.cancel();
    setState(() => _isPressed = true);
  }

  /// Ends the press a moment later.
  ///
  /// A grid that scrolls reports a short tap only once it is over, with both
  /// ends at once, so nothing would show otherwise.
  void _release() {
    _releaseTimer?.cancel();
    _releaseTimer = Timer(const Duration(milliseconds: 60), () {
      setState(() => _isPressed = false);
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
    final theme = scope.theme;
    final isStill = MediaQuery.disableAnimationsOf(context);
    final scale = widget.scale;
    final rest = widget.color;
    final tint = theme.textColor.withValues(alpha: 0.08);
    final color = _isPressed
        ? theme.keyPressedColor
        : !_isHovered
        ? rest ?? theme.keyPressedColor.withValues(alpha: 0)
        : rest == null
        ? tint
        : Color.alphaBlend(tint, rest);
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      excludeSemantics: true,
      onTap: widget.onPressed,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => _setHovered(true),
        onExit: (_) => _setHovered(false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _press(),
          onTapUp: (_) => _release(),
          onTapCancel: _release,
          onTap: widget.onPressed,
          child: KeyMotion(
            definition: _key,
            isEnabled: scope.enableKeyPressAnimation && !isStill,
            isPressed: _isPressed,
            slide: 0,
            // An emoji has no keycap to lose size, so it sinks deeper.
            depth: (rest == null ? 3.5 : 1.5) * scale,
            builder: (context, _) => AnimatedContainer(
              duration: _isPressed || isStill
                  ? Duration.zero
                  : const Duration(milliseconds: 140),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(10 * scale),
              ),
              alignment: Alignment.center,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
