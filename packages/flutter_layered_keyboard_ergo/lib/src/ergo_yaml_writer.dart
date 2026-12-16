import 'dart:convert';

import 'ergo_anchor.dart';
import 'ergo_config.dart';
import 'ergo_deep_value.dart';
import 'ergo_exceptions.dart';
import 'ergo_key.dart';

/// Rejects duplicate zone, column and row names in [config].
///
/// YAML maps cannot hold duplicates, so this guards Dart-built
/// configs whose ordered lists can. It runs at resolve and export
/// time, where an [ErgoFormatException] can name the offender.
void ergoValidateConfig(ErgoConfig config) {
  void checkNames(Iterable<String> names, String what, String field) {
    final seen = <String>{};
    for (final name in names) {
      if (!seen.add(name)) {
        throw ErgoFormatException('duplicate $what name "$name"', field: field);
      }
    }
  }

  checkNames(
    [for (final zone in config.zones) zone.name],
    'zone',
    'points.zones',
  );
  for (final zone in config.zones) {
    final field = 'points.zones.${zone.name}';
    checkNames(
      [for (final column in zone.columns) column.name],
      'column',
      '$field.columns',
    );
    checkNames([for (final row in zone.rows) row.name], 'row', '$field.rows');
    for (final column in zone.columns) {
      checkNames(
        [for (final row in column.rows) row.name],
        'row',
        '$field.columns.${column.name}.rows',
      );
    }
  }
}

/// Rejects names and map keys that YAML import would read as a nested
/// path: a literal `.` in a zone, column, row or unit name, or in any
/// map key of a key's `data`.
///
/// Ergogen's dotted-key syntax means these cannot be written back: the
/// parser unnests them, so the config would not round-trip.
void _checkYamlNames(ErgoConfig config) {
  void checkName(String name, String what, String field) {
    if (!name.contains('.')) return;
    throw ErgoUnsupportedException(
      'dotted $what name "$name"',
      reason:
          'at $field: YAML import reads "$name" as a nested path, so the '
          '$what would not round-trip',
    );
  }

  void checkDottedKeys(Object? value, String field) {
    if (value is Map) {
      for (final entry in value.entries) {
        final name = entry.key.toString();
        if (name.contains('.')) {
          throw ErgoUnsupportedException(
            'dotted key "$name"',
            reason:
                'at $field: YAML import reads "$name" as a nested path, so '
                'the key would not round-trip',
          );
        }
        checkDottedKeys(entry.value, '$field.$name');
      }
    } else if (value is List) {
      for (var i = 0; i < value.length; i++) {
        checkDottedKeys(value[i], '$field[$i]');
      }
    }
  }

  void checkKey(ErgoKey key, String field) {
    checkDottedKeys(key.data, '$field.data');
    final mirror = key.mirror;
    if (mirror != null) checkKey(mirror, '$field.mirror');
  }

  for (final name in config.units.keys) {
    checkName(name, 'unit', 'units');
  }
  checkKey(config.key, 'points.key');
  for (final zone in config.zones) {
    final zoneField = 'points.zones.${zone.name}';
    checkName(zone.name, 'zone', 'points.zones');
    checkKey(zone.key, '$zoneField.key');
    for (final column in zone.columns) {
      final columnField = '$zoneField.columns.${column.name}';
      checkName(column.name, 'column', '$zoneField.columns');
      checkKey(column.key, '$columnField.key');
      for (final row in column.rows) {
        checkName(row.name, 'row', '$columnField.rows');
        checkKey(row.key, '$columnField.rows.${row.name}');
      }
    }
    for (final row in zone.rows) {
      checkName(row.name, 'row', '$zoneField.rows');
      checkKey(row.key, '$zoneField.rows.${row.name}');
    }
  }
}

/// Writes [config] as Ergogen YAML. See `ErgoConfig.toYaml`.
String ergoToYaml(ErgoConfig config) {
  for (final zone in config.zones) {
    if (zone is ErgoPathZone) {
      throw ErgoUnsupportedException(
        'ErgoPathZone',
        reason:
            'zone "${zone.name}" places keys along a Dart Path, which '
            'YAML cannot express',
      );
    }
  }
  ergoValidateConfig(config);
  _checkYamlNames(config);

  final points = <String, Object?>{
    'zones': {for (final zone in config.zones) zone.name: _zonePlain(zone)},
  };
  final keyMap = _keyMap(config.key);
  if (keyMap != null) points['key'] = keyMap;
  if (config.rotate != 0) points['rotate'] = config.rotate;
  if (config.mirror != null) points['mirror'] = _mirrorPlain(config.mirror!);

  final root = <String, Object?>{};
  if (config.units.isNotEmpty) {
    root['units'] = {
      for (final entry in config.units.entries) entry.key: entry.value,
    };
  }
  root['points'] = points;
  return '${_blockLines(root, 0).join('\n')}\n';
}

