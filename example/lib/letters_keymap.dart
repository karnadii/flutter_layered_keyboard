import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// The region id of the edit menu in [lettersKeymap].
const editMenuId = 'editMenu';

const _editMenuSensor = RadialMenuSensor(
  icon: Icons.edit,
  semanticLabel: 'Edit menu',
);

// Copy and paste are used the most, so they are nearest to straight up.
const _editMenuBinding = RadialMenuBinding([
  RadialMenuItem(
    action: KeyboardAction.deleteWord(),
    icon: KeyboardIcons.backspace,
    semanticLabel: 'Delete word',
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
]);

/// The plain US English letters by default.
///
/// A pointing stick and a radial edit menu are both opt-in, placed the
/// same way: [stick] and [menu] name the corner or edge of the letters
/// they sit on, or null leaves them out. [menuOwnKey] gives the menu a
/// key of its own in the home row instead. A menu on the stick's own
/// corner is left out, so the two never cover the same keys. [numberRow]
/// puts the digit row above the letters, as in
/// `UsEnKeymap.withNumberRow`. [baseKeymap] (a language's letters
/// keymap, say) replaces the US base instead, and takes precedence
/// over [numberRow]; with [menuOwnKey] the rebuilt home row then
/// comes from [letterRows], the base keymap's own rows.
KeyboardKeymap lettersKeymap({
  PointingStickPlacement? stick,
  double stickSize = UsEnKeymap.defaultPointingStickSize,
  PointingStickPlacement? menu,
  bool menuOwnKey = false,
  bool numberRow = false,
  KeyboardKeymap? baseKeymap,
  List<List<RowItem>>? letterRows,
}) {
  var letters =
      baseKeymap ??
      (numberRow ? UsEnKeymap.withNumberRow() : UsEnKeymap.defaultKeymap);

  FloatingRegion stickRegion() => FloatingRegion(
    UsEnKeymap.pointingStickId,
    between: [for (final letter in stick!.name.split('')) KeyId(letter)],
    size: stickSize,
  );

  if (menuOwnKey) {
    final layer = letters.layers['default']!;
    final rows = [
      if (numberRow && baseKeymap == null) UsEnKeymap.numberRow,
      for (final row in letterRows ?? UsEnKeymap.defaultRows)
        if (row.any(_isGKey))
          [
            for (final item in row)
              if (item is! RowGap) ...[
                item,
                if (_isGKey(item)) const RowRegion(editMenuId),
              ],
          ]
        else
          row,
    ];
    return letters.copyWith(
      sensors: {
        ...letters.sensors,
        editMenuId: _editMenuSensor,
        if (stick != null)
          UsEnKeymap.pointingStickId: const PointingStickSensor(),
      },
      // The rebuilt default layer brings a new layout of the same id,
      // so the old one must not stay declared beside it.
      layouts: {...letters.layouts}..remove('default'),
      layers: {
        ...letters.layers,
        'default': KeyboardLayer.rows(
          'default',
          rows,
          floatingRegions: [if (stick != null) stickRegion()],
          sensorBindings: {
            ...layer.sensorBindings,
            editMenuId: _editMenuBinding,
            if (stick != null)
              UsEnKeymap.pointingStickId: const DirectionBinding.arrows(),
          },
        ),
      },
    );
  }

  if (stick != null) {
    letters = letters.withFloatingRegion(
      stickRegion(),
      const PointingStickSensor(),
      binding: const DirectionBinding.arrows(),
    );
  }

  if (menu == null || menu == stick) return letters;
  return letters.withFloatingRegion(
    FloatingRegion(
      editMenuId,
      between: [for (final letter in menu.name.split('')) KeyId(letter)],
      size: stickSize,
    ),
    _editMenuSensor,
    binding: _editMenuBinding,
  );
}

/// Whether [item] is the G key of the home row.
bool _isGKey(RowItem item) =>
    item is KeyBinding &&
    item.action is CharacterAction &&
    (item.action as CharacterAction).value == 'g';
