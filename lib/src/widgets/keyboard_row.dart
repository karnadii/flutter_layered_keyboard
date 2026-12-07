import 'package:flutter/widgets.dart';

import '../models/key_definition.dart';
import '../models/keyboard_action.dart';
import 'layered_keyboard.dart' show KeyBuilder;
import 'layered_keyboard_key.dart';
import 'layered_keyboard_scope.dart';

/// One horizontal row of keys inside a `LayeredKeyboard`.
///
/// The row owns the [Expanded] around each key, sized by [KeyDefinition.flex],
/// so a [keyBuilder] can return any widget.
class KeyboardRow extends StatelessWidget {
  /// Creates a row of [keys].
  const KeyboardRow({super.key, required this.keys, this.keyBuilder});

  /// The keys, from left to right.
  final List<KeyDefinition> keys;

  /// Wraps or replaces each key.
  final KeyBuilder? keyBuilder;

  @override
  Widget build(BuildContext context) {
    final scope = LayeredKeyboardScope.of(context);
    final theme = scope.theme;

    return SizedBox(
      height: theme.keyHeight * scope.scaleFactor,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: theme.effectiveHorizontalKeySpacing,
        ),
        child: Row(
          // Keymap rows are physical positions, so a right-to-left app must
          // not mirror them.
          textDirection: TextDirection.ltr,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final definition in keys)
              Expanded(
                flex: (definition.flex * 1000).round().clamp(1, 10000),
                child: _buildKey(context, definition),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildKey(BuildContext context, KeyDefinition definition) {
    if (definition.action is SpacerAction) return const SizedBox.shrink();
    final key = LayeredKeyboardKey(definition: definition);
    return keyBuilder?.call(context, definition, key) ?? key;
  }
}
