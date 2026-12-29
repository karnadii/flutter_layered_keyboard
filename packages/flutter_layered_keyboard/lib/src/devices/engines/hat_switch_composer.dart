// The engines are pure Dart: they may import only dart:core, dart:math,
// dart:async, package:collection and package:meta, and never Flutter. The
// test test/devices/engine_boundary_test.dart enforces the imports.

import 'dart:math' as math;

import 'package:meta/meta.dart' show experimental;

/// One of the four D-pad buttons that feed the hat switch.
///
/// The hat is composed from these cardinals, not from a diagonal button: a
/// diagonal is two cardinals held together.
///
/// Closed: a `switch` over every value needs no default case.
enum DPadDirection {
  /// Up.
  up,

  /// Down.
  down,

  /// Left.
  left,

  /// Right.
  right,
}

/// The position of a hat switch: eight directions clockwise from up, or
/// neutral.
///
/// This is the HID hat switch value order, with [neutral] for "no direction".
///
/// Closed: a `switch` over every value needs no default case.
@experimental
enum HatSwitchPosition {
  /// No direction is held.
  neutral,

  /// Up.
  up,

  /// Up and right.
  upRight,

  /// Right.
  right,

  /// Down and right.
  downRight,

  /// Down.
  down,

  /// Down and left.
  downLeft,

  /// Left.
  left,

  /// Up and left.
  upLeft,
}

/// Resolves a stick vector into the D-pad cardinals it holds.
///
/// It is the bridge between an analog stick and the four hat buttons: a
/// 4-way pad holds one cardinal, and an 8-way pad holds two on a diagonal.
/// [diagonalAngle] is the full angular width of each diagonal sector, so a
/// wider diagonal catches turns earlier.
@experimental
final class DPadSectors {
  /// Creates a sector resolver.
  ///
  /// [directions] is 4 or 8. [diagonalAngle] is in degrees, from 1 to 45.
  const DPadSectors({this.directions = 4, this.diagonalAngle = 30});

  /// The number of sectors: 4 or 8.
  final int directions;

  /// The full angular width of each diagonal sector, in degrees.
  final double diagonalAngle;

  /// The cardinals held by the vector ([x], [y]).
  ///
  /// X is positive to the right and Y positive down. The origin holds
  /// nothing.
  Set<DPadDirection> resolve(double x, double y) {
    if (!x.isFinite || !y.isFinite || (x == 0 && y == 0)) return const {};
    // Clockwise from up, in [0, 2 pi).
    final fromUp = (math.atan2(y, x) + math.pi / 2) % (2 * math.pi);
    if (directions == 4) {
      return {_cardinal((fromUp / (math.pi / 2)).round() % 4)};
    }
    final sector = (fromUp / (math.pi / 4)).round() % 8;
    if (sector.isEven) return {_cardinal(sector ~/ 2)};
    final centre = sector * math.pi / 4;
    var distance = (fromUp - centre).abs();
    if (distance > math.pi) distance = 2 * math.pi - distance;
    if (distance > diagonalAngle * math.pi / 180 / 2) {
      return {_cardinal((fromUp / (math.pi / 2)).round() % 4)};
    }
    return {
      _cardinal(((sector - 1) ~/ 2) % 4),
      _cardinal(((sector + 1) ~/ 2) % 4),
    };
  }

  /// Throws an [ArgumentError] when an option is out of range.
  void validate() {
    if (directions != 4 && directions != 8) {
      throw ArgumentError.value(
        directions,
        'DPadSectors.directions',
        'must be 4 or 8',
      );
    }
    if (!(diagonalAngle >= 1 && diagonalAngle <= 45)) {
      throw ArgumentError.value(
        diagonalAngle,
        'DPadSectors.diagonalAngle',
        'must be from 1 to 45 degrees',
      );
    }
  }

  static DPadDirection _cardinal(int index) => switch (index) {
    0 => DPadDirection.up,
    1 => DPadDirection.right,
    2 => DPadDirection.down,
    _ => DPadDirection.left,
  };
}
