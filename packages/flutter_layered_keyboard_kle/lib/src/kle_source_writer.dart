import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;

import 'kle_alignment.dart';
import 'kle_color.dart';
import 'kle_document.dart';
import 'kle_format_exception.dart';
import 'kle_layout.dart';
import 'kle_properties.dart';

/// Writes [document] as KLE source, full JSON or the bracketless raw form.
///
/// Properties are diffed against what is already in effect, so only a
/// property that changes something is written. The state machine is the
/// interpreter's, which is what makes the output import back to the same
/// layout.
String writeKleSource(KleDocument document, {required bool raw}) {
  final writer = _KleSourceWriter();
  final parts = <String>[];
  final metadata = _metadataJson(document.metadata);
  if (metadata.isNotEmpty) parts.add(metadata);
  for (var row = 0; row < document.rows.length; row++) {
    final items = <String>[];
    final entries = document.rows[row];
    for (var key = 0; key < entries.length; key++) {
      final written = writer.write(entries[key], row: row, key: key);
      if (written != null) items.add(written);
    }
    parts.add('[${items.join(',')}]');
    writer.endRow();
  }
  final body = parts.join(',\n');
  return raw ? body : '[$body]';
}

class _KleSourceWriter {
  // Carried from key to key and row to row, as in KLE.
  double _cursorX = 0;
  double _cursorY = 0;
  double _rotation = 0;
  double _rotationX = 0;
  double _rotationY = 0;
  int _align = 4;
  Color? _color;
  bool _ghost = false;
  String? _profile;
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
  bool _stepped = false;

  /// Writes one item, or returns null when it changes nothing.
  String? write(KleItem item, {required int row, required int key}) {
    final bag = _diffAndApply(item.properties);
    if (item is! KleKeyItem) {
      return bag.isEmpty ? null : _object(bag);
    }
    final legends = _legendString(item, row: row, key: key);
    final bagSource = bag.isEmpty ? '' : _object(bag);
    endKey();
    return '$bagSource${bagSource.isEmpty ? '' : ','}${_quote(legends)}';
  }

  /// Applies [p] to the state and returns the properties that changed.
  ///
  /// A property is kept whenever applying it would change any of the
  /// interpreter's state, including state a later property would move
  /// even when the value itself is already in effect: `rx` and `ry`
  /// reset the cursor, `f` resets the legend sizes and `t` is read at the
  /// alignment in effect.
  Map<String, Object?> _diffAndApply(KleProperties p) {
    final out = <String, Object?>{};
    void put(String name, Object? value) {
      if (value != null) out[name] = value;
    }

    if (p.r != null) {
      if (p.r != _rotation) put('r', p.r);
      _rotation = p.r!;
    }
    if (p.rx != null) {
      if (p.rx != _rotationX || _cursorX != p.rx || _cursorY != _rotationY) {
        put('rx', p.rx);
      }
      _rotationX = p.rx!;
      _cursorX = p.rx!;
      _cursorY = _rotationY;
    }
    if (p.ry != null) {
      if (p.ry != _rotationY || _cursorX != _rotationX || _cursorY != p.ry) {
        put('ry', p.ry);
      }
      _rotationY = p.ry!;
      _cursorX = _rotationX;
      _cursorY = p.ry!;
    }
    if (p.a != null) {
      if (p.a != _align) put('a', p.a);
      _align = p.a!;
    }
    if (p.f != null && p.f != 0) {
      // f also clears every per-line size, so it still matters when it
      // only restores the default.
      final resetsSizes = _textSizes.any((size) => size != null);
      if (p.f != _defaultTextSize || resetsSizes) put('f', p.f);
      _defaultTextSize = p.f!;
      _textSizes = List<double?>.filled(12, null);
    }
    if (p.f2 != null && p.f2 != 0) {
      if (_textSizes.skip(1).any((size) => size != p.f2)) put('f2', p.f2);
      for (var slot = 1; slot < 12; slot++) {
        _textSizes[slot] = p.f2;
      }
    }
    if (p.fa != null) {
      final sizes = [
        for (var line = 0; line < 12; line++)
          line < p.fa!.length ? p.fa![line] : null,
      ];
      if (!listEquals(_textSizes, sizes)) put('fa', p.fa);
      _textSizes = sizes;
    }
    if (p.p != null && p.p!.isNotEmpty) {
      if (p.p != _profile) put('p', p.p);
      _profile = p.p;
    }
    if (p.c != null) {
      if (p.c != _color) put('c', p.c);
      _color = p.c;
    }
    if (p.t != null && p.t!.isNotEmpty) {
      final nextDefault = kleDefaultTextColor(p.t!, _defaultTextColor);
      final nextColors = kleTextColors(p.t!, _align);
      if (!_hasTextColor ||
          nextDefault != _defaultTextColor ||
          !listEquals(nextColors, _textColors)) {
        put('t', p.t);
      }
      _defaultTextColor = nextDefault;
      _hasTextColor = true;
      _textColors = nextColors;
    }
    if (p.x != null && p.x != 0) {
      put('x', p.x);
      _cursorX += p.x!;
    }
    if (p.y != null && p.y != 0) {
      put('y', p.y);
      _cursorY += p.y!;
    }
    if (p.w != null && p.w != 0) {
      if (p.w != _width || p.w != _width2) put('w', p.w);
      _width = p.w!;
      _width2 = p.w!;
    }
    if (p.h != null && p.h != 0) {
      if (p.h != _height || p.h != _height2) put('h', p.h);
      _height = p.h!;
      _height2 = p.h!;
    }
    if (p.x2 != null && p.x2 != 0) {
      if (p.x2 != _x2) put('x2', p.x2);
      _x2 = p.x2!;
    }
    if (p.y2 != null && p.y2 != 0) {
      if (p.y2 != _y2) put('y2', p.y2);
      _y2 = p.y2!;
    }
    if (p.w2 != null && p.w2 != 0) {
      if (p.w2 != _width2) put('w2', p.w2);
      _width2 = p.w2!;
    }
    if (p.h2 != null && p.h2 != 0) {
      if (p.h2 != _height2) put('h2', p.h2);
      _height2 = p.h2!;
    }
    if (p.n ?? false) {
      if (!_nub) put('n', true);
      _nub = true;
    }
    if (p.l ?? false) {
      if (!_stepped) put('l', true);
      _stepped = true;
    }
    if (p.d ?? false) {
      if (!_decal) put('d', true);
      _decal = true;
    }
    if (p.g != null) {
      if (p.g != _ghost) put('g', p.g);
      _ghost = p.g!;
    }
    return out;
  }

