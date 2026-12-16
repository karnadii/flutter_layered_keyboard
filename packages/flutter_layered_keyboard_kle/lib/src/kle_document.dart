import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart'
    show KeyLegendPosition;

import 'kle_color.dart';
import 'kle_format_exception.dart';
import 'kle_interpreter.dart';
import 'kle_json_parser.dart';
import 'kle_layout.dart';
import 'kle_properties.dart';
import 'kle_source_writer.dart';

/// One element of a KLE row: a key or a bag of properties.
///
/// The family is closed: [KleProps] and [KleKeyItem] are all there is. Build
/// them with [Kle.key] and [Kle.props].
sealed class KleItem {
  const KleItem();

  /// The properties this item sets.
  KleProperties get properties;
}

/// A bag of KLE properties on its own, applied to the keys after it.
final class KleProps extends KleItem {
  /// Creates a property bag.
  const KleProps({
    this.x,
    this.y,
    this.w,
    this.h,
    this.x2,
    this.y2,
    this.w2,
    this.h2,
    this.r,
    this.rx,
    this.ry,
    this.a,
    this.c,
    this.t,
    this.f,
    this.f2,
    this.fa,
    this.p,
    this.d,
    this.g,
    this.l,
    this.n,
  });

  @override
  KleProperties get properties => KleProperties(
    x: x,
    y: y,
    w: w,
    h: h,
    x2: x2,
    y2: y2,
    w2: w2,
    h2: h2,
    r: r,
    rx: rx,
    ry: ry,
    a: a,
    c: c,
    t: t,
    f: f,
    f2: f2,
    fa: fa,
    p: p,
    d: d,
    g: g,
    l: l,
    n: n,
  );

  /// The cursor's horizontal offset, in key units.
  final double? x;

  /// The cursor's vertical offset, in key units.
  final double? y;

  /// The key's width, in key units.
  final double? w;

  /// The key's height, in key units.
  final double? h;

  /// The second rectangle's horizontal offset.
  final double? x2;

  /// The second rectangle's vertical offset.
  final double? y2;

  /// The second rectangle's width.
  final double? w2;

  /// The second rectangle's height.
  final double? h2;

  /// The rotation, in degrees.
  final double? r;

  /// The x of the rotation origin.
  final double? rx;

  /// The y of the rotation origin.
  final double? ry;

  /// The legend alignment, from 0 to 7.
  final int? a;

  /// The keycap color.
  final Color? c;

  /// The legend text colors, one per line.
  final String? t;

  /// The default legend font size.
  final double? f;

  /// The font size of every legend but the first line's.
  final double? f2;

  /// The font size of each legend line.
  final List<double>? fa;

  /// The keycap profile.
  final String? p;

  /// Whether the key is a decal.
  final bool? d;

  /// Whether the key is a ghost.
  final bool? g;

  /// Whether the key is stepped in the editor.
  final bool? l;

  /// Whether the key has a homing nub.
  final bool? n;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KleProps && other.properties == properties;

  @override
  int get hashCode => properties.hashCode;

  @override
  String toString() => 'Kle.props($properties)';
}

/// A key of a KLE row: its legends and the properties set just before it.
final class KleKeyItem extends KleItem {
  /// Creates a key.
  ///
  /// Give either [legendString], KLE's legend string with `\n` between the
  /// lines, or [legends], the same legends by where they sit. Giving both
  /// throws an [ArgumentError]. [id] names the key's slot; without it the
  /// slot is numbered in file order and the numbers move when a key is
  /// inserted, so an editor that keeps a selection should pass one. IDs are
  /// Dart-only: KLE source does not serialize them, and reimport assigns
  /// positional IDs.
  KleKeyItem(
    String? legendString, {
    Map<KeyLegendPosition, String>? legends,
    this.id,
    this.properties = const KleProperties(),
  }) : legendString = _checkLegendString(legendString, legends),
       legends = legends == null
           ? null
           : Map<KeyLegendPosition, String>.unmodifiable(legends);

  /// KLE's legend string, with `\n` between the lines, or null.
  final String? legendString;

  /// The legends by position, or null.
  ///
  /// This is a Dart shorthand for [legendString]: the document writes it out
  /// using KLE's alignment table when it exports.
  final Map<KeyLegendPosition, String>? legends;

  /// The slot id this key gets when the document resolves, or null for
  /// `kle:<index>`.
  final String? id;

  @override
  final KleProperties properties;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KleKeyItem &&
          other.legendString == legendString &&
          mapEquals(other.legends, legends) &&
          other.id == id &&
          other.properties == properties;