// ---------------------------------------------------------------------
// Typed model to plain maps/lists/scalars.

Map<String, Object?> _zonePlain(ErgoZone zone) {
  final result = <String, Object?>{};
  if (zone.anchor != null) result['anchor'] = _anchorPlain(zone.anchor!);
  if (zone.columns.isNotEmpty) {
    result['columns'] = {
      for (final column in zone.columns) column.name: _columnPlain(column),
    };
  }
  if (zone.rows.isNotEmpty) {
    result['rows'] = {for (final row in zone.rows) row.name: _rowPlain(row)};
  }
  final keyMap = _keyMap(zone.key);
  if (keyMap != null) result['key'] = keyMap;
  if (zone.rotate != 0) result['rotate'] = zone.rotate;
  if (zone.mirror != null) result['mirror'] = _mirrorPlain(zone.mirror!);
  return result;
}

Map<String, Object?> _columnPlain(ErgoColumn column) {
  final result = <String, Object?>{};
  final keyMap = _keyMap(column.key);
  if (keyMap != null) result['key'] = keyMap;
  if (column.rows.isNotEmpty) {
    result['rows'] = {for (final row in column.rows) row.name: _rowPlain(row)};
  }
  return result;
}

Object? _rowPlain(ErgoRow row) {
  if (row.isRemoved) return r'$unset';
  return _keyMap(row.key) ?? <String, Object?>{};
}

/// The plain value for a key config, or null when it sets and
/// clears nothing. Zones, columns and the config itself leave an
/// empty key out; rows and `mirror` write `{}` for one.
Map<String, Object?>? _keyMap(ErgoKey key) {
  final result = <String, Object?>{};

  void add(String name, ErgoKeyField field, Object? plain) {
    if (key.reset.contains(field)) {
      result[name] = r'$unset';
    } else if (plain != null) {
      result[name] = plain;
    }
  }

  add('stagger', ErgoKeyField.stagger, key.stagger);
  add('spread', ErgoKeyField.spread, key.spread);
  add('splay', ErgoKeyField.splay, key.splay);
  add(
    'origin',
    ErgoKeyField.origin,
    key.origin == null ? null : _coordList(key.origin!),
  );
  add(
    'orient',
    ErgoKeyField.orient,
    key.orient == null ? null : _anglePlain(key.orient!),
  );
  add(
    'shift',
    ErgoKeyField.shift,
    key.shift == null ? null : _coordList(key.shift!),
  );
  add(
    'rotate',
    ErgoKeyField.rotate,
    key.rotate == null ? null : _anglePlain(key.rotate!),
  );
  add(
    'adjust',
    ErgoKeyField.adjust,
    key.adjust == null ? null : _anchorPlain(key.adjust!),
  );
  add('padding', ErgoKeyField.padding, key.padding);
  add('width', ErgoKeyField.width, key.width);
  add('height', ErgoKeyField.height, key.height);
  add('skip', ErgoKeyField.skip, key.skip);
  add('asym', ErgoKeyField.asym, key.asym?.name);
  add(
    'mirror',
    ErgoKeyField.mirror,
    key.mirror == null ? null : (_keyMap(key.mirror!) ?? <String, Object?>{}),
  );
  add('name', ErgoKeyField.name, key.name);
  add('colrow', ErgoKeyField.colrow, key.colrow);
  add(
    'tags',
    ErgoKeyField.tags,
    key.tags == null ? null : List<Object?>.of(key.tags!),
  );
  if (key.reset.contains(ErgoKeyField.data)) {
    result['data'] = r'$unset';
  } else if (key.data != null && key.data!.isNotEmpty) {
    result['data'] = ergoDeepCopy(key.data);
  }
  return result.isEmpty ? null : result;
}

List<Object?> _coordList((double, double) value) => [value.$1, value.$2];

Object? _anglePlain(ErgoAngle angle) {
  if (angle.degrees != null) return angle.degrees;
  if (angle.ref != null) return angle.ref;
  return _anchorPlain(angle.anchor!, forceMap: true);
}

bool _isPlainRefAnchor(ErgoAnchor anchor) =>
    anchor.ref != null &&
    anchor.aggregate == null &&
    anchor.orient == null &&
    anchor.shift == null &&
    anchor.rotate == null &&
    anchor.affect == null &&
    !anchor.resist &&
    anchor.refAnchor == null &&
    !anchor.isChain;

