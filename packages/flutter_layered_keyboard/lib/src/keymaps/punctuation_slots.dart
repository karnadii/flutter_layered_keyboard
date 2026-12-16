import 'package:flutter/foundation.dart';

import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keymap.dart';

/// The slot ids of the punctuation keys beside the spacebar in a letters
/// keymap's default layer.
///
/// The derived field keymaps (`EmailKeymap.from`, `UrlKeymap.from` and
/// `PasswordKeymap.from`) use it to find the keys to replace without relying
/// on the characters a language types there: the key before the spacebar is
/// the comma slot (Arabic `،` as much as `,`), and the key after it is the
/// period slot.
///
/// A key is found by position first: the nearest character key before and
/// after the spacebar, within its row. When the keymap has no spacebar, or no
/// character key beside it, the slots fall back to the keys typing `,` and
/// `.` themselves.
@internal
class PunctuationSlots {
  const PunctuationSlots._({this.comma, this.period});

  /// Finds the punctuation slots of [keymap]'s default layer.
  factory PunctuationSlots.of(Keymap keymap) {
    final layerName = keymap.defaultLayerName;
    final layer = keymap.layerFor(layerName);
    final bindings = layer.bindings;
    final ids = keymap.keyIdsWhere((_) => true, layerName: layerName).toList();
    final spaceIndex = ids.indexWhere(
      (id) => bindings[id]?.action is SpaceAction,
    );
    final spaceRow = spaceIndex < 0 ? null : _rowOf(ids[spaceIndex]);

    String? nearest(int from, int step) {
      for (var index = from; index >= 0 && index < ids.length; index += step) {
        final id = ids[index];
        // Stay on the spacebar's row: the letters above are not punctuation.
        if (spaceRow != null && _rowOf(id) != spaceRow) return null;
        if (bindings[id]?.action is CharacterAction) return id;
        // Without named row slots, only the immediate neighbour is trusted.
        if (spaceRow == null) return null;
      }
      return null;
    }

    var comma = spaceIndex < 0 ? null : nearest(spaceIndex - 1, -1);
    var period = spaceIndex < 0 ? null : nearest(spaceIndex + 1, 1);
    comma ??= _typing(ids, bindings, ',');
    period ??= _typing(ids, bindings, '.');
    return PunctuationSlots._(comma: comma, period: period);
  }

  /// The slot id of the punctuation key before the spacebar, if any.
  final String? comma;

  /// The slot id of the punctuation key after the spacebar, if any.
  final String? period;

  /// The row a `KeyboardLayer.rows` slot id names, or null for another id.
  static int? _rowOf(String id) {
    final match = RegExp(r'^auto:(\d+):').firstMatch(id);
    return match == null ? null : int.parse(match.group(1)!);
  }

  /// The first slot in reading order typing [character], if any.
  static String? _typing(
    List<String> ids,
    Map<String, KeyBinding> bindings,
    String character,
  ) {
    for (final id in ids) {
      final action = bindings[id]?.action;
      if (action is CharacterAction && action.character == character) return id;
    }
    return null;
  }
}
