import 'package:yaml/yaml.dart';

import 'ergo_anchor.dart';
import 'ergo_config.dart';
import 'ergo_deep_value.dart';
import 'ergo_engine.dart';
import 'ergo_exceptions.dart';
import 'ergo_expression.dart';
import 'ergo_key.dart';
import 'ergo_yaml_writer.dart';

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

  final config = ErgoConfig(
    // The model holds evaluated numbers, not the expression
    // strings they came from: every user unit/variable, evaluated
    // in declaration order against the full unit table.
    units: Map<String, double>.unmodifiable({
      for (final name in userUnits.keys) name: units[name]!,
    }),
    zones: List<ErgoZone>.unmodifiable(zones),
    key: _parseKey(pointsRaw['key'], 'points.key', units),
    rotate: pointsRaw['rotate'] == null
        ? 0
        : ergoEvalValue(pointsRaw['rotate'], units, 'points.rotate'),
    mirror: pointsRaw['mirror'] == null
        ? null
        : _parseMirror(pointsRaw['mirror'], units, 'points.mirror'),
    warnings: List<String>.unmodifiable(warnings),
  );
  ergoValidateConfig(config);
  return config;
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

/// Reads a YAML angle: a number or numeric expression becomes
/// degrees, a non-numeric string names the point to aim at, and an
/// anchor object or chain aims at what that anchor resolves to.
ErgoAngle _angleFromYaml(
  Object? value,
  Map<String, double> units,
  String field,
) {
  if (value is num) {
    return ErgoAngle.degrees(ergoEvalValue(value, units, field));
  }
  if (value is String) {
    final numeric = ergoTryEvalExpression(value, units);
    if (numeric != null) return ErgoAngle.degrees(numeric);
    return ErgoAngle.toward(value);
  }
  if (value is Map || value is List) {
    return ErgoAngle.towardAnchor(_parseAnchor(value, field, units));
  }
  throw ErgoFormatException(
    'expected a number, a point name or an anchor',
    field: field,
  );
}

