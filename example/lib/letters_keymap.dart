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
/// G and H on the US layout, as
/// `UsEnKeymap.build(pointingStick: PointingStickPlacement.key)` does —
/// on [baseKeymap]'s layout when given, with its rows from [letterRows],
/// so the demo keeps its emoji key in that mode too.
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
  final rows = letterRows ?? UsEnKeymap.rowsWithEmojiKey;
  if (stickKey) {
    final base = baseKeymap ?? UsEnKeymap.build(hasEmojiKey: true);
    final home = _homeRowIndex(rows);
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
          [
            for (var index = 0; index < rows.length; index++)
              if (index == home)
                _insertHomeSensor(
                  rows[index],
                  const RowSensor(UsEnKeymap.pointingStickId),
                )
              else
                rows[index],
          ],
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
    final menuRows = [
      if (hasNumberRow && baseKeymap == null) UsEnKeymap.numberRow,
      ...rows,
    ];
    final home = _homeRowIndex(menuRows);
    final rowsWithMenu = [
      for (var index = 0; index < menuRows.length; index++)
        if (index == home)
          _insertHomeSensor(menuRows[index], const RowSensor(editMenuId))
        else
          menuRows[index],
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
          rowsWithMenu,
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

/// The index of the home row: the second row after an optional number row.
int _homeRowIndex(List<List<RowItem>> rows) {
  final startsWithNumberRow = rows.isNotEmpty && _isNumberRow(rows.first);
  final home = (startsWithNumberRow ? 1 : 0) + 1;
  return rows.isEmpty ? 0 : home.clamp(0, rows.length - 1);
}

bool _isNumberRow(List<RowItem> row) {
  final digits = row
      .where(
        (item) =>
            item is KeyBinding &&
            item.action is CharacterAction &&
            RegExp(
              r'^\p{Nd}$',
              unicode: true,
            ).hasMatch((item.action as CharacterAction).character),
      )
      .length;
  return digits >= 10;
}

/// [row] without its gaps, with [sensor] after its fifth key unit.
///
/// That is where G and H are on the US home row: five letter keys from the
/// left. A language with other letters there keeps the same physical place.
List<RowItem> _insertHomeSensor(List<RowItem> row, RowItem sensor) {
  final result = <RowItem>[];
  var units = 0.0;
  var isInserted = false;
  for (final item in row) {
    if (item is RowGap) continue;
    result.add(item);
    units += switch (item) {
      RowSpan(:final flex) => flex,
      _ => 1,
    };
    if (!isInserted && units >= 5) {
      result.add(sensor);
      isInserted = true;
    }
  }
  if (!isInserted) result.add(sensor);
  return result;
}