  /// The KLE legend string of [item], from its string or its position map.
  String _legendString(KleKeyItem item, {required int row, required int key}) {
    final raw = item.legendString;
    if (raw != null) return raw;
    final byPosition = item.legends;
    if (byPosition == null) return '';
    final table = kleLabelMap[_align];
    final lines = <int, String>{};
    for (final entry in byPosition.entries) {
      final line = table.indexOf(entry.key.index);
      if (line < 0) {
        throw KleFormatException(
          row: row,
          key: key,
          reason:
              'the legend at ${entry.key.name} cannot be written at '
              'alignment $_align',
        );
      }
      lines[line] = entry.value;
    }
    if (lines.isEmpty) return '';
    final last = lines.keys.reduce(math.max);
    return [
      for (var line = 0; line <= last; line++) lines[line] ?? '',
    ].join('\n');
  }

  /// Resets what KLE resets after every key, advancing the cursor by the
  /// key's width first.
  void endKey() {
    _cursorX += _width;
    _width = 1;
    _height = 1;
    _width2 = 1;
    _height2 = 1;
    _x2 = 0;
    _y2 = 0;
    _nub = false;
    _decal = false;
    _stepped = false;
  }

  /// Ends a row: the cursor drops one row and returns to the rotation
  /// origin, as in the interpreter.
  void endRow() {
    _cursorY += 1;
    _cursorX = _rotationX;
  }
}

String _metadataJson(KleMetadata metadata) {
  final entries = <String, Object?>{
    if (metadata.name != null) 'name': metadata.name,
    if (metadata.author != null) 'author': metadata.author,
    if (metadata.notes != null) 'notes': metadata.notes,
    if (metadata.backgroundColor != null) 'backcolor': metadata.backgroundColor,
    ...metadata.extras,
  };
  return entries.isEmpty ? '' : _object(entries);
}

String _object(Map<String, Object?> entries) =>
    '{${entries.entries.map((entry) => '${_quote(entry.key)}:${_value(entry.value)}').join(',')}}';

String _value(Object? value) => switch (value) {
  null => 'null',
  bool() => '$value',
  num() => _number(value),
  Color() => _quote(formatKleColor(value)),
  String() => _quote(value),
  List<Object?>() => '[${value.map(_value).join(',')}]',
  Map<String, Object?>() => _object(value),
  _ => _quote('$value'),
};

String _number(num value) {
  if (value is int) return '$value';
  final double number = value.toDouble();
  if (number == number.roundToDouble() && number.abs() < 1e21) {
    return number.toInt().toString();
  }
  return number.toString();
}

String _quote(String value) {
  final buffer = StringBuffer('"');
  for (final rune in value.runes) {
    switch (rune) {
      case 0x22:
        buffer.write(r'\"');
      case 0x5C:
        buffer.write(r'\\');
      case 0x0A:
        buffer.write(r'\n');
      case 0x0D:
        buffer.write(r'\r');
      case 0x09:
        buffer.write(r'\t');
      case 0x08:
        buffer.write(r'\b');
      case 0x0C:
        buffer.write(r'\f');
      default:
        if (rune < 0x20) {
          buffer.write('\\u${rune.toRadixString(16).padLeft(4, '0')}');
        } else {
          buffer.writeCharCode(rune);
        }
    }
  }
  buffer.write('"');
  return buffer.toString();
}
