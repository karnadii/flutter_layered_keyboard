import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;

/// The KLE properties one item of a KLE document carries.
///
/// The names are KLE's own: `x y w h x2 y2 w2 h2 r rx ry a c t f f2 fa p d g
/// l n`. A null field means the item sets nothing, so the value in effect
/// before it stays. A field is not the same as KLE's default: an item may set
/// a value equal to the default to reset one an earlier item changed.
///
/// [c] is a color rather than KLE's string, and [fa] is the list of font sizes
/// KLE writes for the legend slots. [t] stays KLE's string, because it holds
/// one color per line.
@immutable
class KleProperties {
  /// Creates a set of properties; every field is optional.
  const KleProperties({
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

  /// The cursor's horizontal offset, in key units.
  final double? x;

  /// The cursor's vertical offset, in key units.
  final double? y;

  /// The key's width, in key units.
  final double? w;

  /// The key's height, in key units.
  final double? h;

  /// The second rectangle's horizontal offset from the first.
  final double? x2;

  /// The second rectangle's vertical offset from the first.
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

  /// Whether no property is set.
  bool get isEmpty =>
      x == null &&
      y == null &&
      w == null &&
      h == null &&
      x2 == null &&
      y2 == null &&
      w2 == null &&
      h2 == null &&
      r == null &&
      rx == null &&
      ry == null &&
      a == null &&
      c == null &&
      t == null &&
      f == null &&
      f2 == null &&
      fa == null &&
      p == null &&
      d == null &&
      g == null &&
      l == null &&
      n == null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KleProperties &&
          other.x == x &&
          other.y == y &&
          other.w == w &&
          other.h == h &&
          other.x2 == x2 &&
          other.y2 == y2 &&
          other.w2 == w2 &&
          other.h2 == h2 &&
          other.r == r &&
          other.rx == rx &&
          other.ry == ry &&
          other.a == a &&
          other.c == c &&
          other.t == t &&
          other.f == f &&
          other.f2 == f2 &&
          listEquals(other.fa, fa) &&
          other.p == p &&
          other.d == d &&
          other.g == g &&
          other.l == l &&
          other.n == n;

  @override
  int get hashCode => Object.hashAll([
    x,
    y,
    w,
    h,
    x2,
    y2,
    w2,
    h2,
    r,
    rx,
    ry,
    a,
    c,
    t,
    f,
    f2,
    fa == null ? null : Object.hashAll(fa!),
    p,
    d,
    g,
    l,
    n,
  ]);

  @override
  String toString() {
    final set = <String>[
      if (x != null) 'x: $x',
      if (y != null) 'y: $y',
      if (w != null) 'w: $w',
      if (h != null) 'h: $h',
      if (x2 != null) 'x2: $x2',
      if (y2 != null) 'y2: $y2',
      if (w2 != null) 'w2: $w2',
      if (h2 != null) 'h2: $h2',
      if (r != null) 'r: $r',
      if (rx != null) 'rx: $rx',
      if (ry != null) 'ry: $ry',
      if (a != null) 'a: $a',
      if (c != null) 'c: $c',
      if (t != null) 't: $t',
      if (f != null) 'f: $f',
      if (f2 != null) 'f2: $f2',
      if (fa != null) 'fa: $fa',
      if (p != null) 'p: $p',
      if (d != null) 'd: $d',
      if (g != null) 'g: $g',
      if (l != null) 'l: $l',
      if (n != null) 'n: $n',
    ];
    return 'KleProperties(${set.join(', ')})';
  }
}