Object? _anchorPlain(ErgoAnchor anchor, {bool forceMap = false}) {
  if (anchor.isChain) {
    return [for (final part in anchor.chainParts) _anchorPlain(part)];
  }
  if (!forceMap && _isPlainRefAnchor(anchor)) return anchor.ref;
  final result = <String, Object?>{};
  if (anchor.ref != null) {
    result['ref'] = anchor.ref;
  } else if (anchor.refAnchor != null) {
    result['ref'] = _anchorPlain(anchor.refAnchor!, forceMap: true);
  }
  final aggregate = anchor.aggregate;
  if (aggregate != null) {
    result['aggregate'] = <String, Object?>{
      'parts': [for (final part in aggregate.parts) _partPlain(part)],
      if (aggregate.method != null) 'method': aggregate.method!.name,
    };
  }
  if (anchor.orient != null) result['orient'] = _anglePlain(anchor.orient!);
  if (anchor.shift != null) result['shift'] = _coordList(anchor.shift!);
  if (anchor.rotate != null) result['rotate'] = _anglePlain(anchor.rotate!);
  if (anchor.affect != null) result['affect'] = anchor.affect;
  if (anchor.resist) result['resist'] = true;
  return result;
}

Object? _partPlain(Object part) {
  if (part is String) return part;
  if (part is ErgoAnchor) return _anchorPlain(part, forceMap: true);
  if (part is List) return [for (final element in part) _partPlain(element)];
  return part;
}

Object? _mirrorPlain(ErgoMirror mirror) {
  if (mirror.x != null) return mirror.x;
  if (mirror.ref != null) {
    return mirror.distance == 0
        ? mirror.ref
        : <String, Object?>{'ref': mirror.ref, 'distance': mirror.distance};
  }
  final anchor = mirror.anchor;
  if (anchor == null) return <String, Object?>{'distance': mirror.distance};
  final plain = _anchorPlain(anchor);
  if (plain is String) {
    return mirror.distance == 0
        ? plain
        : <String, Object?>{'ref': plain, 'distance': mirror.distance};
  }
  if (plain is Map<String, Object?>) {
    if (mirror.distance == 0) return plain;
    return {...plain, 'distance': mirror.distance};
  }
  if (mirror.distance != 0) {
    throw const ErgoUnsupportedException(
      'mirror',
      reason: 'a chained mirror anchor cannot carry a distance in YAML',
    );
  }
  return plain;
}

// ---------------------------------------------------------------------
// Plain values to YAML text.

bool _isComplex(Object? value) =>
    (value is Map && value.isNotEmpty) ||
    (value is List &&
        value.isNotEmpty &&
        value.any((element) => element is Map || element is List));

List<String> _blockLines(Object? value, int level) {
  final indent = '  ' * level;
  if (value is Map) {
    final lines = <String>[];
    for (final entry in value.entries) {
      final key = _scalar(entry.key.toString());
      final child = entry.value;
      if (_isComplex(child)) {
        lines.add('$indent$key:');
        lines.addAll(_blockLines(child, level + 1));
      } else {
        lines.add('$indent$key: ${_inline(child)}');
      }
    }
    return lines;
  }
  if (value is List) {
    final lines = <String>[];
    for (final element in value) {
      if (_isComplex(element) ||
          (element is Map && element.isNotEmpty) ||
          (element is List && element.isNotEmpty)) {
        final child = _blockLines(element, level + 1);
        final prefix = '  ' * (level + 1);
        lines.add('$indent- ${child.first.substring(prefix.length)}');
        lines.addAll(child.skip(1));
      } else {
        lines.add('$indent- ${_inline(element)}');
      }
    }
    return lines;
  }
  return ['$indent${_inline(value)}'];
}

String _inline(Object? value) {
  if (value is Map) {
    if (value.isEmpty) return '{}';
    return '{${[for (final e in value.entries) '${_scalar(e.key.toString())}: ${_inline(e.value)}'].join(', ')}}';
  }
  if (value is List) {
    return '[${[for (final e in value) _inline(e)].join(', ')}]';
  }
  return _scalar(value);
}

String _scalar(Object? value) {
  if (value == null) return 'null';
  if (value is bool) return value ? 'true' : 'false';
  if (value is num) return _number(value);
  return _yamlString(value is String ? value : value.toString());
}

String _number(num value) {
  if (value is int) return '$value';
  final number = value.toDouble();
  if (!number.isFinite) {
    throw ErgoFormatException('value $number is not finite');
  }
  if (number == number.truncateToDouble() && number.abs() < 1e15) {
    return '${number.toInt()}';
  }
  return '$number';
}

const _yamlKeywords = {'true', 'false', 'null', 'yes', 'no', 'on', 'off', '~'};

bool _isPlainString(String value) {
  if (value.isEmpty) return false;
  if (_yamlKeywords.contains(value.toLowerCase())) return false;
  if (double.tryParse(value) != null) return false;
  return RegExp(r'^[A-Za-z0-9_][A-Za-z0-9_.\-]*$').hasMatch(value);
}

String _yamlString(String value) =>
    _isPlainString(value) ? value : jsonEncode(value);