/// Evaluates a coordinate array to a record. Null and `$unset`
/// elements are 0, as they were when the engine evaluated them.
/// With [allowPartial] (key fields, which merge over earlier
/// levels) a one-element array sets the other coordinate to 0 and
/// the caller treats an empty array as inherit; without it (anchor
/// shifts) the array must have exactly two elements.
(double, double) _coordListValue(
  List<dynamic> value,
  Map<String, double> units,
  String field,
  String name, {
  required bool allowPartial,
}) {
  if (value.length > 2 || (!allowPartial && value.length != 2)) {
    throw ErgoFormatException(
      'field "$name" should be an array of length 2',
      field: field,
    );
  }
  double element(Object? entry) {
    if (entry == null || ergoIsUnset(entry)) return 0;
    if (entry is num || entry is String) {
      return ergoEvalValue(entry, units, field);
    }
    throw ErgoFormatException(
      'field "$name" should contain numbers or expressions',
      field: field,
    );
  }

  if (value.length == 1) return (element(value[0]), 0);
  return (element(value[0]), element(value[1]));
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

ErgoKey _parseKey(Object? raw, String field, Map<String, double> units) {
  if (raw == null) return const ErgoKey();
  if (ergoIsUnset(raw)) {
    // A whole-key $unset clears every field inherited so far.
    return ErgoKey(reset: ErgoKeyField.values.toSet());
  }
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

  final reset = <ErgoKeyField>{};

  double? numeric(String name, ErgoKeyField fieldEnum) {
    final value = map[name];
    if (value == null) return null;
    if (ergoIsUnset(value)) {
      reset.add(fieldEnum);
      return null;
    }
    if (value is num || value is String) {
      return ergoEvalValue(value, units, '$field.$name');
    }
    throw ErgoFormatException(
      'field "$name" should be a number or an expression',
      field: '$field.$name',
    );
  }

  (double, double)? coord(
    String name,
    ErgoKeyField fieldEnum, {
    required bool allowScalar,
  }) {
    final value = map[name];
    if (value == null) return null;
    if (ergoIsUnset(value)) {
      reset.add(fieldEnum);
      return null;
    }
    if (value is List) {
      if (value.isEmpty) return null;
      return _coordListValue(
        value,
        units,
        '$field.$name',
        name,
        allowPartial: true,
      );
    }
    if (allowScalar && (value is num || value is String)) {
      final single = ergoEvalValue(value, units, '$field.$name');
      return (single, single);
    }
    throw ErgoFormatException(
      allowScalar
          ? 'field "$name" should be a number, an expression or an array'
          : 'field "$name" should be an array',
      field: '$field.$name',
    );
  }

  ErgoAngle? angle(String name, ErgoKeyField fieldEnum) {
    final value = map[name];
    if (value == null) return null;
    if (ergoIsUnset(value)) {
      reset.add(fieldEnum);
      return null;
    }
    return _angleFromYaml(value, units, '$field.$name');
  }

  String? stringField(String name, ErgoKeyField fieldEnum) {
    final value = map[name];
    if (value == null) return null;
    if (ergoIsUnset(value)) {
      reset.add(fieldEnum);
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
      reset.add(ErgoKeyField.skip);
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
      reset.add(ErgoKeyField.adjust);
      return null;
    }
    return _parseAnchor(value, '$field.adjust', units);
  }

  ErgoKey? mirrorField() {
    final value = map['mirror'];
    if (value == null) return null;
    if (ergoIsUnset(value)) {
      reset.add(ErgoKeyField.mirror);
      return null;
    }
    return _parseKey(value, '$field.mirror', units);
  }

  List<String>? tagsField() {
    final value = map['tags'];
    if (value == null) return null;
    if (ergoIsUnset(value)) {
      reset.add(ErgoKeyField.tags);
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
      reset.add(ErgoKeyField.data);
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
    stagger: numeric('stagger', ErgoKeyField.stagger),
    spread: numeric('spread', ErgoKeyField.spread),
    splay: numeric('splay', ErgoKeyField.splay),
    origin: coord('origin', ErgoKeyField.origin, allowScalar: false),
    orient: angle('orient', ErgoKeyField.orient),
    shift: coord('shift', ErgoKeyField.shift, allowScalar: true),
    rotate: angle('rotate', ErgoKeyField.rotate),
    adjust: adjustField(),
    padding: numeric('padding', ErgoKeyField.padding),
    width: numeric('width', ErgoKeyField.width),
    height: numeric('height', ErgoKeyField.height),
    skip: skipField(),
    asym: _parseAsym(stringField('asym', ErgoKeyField.asym), '$field.asym'),
    mirror: mirrorField(),
    name: stringField('name', ErgoKeyField.name),
    colrow: stringField('colrow', ErgoKeyField.colrow),
    tags: tagsField(),
    data: data.isEmpty ? null : data,
    reset: Set<ErgoKeyField>.unmodifiable(reset),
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

ErgoAnchor _parseAnchor(Object? raw, String field, Map<String, double> units) {
  if (raw is String) {
    if (ergoIsUnset(raw)) return const ErgoAnchor();
    return ErgoAnchor(ref: raw);
  }
  if (raw is List) {
    return ErgoAnchor.chain([
      for (final element in raw) _parseAnchor(element, field, units),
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
    refAnchor = _parseAnchor(refRaw, '$field.ref', units);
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
    final parts = <ErgoAnchor>[];
    for (final part in partsRaw) {
      if (part is String) {
        parts.add(ErgoAnchor(ref: part));
      } else if (part is Map || part is List) {
        parts.add(_parseAnchor(part, '$field.aggregate.parts', units));
      } else {
        throw ErgoFormatException(
          'aggregate parts should be point names or anchors',
          field: '$field.aggregate.parts',
        );
      }
    }
    final methodRaw = aggregateMap['method'];
    ErgoAggregateMethod? method;
    if (methodRaw != null) {
      if (methodRaw is! String ||
          (methodRaw != 'average' && methodRaw != 'intersect')) {
        throw ErgoFormatException(
          'unknown aggregator method "$methodRaw"',
          field: '$field.aggregate.method',
        );
      }
      method = ErgoAggregateMethod.values.byName(methodRaw);
    }
    aggregate = ErgoAggregate(parts: parts, method: method);
  }

  ErgoAngle? angle(String name) {
    final value = map[name];
    if (value == null) return null;
    return _angleFromYaml(value, units, '$field.$name');
  }

  (double, double)? shiftRecord;
  final shiftRaw = map['shift'];
  if (shiftRaw != null) {
    if (shiftRaw is List) {
      shiftRecord = _coordListValue(
        shiftRaw,
        units,
        '$field.shift',
        'shift',
        allowPartial: false,
      );
    } else if (shiftRaw is num || shiftRaw is String) {
      final single = ergoEvalValue(shiftRaw, units, '$field.shift');
      shiftRecord = (single, single);
    } else {
      throw ErgoFormatException(
        'field "shift" should be a number, an expression or an array',
        field: '$field.shift',
      );
    }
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
    orient: angle('orient'),
    shift: shiftRecord,
    rotate: angle('rotate'),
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
    return ErgoMirror(ref: raw);
  }
  if (raw is List) {
    return ErgoMirror(anchor: _parseAnchor(raw, field, units));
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
    if (anchorMap.isEmpty) return ErgoMirror(distance: distance);
    final anchor = _parseAnchor(anchorMap, field, units);
    if (_isPlainRefAnchor(anchor)) {
      return ErgoMirror(ref: anchor.ref, distance: distance);
    }
    return ErgoMirror(anchor: anchor, distance: distance);
  }
  throw ErgoFormatException(
    'mirror should be a number, a point name or an anchor object',
    field: field,
  );
}

ErgoRow _parseRow(
  String name,
  Object? raw,
  String field,
  Map<String, double> units,
) {
  if (ergoIsUnset(raw)) return ErgoRow.removed(name);
  return ErgoRow(name, key: _parseKey(raw, field, units));
}

ErgoColumn _parseColumn(
  String name,
  Object? raw,
  String field,
  Map<String, double> units,
) {
  if (raw == null) return ErgoColumn(name);
  final map = _asPlainMap(raw, field);
  _expectKeys(map, const {'rows', 'key'}, field);
  final rowsRaw = map['rows'] ?? const <String, Object?>{};
  final rowsMap = _asPlainMap(rowsRaw, '$field.rows');
  return ErgoColumn(
    name,
    key: _parseKey(map['key'], '$field.key', units),
    rows: [
      for (final entry in rowsMap.entries)
        _parseRow(entry.key, entry.value, '$field.rows.${entry.key}', units),
    ],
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
        : ergoIsUnset(map['anchor'])
        ? const ErgoAnchor()
        : _parseAnchor(map['anchor'], '$field.anchor', units),
    columns: [
      for (final entry in columnsMap.entries)
        _parseColumn(
          entry.key,
          entry.value,
          '$field.columns.${entry.key}',
          units,
        ),
    ],
    rows: [
      for (final entry in rowsMap.entries)
        _parseRow(entry.key, entry.value, '$field.rows.${entry.key}', units),
    ],
    key: _parseKey(map['key'], '$field.key', units),
    rotate: map['rotate'] == null
        ? 0
        : ergoEvalValue(map['rotate'], units, '$field.rotate'),
    mirror: map['mirror'] == null
        ? null
        : _parseMirror(map['mirror'], units, '$field.mirror'),
  );
}

ErgoAsymmetry? _parseAsym(String? raw, String field) => switch (raw) {
  null => null,
  'both' => ErgoAsymmetry.both,
  'source' || 'origin' || 'base' || 'primary' || 'left' => ErgoAsymmetry.source,
  'clone' ||
  'image' ||
  'derived' ||
  'secondary' ||
  'right' => ErgoAsymmetry.clone,
  _ => throw ErgoFormatException(
    'asym should be one of [both, source, clone], got "$raw"',
    field: field,
  ),
};
