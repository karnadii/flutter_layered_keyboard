import 'package:flutter/painting.dart' show Path;
import 'package:flutter_layered_keyboard_ergo/flutter_layered_keyboard_ergo.dart';
import 'package:flutter_test/flutter_test.dart';

/// The 36-key split from the D2 spec, as YAML.
const _splitYaml = '''
points:
  zones:
    matrix:
      anchor: {rotate: 5}
      columns:
        pinky:
        ring: {key.splay: -5, key.origin: [-12, -19], key.stagger: 12}
        middle: {key.stagger: 5}
        index: {key.stagger: -6}
        inner: {key.stagger: -2}
      rows: {bottom:, home:, top:}
    thumbfan:
      anchor: {ref: matrix_inner_bottom, shift: [-7, -19]}
      columns:
        near:
        home: {key.spread: 21.25, key.splay: -28, key.origin: [-11.75, -9]}
        far: {key.spread: 21.25, key.splay: -28, key.origin: [-9.5, -9]}
      rows: {thumb:}
  rotate: -20
  mirror: {ref: matrix_pinky_home, distance: 223.7529778}
''';

/// The same split built in Dart.
const _splitDart = ErgoConfig(
  zones: [
    ErgoZone(
      'matrix',
      anchor: ErgoAnchor(rotate: ErgoAngle.degrees(5)),
      columns: [
        ErgoColumn('pinky'),
        ErgoColumn(
          'ring',
          key: ErgoKey(splay: -5, origin: (-12, -19), stagger: 12),
        ),
        ErgoColumn('middle', key: ErgoKey(stagger: 5)),
        ErgoColumn('index', key: ErgoKey(stagger: -6)),
        ErgoColumn('inner', key: ErgoKey(stagger: -2)),
      ],
      rows: [ErgoRow('bottom'), ErgoRow('home'), ErgoRow('top')],
    ),
    ErgoZone(
      'thumbfan',
      anchor: ErgoAnchor(ref: 'matrix_inner_bottom', shift: (-7, -19)),
      columns: [
        ErgoColumn('near'),
        ErgoColumn(
          'home',
          key: ErgoKey(spread: 21.25, splay: -28, origin: (-11.75, -9)),
        ),
        ErgoColumn(
          'far',
          key: ErgoKey(spread: 21.25, splay: -28, origin: (-9.5, -9)),
        ),
      ],
      rows: [ErgoRow('thumb')],
    ),
  ],
  rotate: -20,
  mirror: ErgoMirror(ref: 'matrix_pinky_home', distance: 223.7529778),
);

