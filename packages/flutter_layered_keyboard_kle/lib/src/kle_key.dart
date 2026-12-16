import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;

/// One key of a KLE layout, at its absolute position in key units.
///
/// [x] and [y] are the key's left and top edges before [rotation] is
/// applied about ([rotationX], [rotationY]). [labels] holds the twelve
/// legend slots in KLE's normalized order, with empty slots null.
///
/// [x2], [y2], [width2] and [height2] are the second rectangle of an
/// oddly-shaped key, as set for this key: the offset is relative to
/// ([x], [y]), and a null or zero [width2] or [height2] follows
/// [width] or [height]. They are null when the source set nothing for
/// this key.
@immutable
class KleKey {
  /// Creates a key.
  const KleKey({
    required this.id,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.labels,
    this.labelColors = const [
      null,
      null,
      null,
      null,
      null,
      null,
      null,
      null,
      null,
      null,
      null,
      null,
    ],
    this.labelSizes = const [
      null,
      null,
      null,
      null,
      null,
      null,
      null,
      null,
      null,
      null,
      null,
      null,
    ],
    this.x2,
    this.y2,
    this.width2,
    this.height2,
    this.rotation = 0,
    this.rotationX = 0,
    this.rotationY = 0,
    this.color,
    this.isHoming = false,
    this.isGhost = false,
  }) : assert(labels.length == 12, 'a KleKey has twelve label slots'),
       assert(
         labelColors.length == 12,
         'a KleKey has twelve label color slots',
       ),
       assert(labelSizes.length == 12, 'a KleKey has twelve label size slots');

  /// The slot id this key gets in a layout built from its layout:
  /// `kle:<index>`, where the index counts the kept keys in file
  /// order (decals dropped), or the ID supplied in Dart. KLE source does not
  /// encode custom IDs.
  final String id;

  /// The left edge, in key units, before [rotation].
  final double x;

  /// The top edge, in key units, before [rotation].
  final double y;

  /// The width of the first rectangle, in key units.
  final double width;

  /// The height of the first rectangle, in key units.
  final double height;

  /// The second rectangle's horizontal offset from [x], or null.
  final double? x2;

  /// The second rectangle's vertical offset from [y], or null.
  final double? y2;

  /// The second rectangle's width, or null to follow [width].
  final double? width2;

  /// The second rectangle's height, or null to follow [height].
  final double? height2;

  /// How far the key turns, in degrees clockwise on screen.
  final double rotation;

  /// The x of the point the key turns around, in key units.
  final double rotationX;

  /// The y of the point the key turns around, in key units.
  final double rotationY;

  /// The twelve legend slots, HTML stripped and entities decoded.
  ///
  /// Empty slots are null. Slot 4 is the centred legend, slot 0 the
  /// top-left one, and slots 9 to 11 are the front legends.
  final List<String?> labels;

  /// The twelve legend text colors, by slot, or null where the source set
  /// none.
  ///
  /// They come from KLE's `t` property, with KLE's default text color for
  /// slots it does not name. A color that is not a hex color is null.
  final List<Color?> labelColors;

  /// The twelve legend font sizes, by slot, or null where KLE's default of 3
  /// applies.
  ///
  /// They come from KLE's `f`, `f2` and `fa` properties.
  final List<double?> labelSizes;

  /// The keycap color the source set for this key, or null.
  final Color? color;

  /// Whether the key carries a homing nub (`n` in the source).
  final bool isHoming;

  /// Whether the source ghosts this key (`g` in the source).
  final bool isGhost;

  /// The main legend: slot 4 when it has one, else slot 0, else the
  /// first non-empty slot, else null.
  String? get primaryLabel {
    String? at(int index) => index < labels.length ? labels[index] : null;
    final centred = at(4);
    if (centred != null && centred.isNotEmpty) return centred;
    final topLeft = at(0);
    if (topLeft != null && topLeft.isNotEmpty) return topLeft;
    for (final label in labels) {
      if (label != null && label.isNotEmpty) return label;
    }
    return null;
  }

  /// The second rectangle, resolved: null and zero sizes follow the
  /// first rectangle's size.
  ({double x, double y, double width, double height}) get _secondRect => (
    x: x + (x2 ?? 0),
    y: y + (y2 ?? 0),
    width: width2 == null || width2 == 0 ? width : width2!,
    height: height2 == null || height2 == 0 ? height : height2!,
  );

  /// Whether the second rectangle differs from the first, so the key
  /// is oddly shaped - a stepped Caps Lock, an ISO Enter - and its
  /// outline is the union of the two rectangles.
  bool get isStepped {
    final second = _secondRect;
    return second.x != x ||
        second.y != y ||
        second.width != width ||
        second.height != height;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KleKey &&
          other.id == id &&
          other.x == x &&
          other.y == y &&
          other.width == width &&
          other.height == height &&
          other.x2 == x2 &&
          other.y2 == y2 &&
          other.width2 == width2 &&
          other.height2 == height2 &&
          other.rotation == rotation &&
          other.rotationX == rotationX &&
          other.rotationY == rotationY &&
          other.color == color &&
          other.isHoming == isHoming &&
          other.isGhost == isGhost &&
          listEquals(other.labels, labels) &&
          listEquals(other.labelColors, labelColors) &&
          listEquals(other.labelSizes, labelSizes);

  @override
  int get hashCode => Object.hash(
    id,
    x,
    y,
    width,
    height,
    x2,
    y2,
    width2,
    height2,
    rotation,
    rotationX,
    rotationY,
    color,
    isHoming,
    isGhost,
    Object.hashAll(labels),
    Object.hashAll(labelColors),
    Object.hashAll(labelSizes),
  );

  @override
  String toString() =>
      'KleKey($id, x: $x, y: $y, width: $width, height: $height'
      '${isStepped ? ', stepped' : ''}'
      '${rotation == 0 ? '' : ', rotation: $rotation'}'
      '${primaryLabel == null ? '' : ', label: $primaryLabel'})';
}
