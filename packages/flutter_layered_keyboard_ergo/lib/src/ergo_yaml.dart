import 'package:yaml/yaml.dart';

import 'ergo_anchor.dart';
import 'ergo_config.dart';
import 'ergo_deep_value.dart';
import 'ergo_engine.dart';
import 'ergo_exceptions.dart';
import 'ergo_expression.dart';
import 'ergo_key.dart';

/// Parses the `points` section of an Ergogen YAML [source].
///
/// See `ErgoConfig.parseYaml` for what is supported.
ErgoConfig ergoParseYaml(String source) {
  Object? decoded;
  try {
    decoded = loadYaml(source);
  } on YamlException catch (error) {
    throw ErgoFormatException('YAML: ${error.message}');
  }
  if (decoded == null) {
    throw const ErgoFormatException('expected a YAML mapping at the top level');
  }
  final plain = _plain(decoded);
  if (plain is! Map<String, Object?>) {
    throw const ErgoFormatException('expected a YAML mapping at the top level');
  }

  final unnested = _unnestValue(plain) as Map<String, Object?>;
  _scanUnsupported(unnested, '');
  final root0 = _dropSkips(unnested) as Map<String, Object?>;
  final resolved = _Inherit(root0).resolveRoot();
  if (resolved is! Map<String, Object?>) {
    throw const ErgoFormatException('expected a YAML mapping at the top level');
  }
  final root = resolved;

  final warnings = <String>[];
  for (final key in root.keys) {
    if (!const {'points', 'units', 'variables', 'meta'}.contains(key)) {
      warnings.add(
        'Ignored top-level section "$key": only points (and '
        'units/variables) are used.',
      );
    }
  }

  final pointsRaw = root['points'];
  if (pointsRaw == null) {
    throw const ErgoFormatException('a points section is required');
  }
  if (pointsRaw is! Map<String, Object?>) {
    throw const ErgoFormatException(
      'points should be an object',
      field: 'points',
    );
  }

  final userUnits = <String, Object>{};
  void addUnits(Object? section, String sectionName) {
    if (section == null) return;
    if (section is! Map<String, Object?>) {
      throw ErgoFormatException(
        '$sectionName should be an object',
        field: sectionName,
      );
    }
    for (final entry in section.entries) {
      final value = entry.value;
      if (value is num || value is String) {
        userUnits[entry.key] = value as Object;
      } else {
        throw ErgoFormatException(
          'unit "${entry.key}" must be a number or an expression',
          field: '$sectionName.${entry.key}',
        );
      }
    }
  }

  addUnits(root['units'], 'units');
  addUnits(root['variables'], 'variables');
  final units = ergoEvaluateUnits(userUnits);

  _expectKeys(pointsRaw, const {'zones', 'key', 'rotate', 'mirror'}, 'points');
  final zonesRaw = pointsRaw['zones'];
  if (zonesRaw is! Map<String, Object?>) {
    throw const ErgoFormatException(
      'points.zones should be an object',
      field: 'points.zones',
    );
  }

  final zones = <ErgoZone>[
    for (final entry in zonesRaw.entries)
      _parseZone(entry.key, entry.value, units),
  ];

  return ErgoConfig(
    units: Map<String, Object>.unmodifiable(userUnits),
    zones: List<ErgoZone>.unmodifiable(zones),
    key: _parseKey(pointsRaw['key'], 'points.key'),
    rotate: pointsRaw['rotate'] == null
        ? 0
        : ergoEvalValue(pointsRaw['rotate'], units, 'points.rotate'),
    mirror: pointsRaw['mirror'] == null
        ? null
        : _parseMirror(pointsRaw['mirror'], units, 'points.mirror'),
    warnings: List<String>.unmodifiable(warnings),
  );
}

// ---------------------------------------------------------------------
// Plain values, unnesting, preprocessing.

Object? _plain(Object? value) {
  if (value is YamlMap) {
    return {
      for (final entry in value.entries)
        entry.key.toString(): _plain(entry.value),
    };
  }
  if (value is YamlList) {
    return [for (final element in value) _plain(element)];
  }
  return value;
}