/// YAML fixtures whose resolved points must survive a
/// `toYaml` round trip unchanged.
const _fixtureSources = <String>[
  _splitYaml,
  '''
units:
  kx: cx
points:
  zones:
    matrix:
      key: {spread: kx, padding: cy}
      columns:
        pinky: {key: {splay: 8, stagger: 4}, rows: {top: {skip: true}}}
        ring: {key: {stagger: 2}}
        middle: {}
        index: {key: {stagger: -3}}
        inner: {key: {stagger: -5}, rows: {bottom: {skip: true}}}
      rows: {bottom: {}, home: {}, top: {}}
    thumbfan:
      anchor: {ref: matrix_inner_bottom, shift: [-2, -cy]}
      key: {spread: 0, origin: [0, -57]}
      columns:
        inner: {rows: {near: {}, far: {}}}
        home: {key: {splay: -20}, rows: {near: {}, far: {}}}
        outer: {key: {splay: -20}, rows: {near: {}, far: {}}}
  mirror: {ref: matrix_inner_top, distance: 126}
''',
  '''
points:
  zones:
    thumbfan:
      key: {spread: 0, origin: [0, -57]}
      columns:
        inner:  {rows: {near: {}, far: {}}}
        home:   {key: {splay: -20}, rows: {near: {}, far: {}}}
        outer:  {key: {splay: -20}, rows: {near: {}, far: {}}}
''',
  '''
units:
  kx: cx
  gap: u - 1
variables:
  gap: u - 2
points:
  key: {padding: gap}
  zones:
    z:
      key: {spread: '2kx', tags: [alpha, beta], net: X}
      columns:
        a:
          rows:
            r1: {stagger: 3}
            r2: {}
        b: {rows: {r2: {skip: true}}}
      rows:
        r1: {padding: 7}
        r2: {name: '{{zone.name}}_{{col.name}}_{{row}}'}
  rotate: 13
''',
  '''
points:
  zones:
    src:
      anchor: {rotate: 45}
      columns: {c: {rows: {r: {}}}}
    src2:
      anchor: {shift: [10, 0], rotate: -45}
      columns: {c: {rows: {r: {}}}}
    mid:
      anchor:
        aggregate: {parts: [src_c_r, src2_c_r], method: intersect}
      columns: {c: {rows: {r: {}}}}
    aimed:
      anchor: {ref: src_c_r, orient: src2_c_r}
      columns: {c: {rows: {r: {}}}}
    chained:
      anchor:
        - {ref: src_c_r, shift: [1, 2]}
        - {shift: [3, 0], rotate: 15, affect: r}
      columns:
        c:
          rows:
            r: {adjust: {shift: [2, 1]}}
    m:
      anchor: {shift: [10, 0]}
      mirror: 0
      columns: {c: {rows: {r: {}}}}
    resistant:
      anchor: {ref: mirror_m_c_r, shift: [5, 0], rotate: 30, resist: true}
      columns: {c: {rows: {r: {}}}}
''',
  '''
points:
  zones:
    z:
      mirror: 19
      columns:
        a: {rows: {r: {asym: source}}}
        b: {rows: {r: {asym: clone, mirror: {width: 5}}}}
        c: {rows: {r: {}}}
        d: {key: {mirror: {height: 6}}, rows: {r: {}}}
''',
  '''
points:
  key: {stagger: 1, padding: 10}
  zones:
    template:
      anchor: {shift: [500, 500]}
      key: {padding: 7, spread: 33}
      columns: {c: {rows: {r1: {}, r2: {}}}}
    copy:
      '\$extends': points.zones.template
      anchor: {shift: [100, 0]}
      columns:
        c: {rows: {r2: '\$unset'}}
    main:
      key: {stagger: 2}
      columns:
        a: {rows: {r1: {padding: '\$unset'}}}
      rows: {r1: {padding: 3}, r2: {}}
''',
];