  @override
  int get hashCode => Object.hash(
    legendString,
    legends == null
        ? null
        : Object.hashAllUnordered(
            legends!.entries.map(
              (entry) => Object.hash(entry.key, entry.value),
            ),
          ),
    id,
    properties,
  );

  @override
  String toString() =>
      'Kle.key(${legendString ?? legends}, id: $id, $properties)';
}

/// The builders for [KleItem]s.
///
/// ```dart
/// final document = KleDocument.rows([
///   [Kle.key('Esc'), Kle.key('F1', x: 1)],
///   [Kle.props(a: 7), Kle.key('Enter', w: 2, id: 'enter')],
/// ]);
/// ```
abstract final class Kle {
  /// Creates a key with KLE's legend string and properties.
  ///
  /// [legendString] is KLE's own string, with `\n` between the lines. Pass
  /// [legends] instead to give the legends by where they sit; the two cannot
  /// be combined, and a key with only a map passes null as the string. The
  /// map is written out through KLE's alignment table, so every position in
  /// it must be one the alignment in effect can reach. See [KleKeyItem] for
  /// [id].
  static KleKeyItem key(
    String? legendString, {
    Map<KeyLegendPosition, String>? legends,
    String? id,
    double? x,
    double? y,
    double? w,
    double? h,
    double? x2,
    double? y2,
    double? w2,
    double? h2,
    double? r,
    double? rx,
    double? ry,
    int? a,
    Color? c,
    String? t,
    double? f,
    double? f2,
    List<double>? fa,
    String? p,
    bool? d,
    bool? g,
    bool? l,
    bool? n,
  }) {
    if (legendString != null && legends != null) {
      throw ArgumentError(
        'A key takes a KLE legend string or a legends map, not both',
      );
    }
    return KleKeyItem(
      legendString,
      legends: legends,
      id: id,
      properties: KleProperties(
        x: x,
        y: y,
        w: w,
        h: h,
        x2: x2,
        y2: y2,
        w2: w2,
        h2: h2,
        r: r,
        rx: rx,
        ry: ry,
        a: a,
        c: c,
        t: t,
        f: f,
        f2: f2,
        fa: fa,
        p: p,
        d: d,
        g: g,
        l: l,
        n: n,
      ),
    );
  }

  /// Creates a bag of properties.
  static KleProps props({
    double? x,
    double? y,
    double? w,
    double? h,
    double? x2,
    double? y2,
    double? w2,
    double? h2,
    double? r,
    double? rx,
    double? ry,
    int? a,
    Color? c,
    String? t,
    double? f,
    double? f2,
    List<double>? fa,
    String? p,
    bool? d,
    bool? g,
    bool? l,
    bool? n,
  }) => KleProps(
    x: x,
    y: y,
    w: w,
    h: h,
    x2: x2,
    y2: y2,
    w2: w2,
    h2: h2,
    r: r,
    rx: rx,
    ry: ry,
    a: a,
    c: c,
    t: t,
    f: f,
    f2: f2,
    fa: fa,
    p: p,
    d: d,
    g: g,
    l: l,
    n: n,
  );
}

/// A KLE layout as authored: rows of keys and property bags, plus metadata.
///
/// This is the source form, which keeps property bags, decals and legend
/// markup. [resolve] interprets it into the flat [KleLayout] of absolute
/// keys, and [toSource] writes it back as KLE JSON.
///
/// Build one by parsing KLE source or in Dart, and both go through the same
/// interpreter:
///
/// ```dart
/// final document = KleDocument.rows([
///   [Kle.key('Esc'), Kle.key('F1', x: 1)],
///   [Kle.key('!\n1')],
/// ], metadata: const KleMetadata(name: 'Demo'));
///
/// final layout = document.resolve();
/// final source = document.toSource();
/// ```
@immutable
class KleDocument {
  /// Creates a document from [rows] and [metadata].
  KleDocument({
    required List<List<KleItem>> rows,
    this.metadata = const KleMetadata(),
  }) : rows = List<List<KleItem>>.unmodifiable([
         for (final row in rows) List<KleItem>.unmodifiable(row),
       ]);

  /// Creates a document from ready-made rows.
  factory KleDocument.rows(
    List<List<KleItem>> rows, {
    KleMetadata metadata = const KleMetadata(),
  }) => KleDocument(rows: rows, metadata: metadata);

