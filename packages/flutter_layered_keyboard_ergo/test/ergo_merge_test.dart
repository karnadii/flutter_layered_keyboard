import 'package:flutter_layered_keyboard_ergo/flutter_layered_keyboard_ergo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('extend merges objects and arrays, replaces scalars', () {
    final base = const ErgoKey(
      stagger: 1,
      origin: (1, 2),
      data: {
        'a': 1,
        'nested': {'x': 1, 'y': 2},
      },
      tags: ['a', 'b'],
    );
    final merged = base.extend(
      const ErgoKey(
        stagger: 5,
        origin: (9, 2),
        data: {
          'nested': {'y': 9},
          'b': 2,
        },
        tags: ['z'],
      ),
    );
    expect(merged.stagger, 5);
    expect(merged.origin, (9, 2));
    expect(merged.data, {
      'a': 1,
      'nested': {'x': 1, 'y': 9},
      'b': 2,
    });
    expect(merged.tags, ['z', 'b']);
  });

  test('reset clears a field, and clearing every field a whole key', () {
    final base = const ErgoKey(stagger: 3, skip: true);
    expect(
      base.extend(const ErgoKey(reset: {ErgoKeyField.stagger})).stagger,
      isNull,
    );
    final cleared = base.extend(ErgoKey(reset: ErgoKeyField.values.toSet()));
    expect(cleared.stagger, isNull);
    expect(cleared.skip, isNull);
    expect(cleared, ErgoKey(reset: ErgoKeyField.values.toSet()));
    // A later level can supply the field again.
    expect(cleared.extend(const ErgoKey(stagger: 7)).stagger, 7);
  });

  test(r"a '$unset' value in data removes the inherited entry", () {
    final base = const ErgoKey(data: {'net': 'A', 'keep': 1});
    final merged = base.extend(const ErgoKey(data: {'net': r'$unset'}));
    expect(merged.data, {'keep': 1});
  });

  test('the merge order reaches from points.key to the column row', () {
    final result = ErgoConfig.parseYaml('''
points:
  key: {stagger: 1, padding: 10}
  zones:
    z:
      key: {stagger: 2}
      columns:
        c1: {rows: {r1: {}, r2: {}}}
        c2:
          key: {stagger: 3}
          rows:
            r1: {stagger: '\$unset'}
            r2: {stagger: 5, padding: '\$unset'}
      rows:
        r1: {stagger: 4, padding: 7}
        r2: {padding: 7}
        r3: {}
''').resolve();

    // c1: stagger comes from the zone row (4); each row's padding
    // is the zone row's 7 over points.key's 10.
    expect(result.points['z_c1_r1']!.y, 4);
    expect(result.points['z_c1_r2']!.y, 11);
    expect(result.points['z_c1_r3']!.y, 18);
    // c2: its first row's stagger is unset, so the built-in 0
    // applies; r2's padding is unset likewise (default u = 19)
    // when advancing to r3.
    expect(result.points['z_c2_r1']!.x, 19);
    expect(result.points['z_c2_r1']!.y, 4);
    expect(result.points['z_c2_r2']!.y, 11);
    expect(result.points['z_c2_r3']!.y, 30);
  });

  test('a whole row can be unset for one column', () {
    final result = ErgoConfig.parseYaml('''
points:
  zones:
    z:
      columns:
        c1: {rows: {r2: '\$unset'}}
        c2: {}
      rows: {r1: {}, r2: {}}
''').resolve();
    expect(result.points.keys, contains('z_c1_r1'));
    expect(result.points.keys, isNot(contains('z_c1_r2')));
    expect(result.points.keys, contains('z_c2_r2'));
  });

  test('ErgoRow.removed drops a zone row for one column in Dart', () {
    final result = const ErgoConfig(
      zones: [
        ErgoZone(
          'z',
          columns: [
            ErgoColumn('c1', rows: [ErgoRow.removed('r2')]),
            ErgoColumn('c2'),
          ],
          rows: [ErgoRow('r1'), ErgoRow('r2')],
        ),
      ],
    ).resolve();
    expect(result.points.keys, contains('z_c1_r1'));
    expect(result.points.keys, isNot(contains('z_c1_r2')));
    expect(result.points.keys, contains('z_c2_r2'));
  });

  test('reset in Dart drops an inherited padding', () {
    // Points key padding is 10, a zone row sets 7, and one column
    // row resets it, so advancing to the next row uses the
    // built-in padding u = 19.
    final result = const ErgoConfig(
      key: ErgoKey(padding: 10),
      zones: [
        ErgoZone(
          'z',
          rows: [
            ErgoRow('r1', key: ErgoKey(padding: 7)),
            ErgoRow('r2'),
            ErgoRow('r3'),
          ],
          columns: [
            ErgoColumn(
              'c',
              rows: [
                ErgoRow('r1', key: ErgoKey(reset: {ErgoKeyField.padding})),
              ],
            ),
          ],
        ),
      ],
    ).resolve();
    expect(result.points['z_c_r1']!.y, 0);
    expect(result.points['z_c_r2']!.y, 19);
    expect(result.points['z_c_r3']!.y, 29);
  });

  test('dotted keys unnest at every level', () {
    final result = ErgoConfig.parseYaml('''
points:
  zones.z:
    columns:
      c1:
        rows.top.skip: true
        key.stagger: 6
      c2: {}
    rows: {top: {}, bottom: {}}
''').resolve();
    // The skipped top key still advances the column by one padding.
    expect(result.points.keys, isNot(contains('z_c1_top')));
    expect(result.points['z_c1_bottom']!.y, 6 + 19);
    expect(result.points['z_c2_top']!.y, 6);
    expect(result.points['z_c2_bottom']!.y, 6 + 19);
  });

  test(r'$extends layers a zone over another zone', () {
    final result = ErgoConfig.parseYaml('''
points:
  zones:
    template:
      anchor: {shift: [500, 500]}
      key: {padding: 7, spread: 33}
      columns: {c: {rows: {r1: {}, r2: {}}}}
    copy:
      '\$extends': points.zones.template
      anchor: {shift: [100, 0]}
''').resolve();
    expect(result.points['copy_c_r1']!.x, 100);
    expect(result.points['copy_c_r1']!.y, 0);
    expect(result.points['copy_c_r2']!.y, 7);
  });

  test(r'$extends can target one key object', () {
    final result = ErgoConfig.parseYaml('''
points:
  zones:
    template:
      key: {padding: 7, spread: 33}
      columns: {c: {rows: {r1: {}, r2: {}}}}
    main:
      key:
        '\$extends': points.zones.template.key
        spread: 44
      columns:
        a: {rows: {r1: {}, r2: {}}}
        b: {rows: {r1: {}, r2: {}}}
''').resolve();
    expect(result.points['main_a_r2']!.y, 7);
    expect(result.points['main_b_r1']!.x, 44);
  });

  test(r'a circular $extends is an error', () {
    expect(
      () => ErgoConfig.parseYaml('''
points:
  zones:
    x:
      '\$extends': points.zones.y
      columns: {c: {rows: {r: {}}}}
    y:
      '\$extends': points.zones.x
''').resolve(),
      throwsA(
        isA<ErgoFormatException>().having(
          (e) => e.reason,
          'reason',
          contains('circular'),
        ),
      ),
    );
  });
}
