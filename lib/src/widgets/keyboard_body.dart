import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../layout/key_geometry.dart';
import '../layout/layout_resolver.dart';
import '../models/key_definition.dart';
import '../models/key_id.dart';
import '../theme/keyboard_theme.dart';
import 'layered_keyboard_key.dart';

/// Wraps or replaces one key.
///
/// [child] is the default key for [definition]. Return it inside another
/// widget to decorate it, or return something else to replace it; a
/// replacement reads `LayeredKeyboardScope.of(context)` for the controller and
/// theme.
typedef KeyBuilder = Widget Function(
  BuildContext context,
  KeyDefinition definition,
  Widget child,
);

/// The metrics of the key area of a keyboard.
///
/// [width] is the key area's width, inside the safe area. [height] is an
/// explicit key area height, or null to size it from [bodyUnits] and the
/// layout's own units. [theme] is already scaled by [scaleFactor]; its
/// keyboard padding is scaled here.
LayoutMetrics keyboardBodyMetrics({
  required double width,
  required KeyboardTheme theme,
  required double scaleFactor,
  double? height,
  double? bodyUnits,
}) {
  final keyGap = Size(
    theme.effectiveHorizontalKeySpacing,
    theme.effectiveVerticalKeySpacing,
  );
  final keyboardPadding = theme.keyboardPadding;
  // No room for the padding: the rows take the whole height.
  final applyVerticalPadding =
      height == null || height > keyboardPadding.vertical * scaleFactor;
  return LayoutMetrics(
    width: width,
    unitHeight: theme.keyHeight * scaleFactor,
    height: height,
    bodyUnits: bodyUnits,
    keyGap: keyGap,
    padding: EdgeInsets.fromLTRB(
      keyboardPadding.left * scaleFactor + keyGap.width,
      applyVerticalPadding ? keyboardPadding.top * scaleFactor : 0.0,
      keyboardPadding.right * scaleFactor + keyGap.width,
      applyVerticalPadding ? keyboardPadding.bottom * scaleFactor : 0.0,
    ),
  );
}

/// The keys of a keyboard, placed at their resolved rectangles.
///
/// Every key is a [LayoutId] named by its [KeyId], so [KeyboardBodyLayout] can
/// place it from geometry alone. A [KeyId] keeps its element across layer
/// changes: [LayoutId] keys its child by the id.
@internal
class KeyboardBody extends StatelessWidget {
  /// Creates a key area of [size] holding [definitions] at [geometry].
  const KeyboardBody({
    super.key,
    required this.size,
    required this.geometry,
    required this.definitions,
    this.keyBuilder,
  });

  /// The size of the key area, outer padding included.
  final Size size;

  /// Where each key goes, relative to the top-left corner of the key area.
  final Map<KeyId, KeyGeometry> geometry;

  /// The key at each slot, by id.
  final Map<KeyId, KeyDefinition> definitions;

  /// Wraps or replaces each key.
  final KeyBuilder? keyBuilder;

  @override
  Widget build(BuildContext context) {
    assert(
      geometry.keys.every(definitions.containsKey),
      'Every laid-out key needs a definition',
    );
    // Reading order, so D-pad focus and semantics follow the physical grid even
    // when the tree lists cells in another order.
    final ids = geometry.keys.toList()
      ..sort(
        (a, b) => geometry[a]!.focusOrder.compareTo(geometry[b]!.focusOrder),
      );
    return SizedBox.fromSize(
      size: size,
      child: CustomMultiChildLayout(
        delegate: KeyboardBodyLayout(geometry),
        children: [
          // A pressed key repaints on its own, not with the whole keyboard.
          for (final id in ids)
            LayoutId(
              id: id,
              child: RepaintBoundary(child: _buildKey(context, id)),
            ),
        ],
      ),
    );
  }

  Widget _buildKey(BuildContext context, KeyId id) {
    final definition = definitions[id]!;
    final key = LayeredKeyboardKey(definition: definition);
    return keyBuilder?.call(context, definition, key) ?? key;
  }
}

/// Places every child of a [KeyboardBody] at its resolved hit bounds.
@internal
class KeyboardBodyLayout extends MultiChildLayoutDelegate {
  /// Creates a delegate for [geometry].
  KeyboardBodyLayout(this.geometry);

  /// Where each key goes.
  final Map<KeyId, KeyGeometry> geometry;

  @override
  void performLayout(Size size) {
    for (final entry in geometry.entries) {
      if (!hasChild(entry.key)) continue;
      final hitBounds = entry.value.hitBounds;
      layoutChild(entry.key, BoxConstraints.tight(hitBounds.size));
      positionChild(entry.key, hitBounds.topLeft);
    }
  }

  @override
  bool shouldRelayout(KeyboardBodyLayout oldDelegate) =>
      oldDelegate.geometry != geometry;
}
