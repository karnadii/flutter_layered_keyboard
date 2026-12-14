import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../icons/keyboard_icons.dart';
import '../widgets/layered_keyboard_scope.dart';
import '../theme/keyboard_theme.dart';

/// The default strip above the device keyboard that leads back to the app's
/// keyboard.
class KeyboardSwitchBar extends StatelessWidget {
  /// Creates a bar that calls [onPressed] when its button is tapped.
  const KeyboardSwitchBar({super.key, required this.onPressed});

  /// Switches to the app's keyboard.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = KeyboardTheme.forPlatform(
      defaultTargetPlatform,
      MediaQuery.platformBrightnessOf(context),
    );
    return ColoredBox(
      color: theme.board.backgroundColor,
      child: Align(
        heightFactor: 1,
        alignment: AlignmentDirectional.centerEnd,
        child: Semantics(
          container: true,
          button: true,
          label: 'Use app keyboard',
          excludeSemantics: true,
          onTap: onPressed,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  Icon(
                    LayeredKeyboardScope.maybeOf(
                          context,
                        )?.resolveIcon(KeyboardIcons.swapHoriz) ??
                        KeyboardIcons.swapHoriz,
                    size: 20,
                    color: theme.textColor,
                  ),
                  Text(
                    'App keyboard',
                    style: TextStyle(
                      color: theme.textColor,
                      fontSize: 14,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
