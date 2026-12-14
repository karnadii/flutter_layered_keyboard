/// Ergogen's built-in units and key defaults, as constants for Dart
/// authors: write `stagger: ErgoUnits.cy - 2` instead of an
/// expression string.
///
/// These are the values before any config `units` override them. A
/// config that overrides `u` (see `ErgoConfig.units`) still moves
/// the defaults derived from it (`$default_spread`, `$default_width`
/// and the like) at resolve time; these constants do not change.
abstract final class ErgoUnits {
  /// The 1u-chord unit: 19 mm.
  static const double u = 19;

  /// The ANSI unit: 19.05 mm.
  static const double U = 19.05;

  /// The MX switch width unit: 18 mm.
  static const double cx = 18;

  /// The MX switch height unit: 17 mm.
  static const double cy = 17;

  /// The default column stagger: 0 mm.
  static const double defaultStagger = 0;

  /// The default column spread before a `u` override: `u`.
  static const double defaultSpread = u;

  /// The default column splay: 0 degrees.
  static const double defaultSplay = 0;

  /// The default keycap width before a `u` override: `u - 1`.
  static const double defaultWidth = u - 1;

  /// The default keycap height before a `u` override: `u - 1`.
  static const double defaultHeight = u - 1;

  /// The default row padding before a `u` override: `u`.
  static const double defaultPadding = u;

  /// Ergogen's default autobind threshold.
  static const double defaultAutobind = 10;
}
