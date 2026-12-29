// The engines are pure Dart: they may import only dart:core, dart:math,
// dart:async, package:collection and package:meta, and never Flutter. The
// test test/devices/engine_boundary_test.dart enforces the imports.

/// Turns finger travel in logical pixels into wheel detents.
///
/// A wheel clicks in whole detents but a host can scroll smoothly, so the
/// accumulator keeps the leftover pixels and reports both the fractional
/// change and how many whole detents were crossed. Positive travel is up or
/// right, as in HID.
///
/// The travel is in unscaled logical pixels: the same finger movement gives
/// the same detents at any keyboard width.
final class WheelDetents {
  /// Creates an accumulator with [detentPixels] pixels per detent.
  ///
  /// [detentPixels] must be finite and greater than zero.
  WheelDetents({this.detentPixels = 12});

  /// How many logical pixels make one whole detent.
  final double detentPixels;

  double _travel = 0;
  int _whole = 0;

  /// The whole detents crossed since the start or the last [reset].
  ///
  /// It is signed: it counts down for negative travel.
  int get wholeDetents => _whole;

  /// Where the wheel sits between two detents, from -1 to 1.
  ///
  /// A drawing uses it to move its ridges by the fraction of a detent.
  double get fraction => _travel / detentPixels - _whole;

  /// Adds [pixels] of travel and reports what it did.
  ///
  /// `detents` is the fractional change for this call, so scrolling stays
  /// smooth. `crossed` is the signed number of whole detents that were passed,
  /// for feedback and notched mode.
  ({double detents, int crossed}) add(double pixels) {
    if (!pixels.isFinite || !(detentPixels > 0) || !detentPixels.isFinite) {
      return (detents: 0, crossed: 0);
    }
    final nextTravel = _travel + pixels;
    final detents = pixels / detentPixels;
    if (!nextTravel.isFinite ||
        !detents.isFinite ||
        !(nextTravel / detentPixels).isFinite) {
      return (detents: 0, crossed: 0);
    }
    _travel = nextTravel;
    final whole = _travel ~/ detentPixels;
    final crossed = whole - _whole;
    _whole = whole;
    return (detents: detents, crossed: crossed);
  }

  /// Forgets the travel so far, as a new touch does.
  void reset() {
    _travel = 0;
    _whole = 0;
  }

  /// Throws an [ArgumentError] when [detentPixels] is not positive.
  void validate() {
    if (!(detentPixels > 0) || !detentPixels.isFinite) {
      throw ArgumentError.value(
        detentPixels,
        'WheelDetents.detentPixels',
        'must be finite and greater than 0',
      );
    }
  }
}
