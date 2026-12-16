import 'package:flutter/painting.dart' show Color;

import 'kle_alignment.dart';
import 'kle_color.dart';
import 'kle_document.dart';
import 'kle_format_exception.dart';
import 'kle_key.dart';
import 'kle_layout.dart';
import 'kle_properties.dart';

/// Interprets [document] into absolute keys, running KLE's cursor rules.
///
/// This is the only interpreter: [KleDocument.parse] and [KleDocument.rows]
/// both end here.
KleLayout interpretKleDocument(KleDocument document) {
  final interpreter = _KleInterpreter();
  final keys = <KleKey>[];
  for (var row = 0; row < document.rows.length; row++) {
    final items = document.rows[row];
    for (var k = 0; k < items.length; k++) {
      final item = items[k];
      interpreter.apply(item.properties, row: row, key: k);
      if (item is KleKeyItem) {
        interpreter.emitKey(item, row: row, key: k, keys: keys);
      }
    }
    interpreter.endRow();
  }
  return KleLayout(
    keys: List<KleKey>.unmodifiable(keys),
    metadata: document.metadata,
  );
}

/// The working state of KLE's cursor, as KLE's own deserializer keeps it.
class _KleInterpreter {
  // Carried from key to key and row to row.
  double _cursorX = 0;
  double _cursorY = 0;
  double _rotation = 0;
  double _rotationX = 0;
  double _rotationY = 0;
  int _align = 4;
  Color? _color;
  bool _ghost = false;
  String? _defaultTextColor;
  bool _hasTextColor = false;
  List<String?> _textColors = List<String?>.filled(12, null);
  double _defaultTextSize = 3;
  List<double?> _textSizes = List<double?>.filled(12, null);

  // Reset after every key.
  double _width = 1;
  double _height = 1;
  double _width2 = 1;
  double _height2 = 1;
  double _x2 = 0;
  double _y2 = 0;
  bool _nub = false;
  bool _decal = false;
  final _ids = <String>{};

  KleFormatException _bad(int row, int key, String reason) =>
      KleFormatException(row: row, key: key, reason: reason);

  /// Applies one property bag, in KLE's fixed order whatever order it is
  /// written in.
  void apply(KleProperties p, {required int row, required int key}) {
    for (final (name, value) in [
      ('x', p.x),
      ('y', p.y),
      ('w', p.w),
      ('h', p.h),
      ('x2', p.x2),
      ('y2', p.y2),
      ('w2', p.w2),
      ('h2', p.h2),
      ('r', p.r),
      ('rx', p.rx),
      ('ry', p.ry),
      ('f', p.f),
      ('f2', p.f2),
    ]) {
      if (value != null && !value.isFinite) {
        throw _bad(row, key, 'property "$name" must be finite');
      }
    }
    if (p.fa != null) {
      for (final size in p.fa!) {
        if (!size.isFinite) {
          throw _bad(row, key, 'property "fa" must hold finite sizes');
        }
      }
    }
    if (p.a != null && (p.a! < 0 || p.a! > 7)) {
      throw _bad(row, key, 'property "a" must be an integer from 0 to 7');
    }
    if (p.w != null && p.w != 0 && p.w! <= 0) {
      throw _bad(row, key, 'property "w" must be positive');
    }
    if (p.h != null && p.h != 0 && p.h! <= 0) {
      throw _bad(row, key, 'property "h" must be positive');
    }
    if (p.w2 != null && p.w2 != 0 && p.w2! <= 0) {
      throw _bad(row, key, 'property "w2" must be positive');
    }
    if (p.h2 != null && p.h2 != 0 && p.h2! <= 0) {
      throw _bad(row, key, 'property "h2" must be positive');
    }
    if (key != 0 && (p.r != null || p.rx != null || p.ry != null)) {
      throw _bad(
        row,
        key,
        'rotation can only be specified in the first property bag of a row',
      );
    }
    if (p.r != null) _rotation = p.r!;
    if (p.rx != null) _rotationX = p.rx!;
    if (p.ry != null) _rotationY = p.ry!;
    if (p.rx != null || p.ry != null) {
      _cursorX = _rotationX;
      _cursorY = _rotationY;
    }
    if (p.a != null) _align = p.a!;

    if (p.f != null && p.f != 0) {
      _defaultTextSize = p.f!;
      _textSizes = List<double?>.filled(12, null);
    }
    if (p.f2 != null && p.f2 != 0) {
      for (var slot = 1; slot < 12; slot++) {
        _textSizes[slot] = p.f2;
      }
    }
    if (p.fa != null) {
      _textSizes = [
        for (var line = 0; line < 12; line++)
          line < p.fa!.length ? p.fa![line] : null,
      ];
    }
    if (p.c != null) _color = p.c;
    if (p.t != null && p.t!.isNotEmpty) {
      _defaultTextColor = kleDefaultTextColor(p.t!, _defaultTextColor);
      _hasTextColor = true;
      _textColors = kleTextColors(p.t!, _align);
    }

    if (p.x != null && p.x != 0) _cursorX += p.x!;
    if (p.y != null && p.y != 0) _cursorY += p.y!;
    if (p.w != null && p.w != 0) {
      _width = p.w!;
      _width2 = p.w!;
    }
    if (p.h != null && p.h != 0) {
      _height = p.h!;
      _height2 = p.h!;
    }
    if (p.x2 != null && p.x2 != 0) _x2 = p.x2!;
    if (p.y2 != null && p.y2 != 0) _y2 = p.y2!;
    if (p.w2 != null && p.w2 != 0) _width2 = p.w2!;
    if (p.h2 != null && p.h2 != 0) _height2 = p.h2!;
    if (p.n ?? false) _nub = true;
    if (p.d ?? false) _decal = true;
    if (p.g != null) _ghost = p.g!;
  }

