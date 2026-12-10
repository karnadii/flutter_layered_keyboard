import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// The region id of the edit menu in [lettersKeymap].
const editMenuId = 'editMenu';

/// The letters with a pointing stick that moves the cursor, and a radial menu
/// for editing.
///
/// The two sit on neighbouring corners of G and V. Null [stick] leaves the
/// stick out.
KeyboardKeymap lettersKeymap({
  PointingStickPlacement? stick = PointingStickPlacement.ghvb,
  double stickSize = UsEnKeymap.defaultPointingStickSize,
  bool hasEditMenu = true,
}) {
  final letters = stick == null
      ? UsEnKeymap.defaultKeymap
      : UsEnKeymap.withPointingStick(placement: stick, size: stickSize);
  final corner = switch (stick) {
    // It covers a part of both corners.
    PointingStickPlacement.gv => null,
    PointingStickPlacement.fgcv => PointingStickPlacement.ghvb,
    PointingStickPlacement.ghvb || null => PointingStickPlacement.fgcv,
  };
  if (!hasEditMenu || corner == null) return letters;
  return letters.withFloatingRegion(
    FloatingRegion(
      editMenuId,
      between: [for (final letter in corner.name.split('')) KeyId(letter)],
      size: UsEnKeymap.defaultPointingStickSize,
    ),
    const RadialMenuSensor(icon: Icons.edit, semanticLabel: 'Edit menu'),
    // Copy and paste are used the most, so they are nearest to straight up.
    binding: const RadialMenuBinding([
      RadialMenuItem(
        action: KeyboardAction.undo(),
        icon: Icons.undo,
        semanticLabel: 'Undo',
      ),
      RadialMenuItem(
        action: KeyboardAction.cut(),
        icon: Icons.content_cut,
        semanticLabel: 'Cut',
      ),
      RadialMenuItem(
        action: KeyboardAction.copy(),
        icon: Icons.content_copy,
        semanticLabel: 'Copy',
      ),
      RadialMenuItem(
        action: KeyboardAction.paste(),
        icon: Icons.content_paste,
        semanticLabel: 'Paste',
      ),
      RadialMenuItem(
        action: KeyboardAction.selectAll(),
        icon: Icons.select_all,
        semanticLabel: 'Select all',
      ),
    ]),
  );
}