void _deepSet(Map<String, Object?> map, List<String> segments, Object? value) {
  var step = map;
  for (var i = 0; i < segments.length - 1; i++) {
    final existing = step[segments[i]];
    if (existing is Map<String, Object?>) {
      step = existing;
    } else {
      final created = <String, Object?>{};
      step[segments[i]] = created;
      step = created;
    }
  }
  step[segments.last] = value;
}

Object? _unnestValue(Object? value) {
  if (value is Map<String, Object?>) {
    final result = <String, Object?>{};
    for (final entry in value.entries) {
      final child = _unnestValue(entry.value);
      if (entry.key.contains('.')) {
        _deepSet(result, entry.key.split('.'), child);
      } else {
        result[entry.key] = child;
      }
    }
    return result;
  }
  if (value is List) {
    return [for (final element in value) _unnestValue(element)];
  }
  return value;
}

void _scanUnsupported(Object? value, String path) {
  if (value is Map<String, Object?>) {
    if (value.containsKey(r'$params')) {
      throw ErgoUnsupportedException(
        r'$params',
        reason:
            'parameterization at ${path.isEmpty ? 'the top level' : path}'
            ' is not supported',
      );
    }
    if (value.containsKey(r'$args')) {
      throw ErgoUnsupportedException(
        r'$args',
        reason:
            'parameterization at ${path.isEmpty ? 'the top level' : path}'
            ' is not supported',
      );
    }
    for (final entry in value.entries) {
      _scanUnsupported(
        entry.value,
        path.isEmpty ? entry.key : '$path.${entry.key}',
      );
    }
  } else if (value is List) {
    for (var i = 0; i < value.length; i++) {
      _scanUnsupported(value[i], '$path[$i]');
    }
  } else if (value is String && value.startsWith(r'$concat(')) {
    throw ErgoUnsupportedException(
      r'$concat',
      reason: 'at ${path.isEmpty ? 'the top level' : path}: "$value"',
    );
  }
}

Object? _dropSkips(Object? value) {
  if (value is Map<String, Object?>) {
    final result = <String, Object?>{};
    for (final entry in value.entries) {
      if (entry.key == r'$skip') continue;
      final child = entry.value;
      if (child is Map<String, Object?> && child[r'$skip'] == true) {
        continue;
      }
      result[entry.key] = _dropSkips(child);
    }
    return result;
  }
  if (value is List) {
    return [
      for (final element in value)
        if (element is Map<String, Object?> && element[r'$skip'] == true)
          null
        else
          _dropSkips(element),
    ];
  }
  return value;
}

Object? _copyPlain(Object? value) {
  if (value is Map) {
    return {
      for (final entry in value.entries)
        entry.key.toString(): _copyPlain(entry.value),
    };
  }
  if (value is List) {
    return [for (final element in value) _copyPlain(element)];
  }
  return value;
}

const _missing = Object();
const _unsetSentinel = Object();

class _Inherit {
  _Inherit(this._root);

  final Map<String, Object?> _root;
  final List<Object> _stack = [];

  Object? resolveRoot() => _resolve(_root, const []);

  Object? _lookup(String path) {
    Object? step = _root;
    for (final segment in path.split('.')) {
      if (step is Map<String, Object?> && step.containsKey(segment)) {
        step = step[segment];
      } else {
        return _missing;
      }
    }
    return step;
  }