  /// Emits the key of [item], then advances the cursor and resets the
  /// per-key state, as KLE does after every legend string.
  void emitKey(
    KleKeyItem item, {
    required int row,
    required int key,
    required List<KleKey> keys,
  }) {
    final labels = _labelsOf(item);
    final sizes = reorderKleLines(_textSizes, _align);
    final labelColors = <Color?>[];
    final labelSizes = <double?>[];
    for (var slot = 0; slot < 12; slot++) {
      final hasLabel = labels[slot] != null && labels[slot]!.isNotEmpty;
      if (!hasLabel) {
        labelColors.add(null);
        labelSizes.add(null);
        continue;
      }
      final rawColor =
          _textColors[slot] ?? (_hasTextColor ? _defaultTextColor : null);
      labelColors.add(rawColor == null ? null : tryParseKleColor(rawColor));
      final size = sizes[slot] ?? _defaultTextSize;
      labelSizes.add(size == 3 ? null : size);
    }
    if (!_decal) {
      final id = item.id ?? 'kle:${keys.length}';
      if (!_ids.add(id)) {
        throw _bad(row, key, 'duplicate slot id "$id"');
      }
      keys.add(
        KleKey(
          id: id,
          x: _cursorX,
          y: _cursorY,
          width: _width,
          height: _height,
          x2: _x2 == 0 ? null : _x2,
          y2: _y2 == 0 ? null : _y2,
          width2: _width2 == _width ? null : _width2,
          height2: _height2 == _height ? null : _height2,
          rotation: _rotation,
          rotationX: _rotationX,
          rotationY: _rotationY,
          labels: List<String?>.unmodifiable(labels),
          labelColors: List<Color?>.unmodifiable(labelColors),
          labelSizes: List<double?>.unmodifiable(labelSizes),
          color: _color,
          isHoming: _nub,
          isGhost: _ghost,
        ),
      );
    }
    _cursorX += _width;
    _width = 1;
    _height = 1;
    _width2 = 1;
    _height2 = 1;
    _x2 = 0;
    _y2 = 0;
    _nub = false;
    _decal = false;
  }

  /// Ends a row: the cursor drops one row and returns to the rotation origin.
  void endRow() {
    _cursorY += 1;
    _cursorX = _rotationX;
  }

  List<String?> _labelsOf(KleKeyItem item) {
    final byPosition = item.legends;
    if (byPosition == null) {
      return mapKleLabels(item.legendString ?? '', _align);
    }
    final slots = List<String?>.filled(12, null);
    for (final entry in byPosition.entries) {
      final text = cleanKleLabel(entry.value);
      if (text.isNotEmpty) slots[entry.key.index] = text;
    }
    return slots;
  }
}
