import 'dart:math' as math;

import 'package:flutter/painting.dart' show Path;
import 'package:flutter_layered_keyboard_ergo/flutter_layered_keyboard_ergo.dart';
import 'package:flutter_test/flutter_test.dart';

ErgoZone _single(
  String name, {
  ErgoAnchor? anchor,
  ErgoMirror? mirror,
  double rotate = 0,
}) => ErgoZone(
  name,
  anchor: anchor,
  mirror: mirror,
  rotate: rotate,
  columns: const [
    ErgoColumn('c', rows: [ErgoRow('r')]),
  ],
);

Matcher _duplicateError(String point) => throwsA(
  isA<ErgoFormatException>()
      .having(
        (error) => error.reason,
        'reason',
        contains('defined more than once'),
      )
      .having((error) => error.reason, 'point', contains(point)),
);

void _expectAt(
  ErgoPoint point,
  double x,
  double y,
  double r, [
  double tolerance = 1e-9,
]) {
  expect(point.x, closeTo(x, tolerance), reason: '${point.meta.name}.x');
  expect(point.y, closeTo(y, tolerance), reason: '${point.meta.name}.y');
  expect(point.r, closeTo(r, tolerance), reason: '${point.meta.name}.r');
}

/// A quarter circle as ten exact chords, so distances and tangents
/// land on hand-computed vertices.
Path _quarterArc() {
  final path = Path()..moveTo(50, 0);
  for (var degrees = 10; degrees <= 90; degrees += 10) {
    final radians = degrees * math.pi / 180;
    path.lineTo(50 * math.cos(radians), 50 * math.sin(radians));
  }
  return path;
}

/// The chord length for a 10 degree step on a 50 mm circle.
final _chord = 100 * math.sin(5 * math.pi / 180);