  Object? _resolve(Object? value, List<String> crumbs) {
    if (value is Map<String, Object?>) {
      if (_stack.any((seen) => identical(seen, value))) {
        throw ErgoFormatException(
          'circular \$extends at "${crumbs.join('.')}"',
        );
      }
      _stack.add(value);
      try {
        if (value.containsKey(r'$extends')) {
          final rawTargets = value[r'$extends'];
          final paths = <String>[];
          if (rawTargets is List) {
            for (final target in rawTargets) {
              if (target is! String) {
                throw ErgoFormatException(
                  r'$extends should be a path string or an array of '
                  'path strings',
                  field: '${crumbs.join('.')}.\$extends',
                );
              }
              paths.add(target);
            }
          } else if (rawTargets is String) {
            paths.add(rawTargets);
          } else {
            throw ErgoFormatException(
              r'$extends should be a path string or an array of '
              'path strings',
              field: '${crumbs.join('.')}.\$extends',
            );
          }

          Object? base;
          for (final path in paths) {
            final target = _lookup(path);
            if (identical(target, _missing) || target == null) {
              throw ErgoFormatException(
                '"$path" (reached from "${crumbs.join('.')}.\$extends") '
                'does not name a valid inheritance target',
              );
            }
            final resolvedTarget = _resolve(target, path.split('.'));
            if (!identical(base, resolvedTarget)) {
              base = _deepExtend(base, _copyPlain(resolvedTarget));
            }
          }

          final local = <String, Object?>{
            for (final entry in value.entries)
              if (entry.key != r'$extends') entry.key: entry.value,
          };
          if (local.isEmpty) return _copyPlain(base);
          final resolvedLocal = _resolve(local, crumbs);
          return _deepExtend(base, resolvedLocal);
        }
        return {
          for (final entry in value.entries)
            entry.key: _resolve(entry.value, [...crumbs, entry.key]),
        };
      } finally {
        _stack.removeLast();
      }
    }
    if (value is List) {
      if (_stack.any((seen) => identical(seen, value))) {
        throw ErgoFormatException(
          'circular \$extends at "${crumbs.join('.')}"',
        );
      }
      _stack.add(value);
      try {
        return [
          for (var i = 0; i < value.length; i++)
            _resolve(value[i], [...crumbs, '[$i]']),
        ];
      } finally {
        _stack.removeLast();
      }
    }
    return value;
  }
}

Object? _deepExtend(Object? to, Object? from) {
  if (from == null) return to;
  if (ergoIsUnset(from)) return _unsetSentinel;
  if (to == null) return _copyPlain(from);

  if (to is Map<String, Object?> && from is Map<String, Object?>) {
    final result = _copyPlain(to) as Map<String, Object?>;
    for (final entry in from.entries) {
      final merged = _deepExtend(result[entry.key], entry.value);
      if (identical(merged, _unsetSentinel)) {
        result.remove(entry.key);
      } else {
        result[entry.key] = merged;
      }
    }
    return result;
  }
  if (to is List && from is List) {
    final result = _copyPlain(to) as List<Object?>;
    for (var i = 0; i < from.length; i++) {
      final merged = _deepExtend(i < result.length ? result[i] : null, from[i]);
      final slot = identical(merged, _unsetSentinel) ? null : merged;
      if (i < result.length) {
        result[i] = slot;
      } else {
        result.add(slot);
      }
    }
    return result;
  }
  return _copyPlain(from);
}

// ---------------------------------------------------------------------
// Typed conversion.

void _expectKeys(Map<String, Object?> map, Set<String> allowed, String field) {
  for (final key in map.keys) {
    if (!allowed.contains(key)) {
      throw ErgoFormatException('unexpected key "$key"', field: field);
    }
  }
}

Map<String, Object?> _asPlainMap(Object? value, String field) {
  if (value is! Map) {
    throw ErgoFormatException('expected an object', field: field);
  }
  return {
    for (final entry in value.entries)
      entry.key.toString(): _copyPlain(entry.value),
  };
}

const _reservedKeyFields = {
  'zone': 'it is reserved for engine-managed point metadata',
  'col': 'it is reserved for engine-managed point metadata',
  'row': 'it is reserved for engine-managed point metadata',
  'key': 'this block is already a key-level config; move its fields up',
  'zones': 'zones can only be declared directly within "points"',
  'columns': 'columns can only be declared directly within a zone',
  'rows': 'rows can only be declared directly within a zone or a column',
};

