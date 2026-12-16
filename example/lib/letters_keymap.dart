import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// The sensor id of the edit menu in [lettersKeymap].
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

/// The plain US English letters by default, with an emoji key.
///
/// A pointing stick and a radial edit menu are both opt-in, placed the
/// same way: [stick] and [menu] name the corner or edge of the letters
/// they sit on, or null leaves them out. [menuOwnKey] gives the menu a
/// key of its own in the home row instead. A menu on the stick's own
/// corner is left out, so the two never cover the same keys. [hasNumberRow]
/// puts the digit row above the letters, as in
/// `UsEnKeymap.build(hasNumberRow: true)`. [baseKeymap] (a language's letters
/// keymap, say) replaces the US base instead, and takes precedence
/// over [hasNumberRow]; with [menuOwnKey] the rebuilt home row then
/// comes from [letterRows], the base keymap's own rows. [stickKey]
/// gives the pointing stick a key of its own in the home row, between
/// G and H, as `UsEnKeymap.build(pointingStick: PointingStickPlacement.key)`
/// does — on the emoji
/// key's layout, so the demo keeps its emoji key in that mode too.
Keymap lettersKeymap({
  PointingStickPlacement? stick,
  double stickSize = UsEnKeymap.defaultPointingStickSize,
  PointingStickPlacement? menu,
  bool menuOwnKey = false,
  bool hasNumberRow = false,
  bool stickKey = false,
  Keymap? baseKeymap,
  List<List<RowItem>>? letterRows,
}) {
  if (stickKey) {
    final rows = [
      for (final row in UsEnKeymap.rowsWithEmojiKey)
        if (identical(row, UsEnKeymap.rowsWithEmojiKey[1]))
          [
            for (final item in row)
              if (item is! RowGap) ...[
                item,
                if (_isGKey(item)) const RowSensor(UsEnKeymap.pointingStickId),
              ],
          ]
        else
          row,
    ];
    final base = UsEnKeymap.build(hasEmojiKey: true);
    return base.copyWith(
      sensors: {
        ...base.sensors,
        UsEnKeymap.pointingStickId: const PointingStickSensor(),
      },
      layouts: [...base.layouts]
        ..removeWhere((layout) => layout.id == 'default'),
      layers: [
        KeyboardLayer.rows(
          'default',
          rows,
          sensorBindings: const {
            UsEnKeymap.pointingStickId: DirectionBinding.arrows(),
          },
        ),
        for (final candidate in base.layers)
          if (candidate.name != 'default') candidate,
      ],
    );
  }

  var letters =
      baseKeymap ??
      (hasNumberRow
          ? UsEnKeymap.build(hasNumberRow: true, hasEmojiKey: true)
          : UsEnKeymap.build(hasEmojiKey: true));

  FloatingSensor stickSensor() => FloatingSensor(
    UsEnKeymap.pointingStickId,
    between: [for (final letter in stick!.name.split('')) letter],
    size: stickSize,
  );

  if (menuOwnKey) {
    final layer = letters.layer('default')!;
    final rows = [
      if (hasNumberRow && baseKeymap == null) UsEnKeymap.numberRow,
      for (final row in letterRows ?? UsEnKeymap.rowsWithEmojiKey)
        if (row.any(_isGKey))
          [
            for (final item in row)
              if (item is! RowGap) ...[
                item,
                if (_isGKey(item)) const RowSensor(editMenuId),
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
      layouts: [...letters.layouts]
        ..removeWhere((layout) => layout.id == 'default'),
      layers: [
        KeyboardLayer.rows(
          'default',
          rows,
          floatingSensors: [if (stick != null) stickSensor()],
          sensorBindings: {
            ...layer.sensorBindings,
            editMenuId: _editMenuBinding,
            if (stick != null)
              UsEnKeymap.pointingStickId: const DirectionBinding.arrows(),
          },
        ),
        for (final candidate in letters.layers)
          if (candidate.name != 'default') candidate,
      ],
    );
  }

  if (stick != null) {
    letters = letters.withFloatingSensor(
      stickSensor(),
      const PointingStickSensor(),
      binding: const DirectionBinding.arrows(),
    );
  }

  if (menu == null || menu == stick) return letters;
  return letters.withFloatingSensor(
    FloatingSensor(
      editMenuId,
      between: [for (final letter in menu.name.split('')) letter],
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
    (item.action as CharacterAction).character == 'g';