void main() {
  test('stagger comes from the first row only', () {
    final result = const ErgoConfig(
      zones: [
        ErgoZone(
          'z',
          columns: [
            ErgoColumn(
              'c',
              rows: [
                ErgoRow('r1', key: ErgoKey(stagger: 100)),
                ErgoRow('r2', key: ErgoKey(stagger: 7)),
              ],
            ),
          ],
        ),
      ],
    ).resolve();
    _expectAt(result.points['z_c_r1']!, 0, 100, 0);
    // r2's own stagger never enters placement: one padding (u)
    // above r1.
    _expectAt(result.points['z_c_r2']!, 0, 100 + 19, 0);
  });

  test('the first column ignores spread; later spreads are first-row', () {
    final result = const ErgoConfig(
      zones: [
        ErgoZone(
          'z',
          columns: [
            ErgoColumn('c1', key: ErgoKey(spread: 555), rows: [ErgoRow('r')]),
            ErgoColumn(
              'c2',
              rows: [
                ErgoRow('r1', key: ErgoKey(spread: 30)),
                ErgoRow('r2', key: ErgoKey(spread: 999)),
              ],
            ),
          ],
        ),
      ],
    ).resolve();
    _expectAt(result.points['z_c1_r']!, 0, 0, 0);
    _expectAt(result.points['z_c2_r1']!, 30, 0, 0);
    _expectAt(result.points['z_c2_r2']!, 30, 19, 0);
  });

  test('a zone rotate turns its points about the origin', () {
    final result = ErgoConfig(
      zones: [
        _single('z', anchor: const ErgoAnchor(shift: (10, 0)), rotate: 90),
      ],
    ).resolve();
    _expectAt(result.points['z_c_r']!, 0, 10, 90);
  });

  test('the global rotate turns mirrored points the other way', () {
    final result = ErgoConfig(
      rotate: 90,
      zones: [
        _single(
          'z',
          anchor: const ErgoAnchor(shift: (10, 0)),
          mirror: const ErgoMirror(x: 50),
        ),
      ],
    ).resolve();
    _expectAt(result.points['z_c_r']!, 0, 10, 90);
    _expectAt(result.points['mirror_z_c_r']!, 0, -90, -90);
  });

  test('asym decides which mirrored copies survive', () {
    final result = const ErgoConfig(
      zones: [
        ErgoZone(
          'z',
          mirror: ErgoMirror(x: 19),
          columns: [
            ErgoColumn(
              'a',
              rows: [ErgoRow('r', key: ErgoKey(asym: ErgoAsymmetry.source))],
            ),
            ErgoColumn(
              'b',
              rows: [
                ErgoRow(
                  'r',
                  key: ErgoKey(
                    asym: ErgoAsymmetry.clone,
                    mirror: ErgoKey(width: 5),
                  ),
                ),
              ],
            ),
            ErgoColumn('c', rows: [ErgoRow('r')]),
          ],
        ),
      ],
    ).resolve();
    expect(result.points.keys, [
      'z_a_r',
      'z_c_r',
      'mirror_z_b_r',
      'mirror_z_c_r',
    ]);
    _expectAt(result.points['z_a_r']!, 0, 0, 0);
    _expectAt(result.points['z_c_r']!, 38, 0, 0);
    _expectAt(result.points['mirror_z_b_r']!, 19, 0, 0);
    _expectAt(result.points['mirror_z_c_r']!, 0, 0, 0);
    expect(result.points['mirror_z_b_r']!.meta.isMirrored, isTrue);
    expect(result.points['z_a_r']!.meta.isMirrored, isFalse);
    // The mirror key's overrides land on the copy only.
    expect(result.points['mirror_z_b_r']!.meta.width, 5);
  });

  test('the global mirror skips points a zone already mirrored', () {
    final result = ErgoConfig(
      mirror: const ErgoMirror(x: 100),
      zones: [
        _single('z1', mirror: const ErgoMirror(x: 0)),
        _single('z2', anchor: const ErgoAnchor(shift: (10, 0))),
      ],
    ).resolve();
    expect(result.points.keys.toSet(), {
      'z1_c_r',
      'mirror_z1_c_r',
      'z2_c_r',
      'mirror_z2_c_r',
    });
    _expectAt(result.points['mirror_z2_c_r']!, 190, 0, 0);
  });

  test('a numeric YAML mirror is the axis x', () {
    final result = ErgoConfig.parseYaml('''
points:
  zones:
    z:
      anchor: {shift: [10, 0]}
      columns: {c: {rows: {r: {}}}}
  mirror: 50
''').resolve();
    _expectAt(result.points['mirror_z_c_r']!, 90, 0, 0);
  });

  test('a skipped point is dropped but can be referenced', () {
    final result = ErgoConfig(
      zones: [
        const ErgoZone(
          'hidden',
          columns: [
            ErgoColumn(
              'c',
              rows: [
                ErgoRow('base', key: ErgoKey(skip: true)),
                ErgoRow('top'),
              ],
            ),
          ],
        ),
        _single(
          'thumb',
          anchor: const ErgoAnchor(ref: 'hidden_c_base', shift: (0, -19)),
        ),
      ],
    ).resolve();
    expect(result.points.keys, isNot(contains('hidden_c_base')));
    _expectAt(result.points['thumb_c_r']!, 0, -19, 0);
  });

  test('a duplicate point name is an error', () {
    expect(
      () => const ErgoConfig(
        zones: [
          ErgoZone(
            'z1',
            columns: [
              ErgoColumn(
                'c',
                rows: [ErgoRow('r', key: ErgoKey(name: 'dup'))],
              ),
            ],
          ),
          ErgoZone(
            'z2',
            columns: [
              ErgoColumn(
                'c',
                rows: [ErgoRow('r', key: ErgoKey(name: 'dup'))],
              ),
            ],
          ),
        ],
      ).resolve(),
      throwsA(
        isA<ErgoFormatException>().having(
          (e) => e.reason,
          'reason',
          contains('defined more than once'),
        ),
      ),
    );
  });

  test('a duplicate zone name is an error', () {
    expect(
      () => ErgoConfig(zones: [_single('z'), _single('z')]).resolve(),
      throwsA(
        isA<ErgoFormatException>().having(
          (e) => e.reason,
          'reason',
          allOf(contains('duplicate zone'), contains('"z"')),
        ),
      ),
    );
  });

  test('duplicate names within one grid zone are an error', () {
    expect(
      () => const ErgoConfig(
        zones: [
          ErgoZone(
            'z',
            columns: [
              ErgoColumn(
                'c',
                rows: [
                  ErgoRow('r1', key: ErgoKey(name: 'dup')),
                  ErgoRow('r2', key: ErgoKey(name: 'dup')),
                ],
              ),
            ],
          ),
        ],
      ).resolve(),
      _duplicateError('dup'),
    );
  });

  test('a shortened _default name that already exists is an error', () {
    expect(
      () => const ErgoConfig(
        zones: [
          ErgoZone(
            'z',
            columns: [
              ErgoColumn(
                'c',
                rows: [
                  ErgoRow('r1', key: ErgoKey(name: 'x')),
                  ErgoRow('r2', key: ErgoKey(name: 'x_default')),
                ],
              ),
            ],
          ),
        ],
      ).resolve(),
      _duplicateError('x'),
    );
  });

  test('duplicate names within one path zone are an error', () {
    expect(
      () => ErgoConfig(
        zones: [
          ErgoPathZone(
            'arc',
            path: _quarterArc(),
            keys: const ['k', 'k'],
            spacing: 10,
          ),
        ],
      ).resolve(),
      _duplicateError('k'),
    );
  });

  test('a global mirror name that already exists is an error', () {
    expect(
      () => const ErgoConfig(
        mirror: ErgoMirror(x: 10),
        zones: [
          ErgoZone(
            'z',
            columns: [
              ErgoColumn(
                'c',
                rows: [
                  ErgoRow('r1', key: ErgoKey(name: 'x')),
                  ErgoRow('r2', key: ErgoKey(name: 'mirror_x')),
                ],
              ),
            ],
          ),
        ],
      ).resolve(),
      _duplicateError('mirror_x'),
    );
  });

  test('reordering rows changes equality and placement', () {
    ErgoConfig config(bool reversed) => ErgoConfig(
      zones: [
        ErgoZone(
          'z',
          columns: [
            ErgoColumn(
              'c',
              rows: reversed
                  ? [const ErgoRow('two'), const ErgoRow('one')]
                  : [const ErgoRow('one'), const ErgoRow('two')],
            ),
          ],
        ),
      ],
    );

    expect(config(false), isNot(equals(config(true))));
    expect(
      const ErgoConfig(units: {'a': 1, 'b': 2}),
      isNot(equals(const ErgoConfig(units: {'b': 2, 'a': 1}))),
    );

    final forward = config(false).resolve();
    final reversed = config(true).resolve();
    expect(forward.points['z_c_one']!.y, 0);
    expect(forward.points['z_c_two']!.y, 19);
    expect(reversed.points['z_c_one']!.y, 19);
    expect(reversed.points['z_c_two']!.y, 0);
  });

  test('a path zone lays keys on a circular arc, tangent-turned', () {
    final result = ErgoConfig(
      zones: [
        ErgoPathZone(
          'arc',
          path: _quarterArc(),
          keys: [for (var i = 0; i <= 9; i++) 'k$i'],
          spacing: _chord,
        ),
        _single('after', anchor: const ErgoAnchor(ref: 'k3')),
      ],
    ).resolve();
    // Centres sit on the arc one chord apart; each key turns to
    // the tangent there: the arriving chord's direction, its
    // mid-angle + 90 degrees.
    _expectAt(result.points['k0']!, 50, 0, 95, 1e-4);
    _expectAt(result.points['k3']!, 43.30127018922, 25, 115, 1e-4);
    _expectAt(result.points['k9']!, 0, 50, 175, 1e-4);
    // A later anchor can reference a path zone point.
    _expectAt(result.points['after_c_r']!, 43.30127018922, 25, 115, 1e-4);
  });

  test('a path zone can leave keys upright', () {
    final result = ErgoConfig(
      zones: [
        ErgoPathZone(
          'arc',
          path: _quarterArc(),
          keys: const ['k0', 'k1'],
          spacing: 10,
          alignToTangent: false,
        ),
      ],
    ).resolve();
    expect(result.points['k0']!.r, 0);
    expect(result.points['k1']!.r, 0);
  });

  test('a path zone past the path end is an error', () {
    expect(
      () => ErgoConfig(
        zones: [
          ErgoPathZone(
            'arc',
            path: _quarterArc(),
            keys: [for (var i = 0; i <= 10; i++) 'k$i'],
            spacing: _chord,
          ),
        ],
      ).resolve(),
      throwsA(
        isA<ErgoFormatException>().having(
          (e) => e.reason,
          'reason',
          contains('beyond the path length'),
        ),
      ),
    );
  });

  test('sections outside points are ignored with a warning', () {
    final result = ErgoConfig.parseYaml('''
outlines:
  case:
    - what: rectangle
points:
  zones:
    z:
      columns: {c: {rows: {r: {}}}}
''').resolve();
    expect(result.warnings.join('\n'), contains('outlines'));
    expect(result.points.keys, ['z_c_r']);
  });

  test(r'$params and $concat are unsupported', () {
    expect(
      () => ErgoConfig.parseYaml('''
points:
  '\$params': [x]
  zones:
    z:
      columns: {c: {rows: {r: {}}}}
'''),
      throwsA(isA<ErgoUnsupportedException>()),
    );
    expect(
      () => ErgoConfig.parseYaml('''
points:
  zones:
    z:
      key: {name: '\$concat("a")'}
      columns: {c: {rows: {r: {}}}}
'''),
      throwsA(isA<ErgoUnsupportedException>()),
    );
  });
}