ErgoKey _parseKey(Object? raw, String field) {
  if (raw == null) return const ErgoKey();
  if (ergoIsUnset(raw)) return ErgoKey.unset;
  final map = _asPlainMap(raw, field);
  for (final key in map.keys) {
    final reserved = _reservedKeyFields[key];
    if (reserved != null) {
      throw ErgoFormatException(
        'reserved key "$key" within field "$field": $reserved',
        field: field,
      );
    }
  }

  final unsetFields = <String>{};

  Object? numeric(String name) {
    final value = map[name];
    if (value == null) return null;
    if (ergoIsUnset(value)) {
      unsetFields.add(name);
      return null;
    }
    if (value is num || value is String) return value;
    throw ErgoFormatException(
      'field "$name" should be a number or an expression',
      field: '$field.$name',
    );
  }

  List<Object>? coordList(String name) {
    final value = map[name];
    if (value == null) return null;
    if (ergoIsUnset(value)) {
      unsetFields.add(name);
      return null;
    }
    if (value is! List) {
      throw ErgoFormatException(
        'field "$name" should be an array',
        field: '$field.$name',
      );
    }
    final result = <Object>[];
    for (final element in value) {
      if (element == null) {
        result.add(0);
      } else if (element is num || element is String) {
        result.add(element);
      } else {
        throw ErgoFormatException(
          'field "$name" should contain numbers or expressions',
          field: '$field.$name',
        );
      }
    }
    return result;
  }

  Object? shiftValue() {
    final value = map['shift'];
    if (value == null) return null;
    if (ergoIsUnset(value)) {
      unsetFields.add('shift');
      return null;
    }
    if (value is num || value is String) return value;
    if (value is List) return coordList('shift');
    throw ErgoFormatException(
      'field "shift" should be a number, an expression or an array',
      field: '$field.shift',
    );
  }

  String? stringField(String name) {
    final value = map[name];
    if (value == null) return null;
    if (ergoIsUnset(value)) {
      unsetFields.add(name);
      return null;
    }
    if (value is String) return value;
    throw ErgoFormatException(
      'field "$name" should be a string',
      field: '$field.$name',
    );
  }

  bool? skipField() {
    final value = map['skip'];
    if (value == null) return null;
    if (ergoIsUnset(value)) {
      unsetFields.add('skip');
      return null;
    }
    if (value is bool) return value;
    throw ErgoFormatException(
      'field "skip" should be true or false',
      field: '$field.skip',
    );
  }

  ErgoAnchor? adjustField() {
    final value = map['adjust'];
    if (value == null) return null;
    if (ergoIsUnset(value)) {
      unsetFields.add('adjust');
      return null;
    }
    return _parseAnchor(value, '$field.adjust');
  }

  ErgoKey? mirrorField() {
    final value = map['mirror'];
    if (value == null) return null;
    if (ergoIsUnset(value)) {
      unsetFields.add('mirror');
      return null;
    }
    return _parseKey(value, '$field.mirror');
  }

  List<String>? tagsField() {
    final value = map['tags'];
    if (value == null) return null;
    if (ergoIsUnset(value)) {
      unsetFields.add('tags');
      return null;
    }
    if (value is! List) {
      throw ErgoFormatException(
        'field "tags" should be an array of strings',
        field: '$field.tags',
      );
    }
    final result = <String>[];
    for (final element in value) {
      if (element is! String) {
        throw ErgoFormatException(
          'field "tags" should contain only strings',
          field: '$field.tags',
        );
      }
      result.add(element);
    }
    return result;
  }

  Map<String, Object?>? dataField() {
    final value = map['data'];
    if (value == null) return null;
    if (ergoIsUnset(value)) {
      unsetFields.add('data');
      return null;
    }
    return _asPlainMap(value, '$field.data');
  }

  const known = {
    'stagger',
    'spread',
    'splay',
    'origin',
    'orient',
    'shift',
    'rotate',
    'adjust',
    'padding',
    'width',
    'height',
    'skip',
    'asym',
    'mirror',
    'name',
    'colrow',
    'tags',
    'data',
  };
  final data = <String, Object?>{...?dataField()};
  for (final entry in map.entries) {
    if (!known.contains(entry.key)) {
      data[entry.key] = _copyPlain(entry.value);
    }
  }

  return ErgoKey(
    stagger: numeric('stagger'),
    spread: numeric('spread'),
    splay: numeric('splay'),
    origin: coordList('origin'),
    orient: numeric('orient'),
    shift: shiftValue(),
    rotate: numeric('rotate'),
    adjust: adjustField(),
    padding: numeric('padding'),
    width: numeric('width'),
    height: numeric('height'),
    skip: skipField(),
    asym: stringField('asym'),
    mirror: mirrorField(),
    name: stringField('name'),
    colrow: stringField('colrow'),
    tags: tagsField(),
    data: data.isEmpty ? null : data,
    unsetFields: Set<String>.unmodifiable(unsetFields),
  );
}

