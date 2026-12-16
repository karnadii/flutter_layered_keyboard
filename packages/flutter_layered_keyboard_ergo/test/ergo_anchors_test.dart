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

void _expectAt(ErgoPoint point, double x, double y, double r) {
  expect(point.x, closeTo(x, 1e-9), reason: '${point.meta.name}.x');
  expect(point.y, closeTo(y, 1e-9), reason: '${point.meta.name}.y');
  expect(point.r, closeTo(r, 1e-9), reason: '${point.meta.name}.r');
}

/// Points at (0, 0, 45deg) and (10, 0, -45deg) to aim anchors with.
List<ErgoZone> _sources() => [
  _single('src', anchor: const ErgoAnchor(rotate: ErgoAngle.degrees(45))),
  _single(
    'src2',
    anchor: const ErgoAnchor(shift: (10, 0), rotate: ErgoAngle.degrees(-45)),
  ),
];

void main() {
  test('aggregate intersect crosses the parts local +y axes', () {
    final result = ErgoConfig(
      zones: [
        ..._sources(),
        _single(
          'mid',
          anchor: const ErgoAnchor(
            aggregate: ErgoAggregate(
              parts: [
                ErgoAnchor(ref: 'src_c_r'),
                ErgoAnchor(ref: 'src2_c_r'),
              ],
              method: ErgoAggregateMethod.intersect,
            ),
          ),
        ),
      ],
    ).resolve();
    // The axes are the lines y = -x and y = x - 10.
    _expectAt(result.points['mid_c_r']!, 5, -5, 0);
  });

  test('aggregate defaults to averaging x, y and r', () {
    final result = ErgoConfig(
      zones: [
        ..._sources(),
        _single(
          'mid',
          anchor: const ErgoAnchor(
            aggregate: ErgoAggregate(
              parts: [
                ErgoAnchor(ref: 'src_c_r'),
                ErgoAnchor(ref: 'src2_c_r'),
              ],
            ),
          ),
        ),
        _single('empty', anchor: const ErgoAnchor(aggregate: ErgoAggregate())),
      ],
    ).resolve();
    _expectAt(result.points['mid_c_r']!, 5, 0, 0);
    _expectAt(result.points['empty_c_r']!, 0, 0, 0);
  });

  test('parallel intersect parts are an error', () {
    expect(
      () => ErgoConfig(
        zones: [
          _single('a', anchor: const ErgoAnchor(shift: (0, 0))),
          _single('b', anchor: const ErgoAnchor(shift: (10, 0))),
          _single(
            'mid',
            anchor: const ErgoAnchor(
              aggregate: ErgoAggregate(
                parts: [
                  ErgoAnchor(ref: 'a_c_r'),
                  ErgoAnchor(ref: 'b_c_r'),
                ],
                method: ErgoAggregateMethod.intersect,
              ),
            ),
          ),
        ],
      ).resolve(),
      throwsA(
        isA<ErgoFormatException>().having(
          (e) => e.reason,
          'reason',
          contains('do not intersect'),
        ),
      ),
    );
  });

  test('ref reads only earlier points', () {
    expect(
      () => ErgoConfig(
        zones: [
          _single('early', anchor: const ErgoAnchor(ref: 'later_c_r')),
          _single('later'),
        ],
      ).resolve(),
      throwsA(
        isA<ErgoFormatException>().having(
          (e) => e.reason,
          'reason',
          contains('unknown point reference "later_c_r"'),
        ),
      ),
    );
  });

  test('a chain applies each step from the last result', () {
    final result = ErgoConfig(
      zones: [
        _single('p', anchor: const ErgoAnchor(shift: (10, 20))),
        _single(
          'q',
          anchor: const ErgoAnchor.chain([
            ErgoAnchor(shift: (5, 0)),
            ErgoAnchor(
              ref: 'p_c_r',
              shift: (5, 0),
              rotate: ErgoAngle.degrees(90),
              affect: 'r',
            ),
          ]),
        ),
      ],
    ).resolve();
    // Step 1 lands at (5, 0). Step 2 computes (15, 20, 90) from p,
    // but affect keeps only r, so x and y stay at step 1's (5, 0).
    _expectAt(result.points['q_c_r']!, 5, 0, 90);
  });

  test('ErgoAngle.toward aims local +y at its target', () {
    final result = ErgoConfig(
      zones: [
        _single('p', anchor: const ErgoAnchor(shift: (10, 20))),
        _single('east', anchor: const ErgoAnchor(shift: (20, 20))),
        _single(
          'aimed',
          anchor: const ErgoAnchor(
            ref: 'p_c_r',
            orient: ErgoAngle.toward('east_c_r'),
          ),
        ),
      ],
    ).resolve();
    // East of p: local +y points along +x, which is -90 degrees.
    _expectAt(result.points['aimed_c_r']!, 10, 20, -90);
  });

  test('resist keeps a mirrored shift and rotation un-negated', () {
    final result = ErgoConfig(
      zones: [
        _single(
          'm',
          anchor: const ErgoAnchor(shift: (10, 0)),
          mirror: const ErgoMirror(x: 0),
        ),
        _single(
          'plain',
          anchor: const ErgoAnchor(
            ref: 'mirror_m_c_r',
            shift: (5, 0),
            rotate: ErgoAngle.degrees(30),
          ),
        ),
        _single(
          'resistant',
          anchor: const ErgoAnchor(
            ref: 'mirror_m_c_r',
            shift: (5, 0),
            rotate: ErgoAngle.degrees(30),
            resist: true,
          ),
        ),
      ],
    ).resolve();
    _expectAt(result.points['mirror_m_c_r']!, -10, 0, 0);
    // The anchor negates the shift and rotation of a mirrored
    // point. The zone then transfers the anchor's rotation through
    // its cumulative rotations, which negates it a second time, so
    // resist flips the final rotation sign.
    _expectAt(result.points['plain_c_r']!, -15, 0, 30);
    _expectAt(result.points['resistant_c_r']!, -5, 0, -30);
  });

  test('adjust applies to a copy and does not accumulate', () {
    final result = const ErgoConfig(
      zones: [
        ErgoZone(
          'adj',
          columns: [
            ErgoColumn(
              'c',
              rows: [
                ErgoRow(
                  'r1',
                  key: ErgoKey(padding: 10, adjust: ErgoAnchor(shift: (3, 0))),
                ),
                ErgoRow(
                  'r2',
                  key: ErgoKey(adjust: ErgoAnchor(shift: (3, 0))),
                ),
              ],
            ),
          ],
        ),
      ],
    ).resolve();
    _expectAt(result.points['adj_c_r1']!, 3, 0, 0);
    _expectAt(result.points['adj_c_r2']!, 3, 10, 0);
  });

  test('an adjust anchor cannot reference points, as in Ergogen', () {
    expect(
      () => ErgoConfig(
        zones: [
          _single('p', anchor: const ErgoAnchor(shift: (10, 20))),
          const ErgoZone(
            'adj',
            columns: [
              ErgoColumn(
                'c',
                rows: [
                  ErgoRow(
                    'r',
                    key: ErgoKey(adjust: ErgoAnchor(ref: 'p_c_r')),
                  ),
                ],
              ),
            ],
          ),
        ],
      ).resolve(),
      throwsA(
        isA<ErgoFormatException>().having(
          (e) => e.reason,
          'reason',
          contains('unknown point reference "p_c_r"'),
        ),
      ),
    );
  });
}
