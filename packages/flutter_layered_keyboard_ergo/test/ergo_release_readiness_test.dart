import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard_ergo/flutter_layered_keyboard_ergo.dart';

void main() {
  test(
    'asymmetry aliases and aggregate methods use typed canonical values',
    () {
      final config = ErgoConfig.parseYaml('''
points:
  key: {asym: left}
  zones:
    z:
      anchor:
        aggregate: {method: intersect, parts: []}
      columns: {c: {}}
''');
      expect(config.key.asym, ErgoAsymmetry.source);
      expect(config.toYaml(), contains('asym: source'));
      expect(config.toYaml(), contains('method: intersect'));
      expect(
        const ErgoAggregate().effectiveMethod,
        ErgoAggregateMethod.average,
      );
    },
  );

  test('invalid layout scale reports units.u', () {
    for (final unit in [0.0, -1.0, double.nan, double.infinity]) {
      final failure = throwsA(
        isA<ErgoFormatException>().having((e) => e.field, 'field', 'units.u'),
      );
      expect(() => ErgoConfig(units: {'u': unit}).resolve(), failure);
      expect(
        () => ErgoResult(points: const {}, units: {'u': unit}).toLayout(),
        failure,
      );
    }
  });
  test('asymmetry inherits, overrides, and resets', () {
    const source = ErgoKey(asym: ErgoAsymmetry.source);
    expect(source.extend(const ErgoKey()).asym, ErgoAsymmetry.source);
    expect(
      source.extend(const ErgoKey(asym: ErgoAsymmetry.both)).asym,
      ErgoAsymmetry.both,
    );
    expect(
      source.extend(const ErgoKey(reset: {ErgoKeyField.asym})).asym,
      isNull,
    );
  });

  test('invalid YAML enum values report their field', () {
    expect(
      () => ErgoConfig.parseYaml('points: {key: {asym: invalid}, zones: {}}'),
      throwsA(
        isA<ErgoFormatException>().having(
          (e) => e.field,
          'field',
          'points.key.asym',
        ),
      ),
    );
    expect(
      () => ErgoConfig.parseYaml(
        'points: {zones: {z: {anchor: {aggregate: {method: invalid}}}}}',
      ),
      throwsA(
        isA<ErgoFormatException>().having(
          (e) => e.field,
          'field',
          'points.zones.z.anchor.aggregate.method',
        ),
      ),
    );
  });
}
