import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_ergo/flutter_layered_keyboard_ergo.dart';
import 'package:flutter_test/flutter_test.dart';

const _thumbFanYaml = '''
points:
  zones:
    thumbfan:
      key: {spread: 0, origin: [0, -57]}
      columns:
        inner:  {rows: {near: {}, far: {}}}
        home:   {key: {splay: -20}, rows: {near: {}, far: {}}}
        outer:  {key: {splay: -20}, rows: {near: {}, far: {}}}
''';

ErgoConfig _thumbFanTyped() => const ErgoConfig(
  zones: [
    ErgoZone(
      'thumbfan',
      key: ErgoKey(spread: 0, origin: (0, -57)),
      columns: [
        ErgoColumn('inner', rows: [ErgoRow('near'), ErgoRow('far')]),
        ErgoColumn(
          'home',
          key: ErgoKey(splay: -20),
          rows: [ErgoRow('near'), ErgoRow('far')],
        ),
        ErgoColumn(
          'outer',
          key: ErgoKey(splay: -20),
          rows: [ErgoRow('near'), ErgoRow('far')],
        ),
      ],
    ),
  ],
);

void _expectPoint(ErgoPoint point, double x, double y, double r) {
  expect(point.x, closeTo(x, 0.01), reason: '${point.meta.name}.x');
  expect(point.y, closeTo(y, 0.01), reason: '${point.meta.name}.y');
  expect(point.r, closeTo(r, 0.01), reason: '${point.meta.name}.r');
}

void _expectThumbFan(Map<String, ErgoPoint> points) {
  expect(points.keys, [
    'thumbfan_inner_near',
    'thumbfan_inner_far',
    'thumbfan_home_near',
    'thumbfan_home_far',
    'thumbfan_outer_near',
    'thumbfan_outer_far',
  ]);
  _expectPoint(points['thumbfan_inner_near']!, 0, 0, 0);
  _expectPoint(points['thumbfan_inner_far']!, 0, 19, 0);
  _expectPoint(points['thumbfan_home_near']!, 19.495, -3.438, -20);
  _expectPoint(points['thumbfan_home_far']!, 25.993, 14.416, -20);
  _expectPoint(points['thumbfan_outer_near']!, 36.639, -13.336, -40);
  _expectPoint(points['thumbfan_outer_far']!, 48.852, 1.219, -40);
}

void main() {
  test('the YAML thumb fan lands on the spec values', () {
    final result = ErgoConfig.parseYaml(_thumbFanYaml).resolve();
    _expectThumbFan(result.points);
  });

  test('the typed thumb fan lands on the same values', () {
    final result = _thumbFanTyped().resolve();
    _expectThumbFan(result.points);
  });

  test('home_near is (1.026, 0.181) at 20 degrees in canvas units', () {
    final result = ErgoConfig.parseYaml(_thumbFanYaml).resolve();
    final layout = result.toLayout();
    final canvas = layout.root as CanvasNode;
    CanvasChild childOf(String id) => canvas.children.singleWhere(
      (child) => child.node is KeySlot && (child.node as KeySlot).id == id,
    );

    final home = childOf('thumbfan_home_near');
    final inner = childOf('thumbfan_inner_near');
    final dx = (home.x + home.width / 2) - (inner.x + inner.width / 2);
    final dy = (home.y + home.height / 2) - (inner.y + inner.height / 2);
    expect(dx, closeTo(1.026, 0.001));
    expect(dy, closeTo(0.181, 0.001));
    expect(home.rotation, closeTo(20, 1e-9));

    // Default keycap size is (u - 1) mm on a 19 mm unit.
    expect(home.width, closeTo(18 / 19, 1e-9));
    expect(home.height, closeTo(18 / 19, 1e-9));
  });

  test('a rotation past 180 normalizes into (-180, 180]', () {
    final result = const ErgoConfig(
      zones: [
        ErgoZone(
          'z',
          anchor: ErgoAnchor(rotate: ErgoAngle.degrees(190)),
          columns: [
            ErgoColumn('c', rows: [ErgoRow('r')]),
          ],
        ),
      ],
    ).resolve();
    final layout = result.toLayout();
    final canvas = layout.root as CanvasNode;
    expect(canvas.children.single.rotation, closeTo(170, 1e-9));
    expect(result.points['z_c_r']!.r, closeTo(190, 1e-9));
  });
}
