import 'package:flutter_layered_keyboard_ergo/flutter_layered_keyboard_ergo.dart';
import 'package:flutter_test/flutter_test.dart';

ErgoResult _resolveWithUnits(Map<String, double> units) =>
    ErgoConfig(units: units).resolve();

void main() {
  test('the built-in units are present with Ergogen defaults', () {
    final units = _resolveWithUnits(const {}).units;
    expect(units['U'], 19.05);
    expect(units['u'], 19);
    expect(units['cx'], 18);
    expect(units['cy'], 17);
    expect(units[r'$default_stagger'], 0);
    expect(units[r'$default_spread'], 19);
    expect(units[r'$default_splay'], 0);
    expect(units[r'$default_width'], 18);
    expect(units[r'$default_height'], 18);
    expect(units[r'$default_padding'], 19);
  });

  test('ErgoUnits exposes the built-in defaults as constants', () {
    expect(ErgoUnits.U, 19.05);
    expect(ErgoUnits.u, 19);
    expect(ErgoUnits.cx, 18);
    expect(ErgoUnits.cy, 17);
    expect(ErgoUnits.defaultStagger, 0);
    expect(ErgoUnits.defaultSpread, ErgoUnits.u);
    expect(ErgoUnits.defaultSplay, 0);
    expect(ErgoUnits.defaultWidth, ErgoUnits.u - 1);
    expect(ErgoUnits.defaultHeight, ErgoUnits.u - 1);
    expect(ErgoUnits.defaultPadding, ErgoUnits.u);
  });

  test('YAML expressions evaluate in order over earlier units', () {
    final units = ErgoConfig.parseYaml('''
units:
  two_u: 2u
  from_two_u: two_u * 1.5
  signed: -2u + cx
  angle: 90deg
  angle_sum: (30 + 15)deg + 45deg
  funcs: sqrt(81) + abs(-1) + min(3, 1) + max(3, 1)
  power: 2^3^2
  trigonometry: sin(pi / 2) + cos(0)
  grouped: (1 + 2) * u / 3
  half_u: u / 2
points:
  zones:
    z:
      columns:
        a: {rows: {r: {}}}
''').units;
    expect(units['two_u'], 38);
    expect(units['from_two_u'], 57);
    expect(units['signed'], -20);
    expect(units['angle'], 90);
    expect(units['angle_sum'], 90);
    expect(units['funcs'], 14);
    expect(units['power'], 512);
    expect(units['trigonometry'], closeTo(2, 1e-12));
    expect(units['grouped'], 19);
    expect(units['half_u'], 9.5);
  });

  test('triangle solvers return degrees and lengths', () {
    final units = ErgoConfig.parseYaml('''
units:
  sss: triangle_sss(13, 14, 15)
  asa: triangle_asa(30, 10, 60)
points:
  zones:
    z:
      columns:
        a: {rows: {r: {}}}
''').units;
    // cos A = (14^2 + 15^2 - 13^2) / (2 * 14 * 15) = 0.6.
    expect(units['sss'], closeTo(53.1301024, 1e-6));
    // Third angle is 90 degrees: 10 * sin(30) / sin(90) = 5.
    expect(units['asa'], closeTo(5, 1e-9));
  });

  test('a forward reference in units is an error', () {
    expect(
      () => ErgoConfig.parseYaml('''
units:
  a: b * 2
  b: 3
points:
  zones:
    z:
      columns:
        a: {rows: {r: {}}}
'''),
      throwsA(
        isA<ErgoFormatException>()
            .having((e) => e.reason, 'reason', contains('unit "a"'))
            .having((e) => e.reason, 'reason', contains('unknown name "b"')),
      ),
    );
  });

  test('a broken expression and an impossible triangle are errors', () {
    String sourceWith(String expr) =>
        '''
units:
  a: $expr
points:
  zones:
    z:
      columns:
        a: {rows: {r: {}}}
''';
    expect(
      () => ErgoConfig.parseYaml(sourceWith('u +')),
      throwsA(isA<ErgoFormatException>()),
    );
    expect(
      () => ErgoConfig.parseYaml(sourceWith('triangle_sss(1, 1, 5)')),
      throwsA(
        isA<ErgoFormatException>().having(
          (e) => e.reason,
          'reason',
          contains('triangle_sss'),
        ),
      ),
    );
    expect(
      () => ErgoConfig.parseYaml(sourceWith('triangle_asa(100, 10, 100)')),
      throwsA(isA<ErgoFormatException>()),
    );
  });

  test('overriding u moves the defaults derived from it', () {
    final units = _resolveWithUnits({'u': 20}).units;
    expect(units['u'], 20);
    expect(units[r'$default_spread'], 20);
    expect(units[r'$default_width'], 19);
    expect(units[r'$default_padding'], 20);
  });

  test('variables override units in YAML', () {
    final result = ErgoConfig.parseYaml('''
units:
  u: 20
  gap: u - 19
variables:
  u: 25
points:
  zones:
    z:
      columns:
        a: {rows: {r: {}}}
        b: {rows: {r: {}}}
''').resolve();
    expect(result.units['u'], 25);
    expect(result.units['gap'], 6);
    // The default spread comes from the overridden u.
    expect(result.points['z_b_r']!.x, 25);
  });

  test('units and variables drive key fields as expressions', () {
    final result = ErgoConfig.parseYaml('''
units:
  kx: cx
points:
  zones:
    z:
      key: {spread: '2kx', padding: 'u / 2'}
      columns:
        a: {rows: {r1: {}, r2: {}}}
        b: {rows: {r1: {}}}
''').resolve();
    expect(result.points['z_b_r1']!.x, 36);
    expect(result.points['z_a_r2']!.y, 9.5);
  });

  test('key field expressions are numbers in the parsed config', () {
    final config = ErgoConfig.parseYaml('''
units:
  kx: cx
  double_kx: 2kx
points:
  zones:
    z:
      key: {spread: double_kx, padding: 'u / 2'}
      columns:
        a: {rows: {r: {}}}
''');
    expect(config.units, {'kx': 18, 'double_kx': 36});
    expect(config.zones.single.key.spread, 36);
    expect(config.zones.single.key.padding, 9.5);
    // And the Dart-built equivalent is the same config.
    expect(config.zones.single.key, const ErgoKey(spread: 36, padding: 9.5));
  });
}