  /// Parses KLE [source].
  ///
  /// Accepts standard JSON, and KLE's lenient form with unquoted keys,
  /// single-quoted strings, comments and trailing commas, with or without
  /// the outer brackets (the raw-data tab's form). The metadata object, when
  /// there is one, stays in [metadata]; every row keeps its property bags,
  /// its decal keys and its legend markup as authored.
  ///
  /// Bad input throws a [KleFormatException] that names the row and the
  /// element in it.
  factory KleDocument.parse(String source) {
    if (source.trim().isEmpty) {
      throw const KleFormatException(
        row: -1,
        key: null,
        reason: 'expected a value at offset 0',
      );
    }
    final decoded = _decodeLayout(source);
    var metadata = const KleMetadata();
    final rows = <List<KleItem>>[];
    var dataRow = 0;
    for (var top = 0; top < decoded.length; top++) {
      final element = decoded[top];
      if (element is Map<String, Object?>) {
        if (top != 0) {
          throw const KleFormatException(
            row: -1,
            key: null,
            reason: 'keyboard metadata must be the first element',
          );
        }
        metadata = _parseMetadata(element);
        continue;
      }
      if (element is! List<Object?>) {
        throw KleFormatException(
          row: dataRow,
          key: null,
          reason: 'expected an array of keys for a row',
        );
      }
      final items = <KleItem>[];
      for (var k = 0; k < element.length; k++) {
        final item = element[k];
        if (item is String) {
          items.add(KleKeyItem(item));
        } else if (item is Map<String, Object?>) {
          items.add(_parseProps(item, row: dataRow, key: k));
        } else {
          throw KleFormatException(
            row: dataRow,
            key: k,
            reason: 'expected a key label or a property object',
          );
        }
      }
      rows.add(items);
      dataRow++;
    }
    return KleDocument(rows: rows, metadata: metadata);
  }

  /// The document of [layout]'s resolved keys.
  ///
  /// A [KleLayout] keeps only absolute keys, so the property bags, decals,
  /// markup and legend colors of the source are gone. Each key is written as
  /// its own row at its absolute position and size, with its legends encoded
  /// at alignment 0 and its font sizes in `fa`. Exporting this document
  /// reproduces the same geometry, legends and label sizes, not the original
  /// source text.
  ///
  /// KLE has no way to clear a keycap color or a legend text color, so a key
  /// without one after a key that set one keeps the earlier color. Use
  /// [KleDocument] to keep the authored form for those.
  factory KleDocument.fromLayout(KleLayout layout) {
    final rows = <List<KleItem>>[];
    var cursorX = 0.0;
    var cursorY = 0.0;
    var rotation = 0.0;
    var rotationX = 0.0;
    var rotationY = 0.0;
    var textSizes = List<double?>.filled(12, null);
    var first = true;
    for (final key in layout.keys) {
      if (!first) {
        cursorY += 1;
        cursorX = rotationX;
      }
      first = false;
      // rx and ry reset the cursor to the rotation origin, so they are only
      // written when the origin changed (and the cursor moved with it).
      final resetsRotation =
          key.rotationX != rotationX || key.rotationY != rotationY;
      if (resetsRotation) {
        cursorX = key.rotationX;
        cursorY = key.rotationY;
      }
      final x = key.x - cursorX;
      final y = key.y - cursorY;
      final sizes = _labelSizeLines(key.labelSizes);
      final fa = _encodeLabelSizes(sizes, textSizes);
      rows.add([
        Kle.key(
          _encodeLabels(key.labels),
          id: key.id,
          a: 0,
          x: x == 0 ? null : x,
          y: y == 0 ? null : y,
          w: key.width,
          h: key.height,
          x2: key.x2,
          y2: key.y2,
          w2: key.width2,
          h2: key.height2,
          r: key.rotation == rotation ? null : key.rotation,
          rx: resetsRotation ? key.rotationX : null,
          ry: resetsRotation ? key.rotationY : null,
          c: key.color,
          fa: fa,
          n: key.isHoming ? true : null,
          g: key.isGhost,
        ),
      ]);
      textSizes = sizes;
      rotation = key.rotation;
      rotationX = key.rotationX;
      rotationY = key.rotationY;
      cursorX = key.x + key.width;
      cursorY = key.y;
    }
    return KleDocument(rows: rows, metadata: layout.metadata);
  }

  /// The rows of items, in file order.
  final List<List<KleItem>> rows;

  /// The layout metadata, or an empty one when the source had none.
  final KleMetadata metadata;

  /// Interprets the document into absolute keys.
  ///
  /// Runs KLE's cursor, rotation and property rules over the rows. Throws a
  /// [KleFormatException] naming the row and element for a property that
  /// cannot apply where it is (a rotation outside a row's first element, a
  /// non-positive size, an alignment outside 0 to 7).
  KleLayout resolve() => interpretKleDocument(this);

