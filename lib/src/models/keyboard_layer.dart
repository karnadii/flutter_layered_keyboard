import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import 'key_definition.dart';

/// One layer of a keymap: rows of keys.
@immutable
class KeyboardLayer {
  /// Creates a layer.
  const KeyboardLayer({required this.name, required this.rows});

  /// The name keys refer to the layer by.
  final String name;

  /// The keys, row by row from the top.
  final List<List<KeyDefinition>> rows;

  /// A copy with the given fields replaced.
  KeyboardLayer copyWith({String? name, List<List<KeyDefinition>>? rows}) {
    return KeyboardLayer(name: name ?? this.name, rows: rows ?? this.rows);
  }

  /// A copy with row [index] replaced by [row].
  KeyboardLayer withRow(int index, List<KeyDefinition> row) {
    final updated = [
      for (var i = 0; i < rows.length; i++) i == index ? row : rows[i],
    ];
    return KeyboardLayer(name: name, rows: updated);
  }

  /// A copy with every key replaced by what [transform] returns.
  KeyboardLayer mapKeys(
    KeyDefinition Function(int row, int col, KeyDefinition key) transform,
  ) {
    final updated = [
      for (var r = 0; r < rows.length; r++)
        [for (var c = 0; c < rows[r].length; c++) transform(r, c, rows[r][c])],
    ];
    return KeyboardLayer(name: name, rows: updated);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardLayer &&
          other.name == name &&
          const DeepCollectionEquality().equals(other.rows, rows);

  @override
  int get hashCode =>
      Object.hash(name, const DeepCollectionEquality().hash(rows));
}
