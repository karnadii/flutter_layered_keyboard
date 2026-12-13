import 'package:flutter_layered_keyboard_ergo/flutter_layered_keyboard_ergo.dart';
import 'package:flutter_test/flutter_test.dart';

ErgoResult _resolveWithUnits(Map<String, Object> units) =>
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

  test('expressions evaluate in order over earlier units', () {
    final units = _resolveWithUnits({
      'two_u': '2u',
      'from_two_u': 'two_u * 1.5',
      'signed': '-2u + cx',
      'angle': '90deg',
      'angle_sum': '(30 + 15)deg + 45deg',
      'funcs': 'sqrt(81) + abs(-1) + min(3, 1) + max(3, 1)',
      'power': '2^3^2',
      'trigonometry': 'sin(pi / 2) + cos(0)',
      'grouped': '(1 + 2) * u / 3',
      'half_u': 'u / 2',
    }).units;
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
    final units = _resolveWithUnits({
      'sss': 'triangle_sss(13, 14, 15)',
      'asa': 'triangle_asa(30, 10, 60)',
    }).units;
    // cos A = (14^2 + 15^2 - 13^2) / (2 * 14 * 15) = 0.6.
    expect(units['sss'], closeTo(53.1301024, 1e-6));
    // Third angle is 90 degrees: 10 * sin(30) / sin(90) = 5.
    expect(units['asa'], closeTo(5, 1e-9));
  });

  test('a forward reference in units is an error', () {
    expect(
      () => _resolveWithUnits({'a': 'b * 2', 'b': 3}),
      throwsA(
        isA<ErgoFormatException>()
            .having((e) => e.reason, 'reason', contains('unit "a"'))
            .having((e) => e.reason, 'reason', contains('unknown name "b"')),
      ),
    );
  });

  test('a broken expression and an impossible triangle are errors', () {
    expect(
      () => _resolveWithUnits({'a': 'u +'}),
      throwsA(isA<ErgoFormatException>()),
    );
    expect(
      () => _resolveWithUnits({'a': 'triangle_sss(1, 1, 5)'}),
      throwsA(
        isA<ErgoFormatException>().having(
          (e) => e.reason,
          'reason',
          contains('triangle_sss'),
        ),
      ),
    );
    expect(
      () => _resolveWithUnits({'a': 'triangle_asa(100, 10, 100)'}),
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
}