void main() {
  test('the Dart-built 36-key split equals the parsed YAML', () {
    expect(_splitDart, ErgoConfig.parseYaml(_splitYaml));
    expect(_splitDart.hashCode, ErgoConfig.parseYaml(_splitYaml).hashCode);
  });

  test('the 36-key split resolves to 36 points at the spec values', () {
    final points = _splitDart.resolve().points;
    expect(points, hasLength(36));
    final pinkyHome = points['matrix_pinky_home']!;
    expect(pinkyHome.x, closeTo(4.9, 0.2));
    expect(pinkyHome.y, closeTo(18.4, 0.2));
    expect(pinkyHome.r, closeTo(-15, 1e-9));
    final mirrored = points['mirror_matrix_pinky_home']!;
    expect(mirrored.x, closeTo(228.7, 0.2));
    expect(mirrored.y, closeTo(18.4, 0.2));
    expect(mirrored.r, closeTo(15, 1e-9));
  });

  test('parseYaml(toYaml) resolves to the same points for every fixture', () {
    for (final (index, source) in _fixtureSources.indexed) {
      final config = ErgoConfig.parseYaml(source);
      final before = config.resolve();
      final roundTripped = ErgoConfig.parseYaml(config.toYaml());
      final after = roundTripped.resolve();
      expect(after.points, before.points, reason: 'fixture $index points');
      expect(roundTripped, config, reason: 'fixture $index config');
    }
  });

  test('a Dart-built config round-trips through toYaml to an equal config', () {
    final config = const ErgoConfig(
      units: {'kx': ErgoUnits.cx, 'gap': ErgoUnits.u - 2},
      key: ErgoKey(padding: 10),
      zones: [
        ErgoZone(
          'a',
          columns: [
            ErgoColumn('c', rows: [ErgoRow('r')]),
          ],
        ),
        ErgoZone(
          'b',
          anchor: ErgoAnchor(shift: (10, 0)),
          columns: [
            ErgoColumn('c', rows: [ErgoRow('r')]),
          ],
        ),
        ErgoZone(
          'z',
          anchor: ErgoAnchor(
            aggregate: ErgoAggregate(
              parts: [
                ErgoAnchor(ref: 'a_c_r'),
                ErgoAnchor(ref: 'b_c_r', shift: (1, 2)),
              ],
              method: ErgoAggregateMethod.average,
            ),
            orient: ErgoAngle.towardAnchor(
              ErgoAnchor(ref: 'b_c_r', shift: (0, 5)),
            ),
          ),
          key: ErgoKey(
            spread: 19,
            padding: 7,
            reset: {ErgoKeyField.stagger},
            tags: ['x', 'y'],
            data: {
              'net': 'N1',
              'nested': {'p': 1},
            },
          ),
          columns: [
            ErgoColumn(
              'a',
              rows: [
                ErgoRow(
                  'r1',
                  key: ErgoKey(adjust: ErgoAnchor(shift: (2, 0))),
                ),
                ErgoRow.removed('r2'),
              ],
            ),
            ErgoColumn('b', rows: [ErgoRow('r1'), ErgoRow('r2')]),
          ],
          rows: [ErgoRow('r1'), ErgoRow('r2')],
          mirror: ErgoMirror(ref: 'z_a_r1', distance: 40),
        ),
      ],
      rotate: -3,
    );
    final yaml = config.toYaml();
    expect(yaml, contains('points:'));
    expect(yaml, contains('zones:'));
    expect(yaml, isNot(contains('matrix')), reason: 'no stray zones');
    final parsed = ErgoConfig.parseYaml(yaml);
    expect(parsed, config);
    expect(parsed.resolve().points, config.resolve().points);
  });

  group('toYaml rejects what YAML cannot represent', () {
    ErgoConfig configWith({
      String zone = 'z',
      String column = 'c',
      String row = 'r',
      ErgoKey key = const ErgoKey(),
    }) => ErgoConfig(
      zones: [
        ErgoZone(
          zone,
          key: key,
          columns: [
            ErgoColumn(column, rows: [ErgoRow(row)]),
          ],
        ),
      ],
    );

    Matcher unsupported() => throwsA(isA<ErgoUnsupportedException>());

    test('a literal dotted key in data would unnest on import', () {
      final config = configWith(
        key: const ErgoKey(data: {'firmware.code': 'KC_A'}),
      );
      // The model keeps the key literally when it resolves...
      expect(config.resolve().points, isNotEmpty);
      // ...but YAML would turn it into a nested map.
      expect(config.toYaml, unsupported());
    });

    test('a dotted key nested in data or in a list is rejected too', () {
      for (final data in <Map<String, Object?>>[
        {
          'firmware': {'code.v': 'KC_A'},
        },
        {
          'layers': [
            {'layer.0': 'KC_A'},
          ],
        },
      ]) {
        expect(configWith(key: ErgoKey(data: data)).toYaml, unsupported());
      }
    });

    test('a dotted zone, column or row name is rejected', () {
      expect(configWith(zone: 'left.half').toYaml, unsupported());
      expect(configWith(column: 'inner.edge').toYaml, unsupported());
      expect(configWith(row: 'home.row').toYaml, unsupported());
    });
  });

  test('toYaml of an ErgoPathZone throws', () {
    final path = Path()..lineTo(100, 0);
    final config = ErgoConfig(
      zones: [
        ErgoPathZone('arc', path: path, keys: const ['k0', 'k1'], spacing: 10),
      ],
    );
    expect(
      () => config.toYaml(),
      throwsA(
        isA<ErgoUnsupportedException>().having(
          (e) => e.feature,
          'feature',
          contains('ErgoPathZone'),
        ),
      ),
    );
  });

  test('duplicate zone names are rejected', () {
    final config = const ErgoConfig(
      zones: [
        ErgoZone(
          'z',
          columns: [
            ErgoColumn('c', rows: [ErgoRow('r')]),
          ],
        ),
        ErgoZone(
          'z',
          columns: [
            ErgoColumn('c', rows: [ErgoRow('r')]),
          ],
        ),
      ],
    );
    final matcher = throwsA(
      isA<ErgoFormatException>().having(
        (e) => e.reason,
        'reason',
        allOf(contains('duplicate'), contains('zone'), contains('"z"')),
      ),
    );
    expect(() => config.resolve(), matcher);
    expect(() => config.toYaml(), matcher);
  });

  test('duplicate column names are rejected', () {
    final config = const ErgoConfig(
      zones: [
        ErgoZone('z', columns: [ErgoColumn('c'), ErgoColumn('c')]),
      ],
    );
    expect(
      () => config.resolve(),
      throwsA(
        isA<ErgoFormatException>().having(
          (e) => e.reason,
          'reason',
          allOf(contains('duplicate'), contains('column'), contains('"c"')),
        ),
      ),
    );
  });

  test('duplicate row names are rejected at zone and column level', () {
    final zoneRows = const ErgoConfig(
      zones: [
        ErgoZone(
          'z',
          columns: [ErgoColumn('c')],
          rows: [ErgoRow('r'), ErgoRow('r')],
        ),
      ],
    );
    final columnRows = const ErgoConfig(
      zones: [
        ErgoZone(
          'z',
          columns: [
            ErgoColumn('c', rows: [ErgoRow('r'), ErgoRow('r')]),
          ],
        ),
      ],
    );
    for (final config in [zoneRows, columnRows]) {
      expect(
        () => config.resolve(),
        throwsA(
          isA<ErgoFormatException>().having(
            (e) => e.reason,
            'reason',
            allOf(contains('duplicate'), contains('row'), contains('"r"')),
          ),
        ),
      );
      expect(() => config.toYaml(), throwsA(isA<ErgoFormatException>()));
    }
  });

  test('parse warnings do not count towards equality', () {
    const points = '''
points:
  zones:
    z:
      columns: {c: {rows: {r: {}}}}
''';
    final plain = ErgoConfig.parseYaml(points);
    final withOutlines = ErgoConfig.parseYaml('''
outlines:
  case:
    - what: rectangle
$points''');
    expect(withOutlines.warnings, isNotEmpty);
    expect(withOutlines, plain);
    expect(withOutlines.hashCode, plain.hashCode);
  });

  test('ErgoAngle.toward in a key aims the key at an earlier point', () {
    final result = const ErgoConfig(
      zones: [
        ErgoZone(
          'src',
          columns: [
            ErgoColumn('c', rows: [ErgoRow('r')]),
          ],
          anchor: ErgoAnchor(shift: (30, 0)),
        ),
        ErgoZone(
          'z',
          anchor: ErgoAnchor(shift: (0, 0)),
          columns: [
            ErgoColumn(
              'c',
              rows: [
                ErgoRow('r', key: ErgoKey(orient: ErgoAngle.toward('src_c_r'))),
              ],
            ),
          ],
        ),
      ],
    ).resolve();
    // East of the key: local +y points along +x, which is -90 degrees.
    expect(result.points['z_c_r']!.r, closeTo(-90, 1e-9));
  });

  test('a circular arc path zone still resolves (sanity for Path import)', () {
    final points = ErgoConfig(
      zones: [
        ErgoPathZone(
          'arc',
          path: Path()..lineTo(50, 0),
          keys: const ['k0', 'k1'],
          spacing: 25,
        ),
      ],
    ).resolve().points;
    expect(points.keys, ['k0', 'k1']);
    expect(points['k1']!.x, closeTo(25, 1e-9));
  });
}