const _anchorKeys = {
  'ref',
  'aggregate',
  'orient',
  'shift',
  'rotate',
  'affect',
  'resist',
};

ErgoAnchor _parseAnchor(Object? raw, String field) {
  if (raw is String) {
    if (ergoIsUnset(raw)) return ErgoAnchor.unset;
    return ErgoAnchor(ref: raw);
  }
  if (raw is List) {
    return ErgoAnchor.chain([
      for (final element in raw) _parseAnchor(element, field),
    ]);
  }
  if (raw is! Map) {
    throw ErgoFormatException(
      'expected an anchor (a point name, an object or an array)',
      field: field,
    );
  }
  final map = _asPlainMap(raw, field);
  _expectKeys(map, _anchorKeys, field);

  if (map['ref'] != null && map['aggregate'] != null) {
    throw ErgoFormatException(
      'fields "ref" and "aggregate" cannot appear together',
      field: field,
    );
  }

  String? ref;
  ErgoAnchor? refAnchor;
  final refRaw = map['ref'];
  if (refRaw is String) {
    if (ergoIsUnset(refRaw)) {
      throw ErgoFormatException(
        'a ref anchor cannot be \$unset',
        field: '$field.ref',
      );
    }
    ref = refRaw;
  } else if (refRaw != null) {
    refAnchor = _parseAnchor(refRaw, '$field.ref');
  }

  ErgoAggregate? aggregate;
  final aggregateRaw = map['aggregate'];
  if (aggregateRaw != null) {
    final aggregateMap = _asPlainMap(aggregateRaw, '$field.aggregate');
    _expectKeys(aggregateMap, const {'parts', 'method'}, '$field.aggregate');
    final partsRaw = aggregateMap['parts'] ?? const [];
    if (partsRaw is! List) {
      throw ErgoFormatException(
        'aggregate.parts should be an array',
        field: '$field.aggregate.parts',
      );
    }
    final parts = <Object>[];
    for (final part in partsRaw) {
      if (part is String) {
        parts.add(part);
      } else if (part is Map || part is List) {
        parts.add(_parseAnchor(part, '$field.aggregate.parts'));
      } else {
        throw ErgoFormatException(
          'aggregate parts should be point names or anchors',
          field: '$field.aggregate.parts',
        );
      }
    }
    final methodRaw = aggregateMap['method'];
    String? method;
    if (methodRaw != null) {
      if (methodRaw is! String ||
          (methodRaw != 'average' && methodRaw != 'intersect')) {
        throw ErgoFormatException(
          'unknown aggregator method "$methodRaw"',
          field: '$field.aggregate.method',
        );
      }
      method = methodRaw;
    }
    aggregate = ErgoAggregate(parts: parts, method: method);
  }

  Object? orientRotate(String name) {
    final value = map[name];
    if (value == null) return null;
    if (value is num || value is String) return value;
    if (value is Map || value is List) {
      return _parseAnchor(value, '$field.$name');
    }
    throw ErgoFormatException(
      'field "$name" should be a number, a point name or an anchor',
      field: '$field.$name',
    );
  }

  Object? shiftRaw = map['shift'];
  if (shiftRaw != null &&
      shiftRaw is! num &&
      shiftRaw is! String &&
      shiftRaw is! List) {
    throw ErgoFormatException(
      'field "shift" should be a number, an expression or an array',
      field: '$field.shift',
    );
  }
  if (shiftRaw is List) {
    for (final element in shiftRaw) {
      if (element != null && element is! num && element is! String) {
        throw ErgoFormatException(
          'field "shift" should contain numbers or expressions',
          field: '$field.shift',
        );
      }
    }
    shiftRaw = [for (final element in shiftRaw) element ?? 0];
  }

  String? affect;
  final affectRaw = map['affect'];
  if (affectRaw is String) {
    affect = affectRaw;
  } else if (affectRaw is List) {
    final chars = <String>[];
    for (final element in affectRaw) {
      if (element is! String) {
        throw ErgoFormatException(
          'field "affect" should contain x, y and r',
          field: '$field.affect',
        );
      }
      chars.add(element);
    }
    affect = chars.join();
  } else if (affectRaw != null) {
    throw ErgoFormatException(
      'field "affect" should be a string or an array of strings',
      field: '$field.affect',
    );
  }

  var resist = false;
  final resistRaw = map['resist'];
  if (resistRaw != null) {
    if (resistRaw is! bool) {
      throw ErgoFormatException(
        'field "resist" should be true or false',
        field: '$field.resist',
      );
    }
    resist = resistRaw;
  }

  return ErgoAnchor(
    ref: ref,
    aggregate: aggregate,
    orient: orientRotate('orient'),
    shift: shiftRaw,
    rotate: orientRotate('rotate'),
    affect: affect,
    resist: resist,
    refAnchor: refAnchor,
  );
}