  /// Writes the document as KLE source.
  ///
  /// With [raw] false this is the full form, an array with the metadata
  /// object first and one array per row. With [raw] true it is the raw-data
  /// form, without the outer brackets, as KLE's raw-data tab shows it.
  ///
  /// A property is written only where it changes what is in effect, so
  /// parsing the result preserves key geometry, legends, and KLE properties.
  /// Dart-authored IDs are not serialized; reimport assigns positional IDs.
  /// Positions stay the
  /// relative offsets they were authored as; use [KleDocument.fromLayout] to
  /// write absolute ones.
  String toSource({bool raw = false}) => writeKleSource(this, raw: raw);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! KleDocument ||
        other.metadata != metadata ||
        other.rows.length != rows.length) {
      return false;
    }
    for (var row = 0; row < rows.length; row++) {
      if (!listEquals(other.rows[row], rows[row])) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hash(metadata, Object.hashAll(rows.map(Object.hashAll)));

  @override
  String toString() => 'KleDocument(${rows.length} rows, metadata: $metadata)';
}

/// Checks that a key got a legend string or a legends map, not both.
String? _checkLegendString(
  String? legendString,
  Map<KeyLegendPosition, String>? legends,
) {
  if (legendString != null && legends != null) {
    throw ArgumentError(
      'A key takes a KLE legend string or a legends map, not both',
    );
  }
  return legendString;
}

/// Encodes twelve legend slots as KLE's legend string at alignment 0.
///
/// Text is escaped so that a legend that looks like markup, such as
/// `<Fn>` or an entity like `&lt;`, reads back as the same literal.
String _encodeLabels(List<String?> labels) {
  const table = [0, 6, 2, 8, 9, 11, 3, 5, 1, 4, 7, 10];
  final lines = List<String>.filled(12, '');
  for (var line = 0; line < table.length; line++) {
    final slot = table[line];
    if (slot < labels.length) lines[line] = _escapeKleLabel(labels[slot] ?? '');
  }
  var last = lines.length - 1;
  while (last >= 0 && lines[last].isEmpty) {
    last--;
  }
  return lines.take(last + 1).join('\n');
}