ErgoMirror _parseMirror(Object? raw, Map<String, double> units, String field) {
  if (raw is num) {
    final value = raw.toDouble();
    if (!value.isFinite) {
      throw ErgoFormatException('mirror should be finite', field: field);
    }
    return ErgoMirror(x: value);
  }
  if (raw is String) {
    if (ergoIsUnset(raw)) {
      throw ErgoFormatException('mirror cannot be \$unset', field: field);
    }
    final numeric = ergoTryEvalExpression(raw, units);
    if (numeric != null) return ErgoMirror(x: numeric);
    return ErgoMirror(ref: ErgoAnchor(ref: raw));
  }
  if (raw is List) {
    return ErgoMirror(ref: _parseAnchor(raw, field));
  }
  if (raw is Map) {
    final map = _asPlainMap(raw, field);
    _expectKeys(map, {..._anchorKeys, 'distance'}, field);
    final distanceRaw = map['distance'];
    final distance = distanceRaw == null
        ? 0.0
        : ergoEvalValue(distanceRaw, units, '$field.distance');
    final anchorMap = <String, Object?>{
      for (final entry in map.entries)
        if (entry.key != 'distance') entry.key: entry.value,
    };
    return ErgoMirror(
      ref: anchorMap.isEmpty ? null : _parseAnchor(anchorMap, field),
      distance: distance,
    );
  }
  throw ErgoFormatException(
    'mirror should be a number, a point name or an anchor object',
    field: field,
  );
}

ErgoColumn _parseColumn(String name, Object? raw, String field) {
  if (raw == null) return ErgoColumn(name);
  final map = _asPlainMap(raw, field);
  _expectKeys(map, const {'rows', 'key'}, field);
  final rowsRaw = map['rows'] ?? const <String, Object?>{};
  final rowsMap = _asPlainMap(rowsRaw, '$field.rows');
  return ErgoColumn(
    name,
    key: _parseKey(map['key'], '$field.key'),
    rows: {
      for (final entry in rowsMap.entries)
        entry.key: _parseKey(entry.value, '$field.rows.${entry.key}'),
    },
  );
}

ErgoZone _parseZone(String name, Object? raw, Map<String, double> units) {
  final field = 'points.zones.$name';
  final map = raw == null ? const <String, Object?>{} : _asPlainMap(raw, field);
  _expectKeys(map, const {
    'anchor',
    'columns',
    'rows',
    'key',
    'rotate',
    'mirror',
  }, field);

  final columnsRaw = map['columns'] ?? const <String, Object?>{};
  final columnsMap = _asPlainMap(columnsRaw, '$field.columns');
  final rowsRaw = map['rows'] ?? const <String, Object?>{};
  final rowsMap = _asPlainMap(rowsRaw, '$field.rows');

  return ErgoZone(
    name,
    anchor: map['anchor'] == null
        ? null
        : _parseAnchor(map['anchor'], '$field.anchor'),
    columns: [
      for (final entry in columnsMap.entries)
        _parseColumn(entry.key, entry.value, '$field.columns.${entry.key}'),
    ],
    rows: {
      for (final entry in rowsMap.entries)
        entry.key: _parseKey(entry.value, '$field.rows.${entry.key}'),
    },
    key: _parseKey(map['key'], '$field.key'),
    rotate: map['rotate'] == null
        ? 0
        : ergoEvalValue(map['rotate'], units, '$field.rotate'),
    mirror: map['mirror'] == null
        ? null
        : _parseMirror(map['mirror'], units, '$field.mirror'),
  );
}