/// [text] as KLE legend text that reads back literally: HTML-significant
/// characters become entities, and line breaks become numeric ones so they
/// stay inside one legend line.
String _escapeKleLabel(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('\n', '&#10;')
    .replaceAll('\r', '&#13;');

/// The twelve label sizes in KLE's line order at alignment 0, with KLE's
/// default of 3 where a slot has none.
List<double> _labelSizeLines(List<double?> sizes) {
  const table = [0, 6, 2, 8, 9, 11, 3, 5, 1, 4, 7, 10];
  return [for (final slot in table) sizes[slot] ?? 3];
}

/// The `fa` that moves KLE's line sizes from [previous] to [lines], or null
/// when they already match.
///
/// Trailing defaults are trimmed, so an all-default reset is the empty list,
/// which KLE applies as "every line uses the default".
List<double>? _encodeLabelSizes(List<double> lines, List<double?> previous) {
  final same = [
    for (var line = 0; line < lines.length; line++)
      (previous[line] ?? 3) == lines[line],
  ].every((equal) => equal);
  if (same) return null;
  var last = lines.length - 1;
  while (last >= 0 && lines[last] == 3) {
    last--;
  }
  return lines.sublist(0, last + 1);
}

KleItem _parseProps(
  Map<String, Object?> bag, {
  required int row,
  required int key,
}) {
  KleFormatException bad(String reason) =>
      KleFormatException(row: row, key: key, reason: reason);

  if (key != 0 &&
      (bag['r'] != null || bag['rx'] != null || bag['ry'] != null)) {
    throw bad(
      'rotation can only be specified in the first property bag of a row',
    );
  }

  double? number(String name) {
    final value = bag[name];
    if (value == null) return null;
    if (value is num) {
      if (!value.isFinite) throw bad('property "$name" must be finite');
      return value.toDouble();
    }
    throw bad('property "$name" must be a number');
  }

  bool? boolean(String name) {
    final value = bag[name];
    if (value == null) return null;
    if (value is! bool) throw bad('property "$name" must be true or false');
    return value;
  }

  final a = bag['a'];
  int? align;
  if (a != null) {
    if (a is! num || !a.isFinite) {
      throw bad('property "a" must be a number from 0 to 7');
    }
    if (a.truncateToDouble() != a.toDouble() || a < 0 || a > 7) {
      throw bad('property "a" must be an integer from 0 to 7');
    }
    align = a.toInt();
  }

  Color? color;
  final c = bag['c'];
  if (c != null) {
    if (c is! String) throw bad('property "c" must be a color string');
    if (c.isNotEmpty) color = parseKleColor(c, row: row, key: key);
  }

  final t = bag['t'];
  if (t != null && t is! String) {
    throw bad('property "t" must be a color string');
  }

  final p = bag['p'];
  if (p != null && p is! String) {
    throw bad('property "p" must be a string');
  }

  final fa = bag['fa'];
  List<double>? sizes;
  if (fa != null) {
    if (fa is! List<Object?>) {
      throw bad('property "fa" must be an array of numbers');
    }
    sizes = [
      for (final size in fa)
        if (size is num && size.isFinite)
          size.toDouble()
        else
          throw bad('property "fa" must be an array of numbers'),
    ];
  }

  final w = number('w');
  if (w != null && w != 0 && w <= 0) {
    throw bad('property "w" must be positive');
  }
  final h = number('h');
  if (h != null && h != 0 && h <= 0) {
    throw bad('property "h" must be positive');
  }
  final w2 = number('w2');
  if (w2 != null && w2 != 0 && w2 <= 0) {
    throw bad('property "w2" must be positive');
  }
  final h2 = number('h2');
  if (h2 != null && h2 != 0 && h2 <= 0) {
    throw bad('property "h2" must be positive');
  }

  return KleProps(
    x: number('x'),
    y: number('y'),
    w: w,
    h: h,
    x2: number('x2'),
    y2: number('y2'),
    w2: w2,
    h2: h2,
    r: number('r'),
    rx: number('rx'),
    ry: number('ry'),
    a: align,
    c: color,
    t: t as String?,
    f: number('f'),
    f2: number('f2'),
    fa: sizes,
    p: p as String?,
    d: boolean('d'),
    g: boolean('g'),
    l: boolean('l'),
    n: boolean('n'),
  );
}

KleMetadata _parseMetadata(Map<String, Object?> bag) {
  KleFormatException bad(String reason) =>
      KleFormatException(row: -1, key: null, reason: reason);
  String? stringField(String name) {
    final value = bag[name];
    if (value == null) return null;
    if (value is! String) {
      throw bad('metadata "$name" must be a string');
    }
    return value;
  }

  Color? backgroundColor;
  final rawColor = bag['backcolor'] ?? bag['backgroundColor'];
  if (rawColor != null) {
    if (rawColor is! String) {
      throw bad('metadata "backcolor" must be a color string');
    }
    backgroundColor = parseKleColor(rawColor, row: -1);
  }
  final extras = <String, Object?>{...bag}
    ..remove('name')
    ..remove('author')
    ..remove('notes')
    ..remove('backcolor')
    ..remove('backgroundColor');
  return KleMetadata(
    name: stringField('name'),
    author: stringField('author'),
    notes: stringField('notes'),
    backgroundColor: backgroundColor,
    extras: Map<String, Object?>.unmodifiable(extras),
  );
}

/// Decodes [source] as rows, deciding the bracketless raw-data form from the
/// parsed structure rather than the first character.
///
/// A source that parses as one complete value whose elements are rows (or a
/// metadata map followed by rows) is the full form. Anything else - a single
/// row of strings and property bags, several rows separated by commas, or a
/// trailing comma after the last row - is read bracketed as `[source]`, and a
/// syntax error there has its offset shifted back by the added bracket so it
/// stays relative to [source].
List<Object?> _decodeLayout(String source) {
  Object? candidate;
  var parsed = false;
  try {
    candidate = KleJsonParser(source).parse();
    parsed = true;
  } on KleFormatException {
    // Not one complete value: the bracketless form below may be.
  }
  if (parsed && _isFullLayout(candidate)) {
    return candidate as List<Object?>;
  }
  try {
    return KleJsonParser('[$source]').parse() as List<Object?>;
  } on KleFormatException catch (error) {
    throw KleFormatException(
      row: error.row,
      key: error.key,
      reason: _withoutBracketOffset(error.reason),
    );
  }
}

/// Whether [value] reads as a full layout: rows, optionally preceded by a
/// metadata map.
bool _isFullLayout(Object? value) {
  if (value is! List<Object?>) return false;
  if (value.isEmpty) return true;
  if (value.any((element) => element is List<Object?>)) return true;
  return value.first is Map<String, Object?> &&
      value.skip(1).every((element) => element is List<Object?>);
}

/// [reason] with its error offset moved back one place, for a source that
/// had a bracket wrapped around it.
String _withoutBracketOffset(String reason) {
  return reason.replaceFirstMapped(RegExp(r'offset (\d+)'), (match) {
    final offset = int.parse(match.group(1)!) - 1;
    return 'offset ${offset < 0 ? 0 : offset}';
  });
}
