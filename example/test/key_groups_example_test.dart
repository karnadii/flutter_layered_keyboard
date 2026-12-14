import 'dart:math' as math;

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/key_groups_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void _tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpPage(WidgetTester tester) async {
  _tallView(tester);
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: KeyGroupsExample())),
  );
  await tester.pumpAndSettle();
}

String _typed(WidgetTester tester) => tester
    .widget<TextField>(find.byKey(const Key('key-groups-field')))
    .controller!
    .text;

/// The typing keyboard is the last [LayeredKeyboard] in the tree: the
/// select-mode [KeymapView] builds its own above it in the scroll area.
Finder _typingKey(String label) => find.descendant(
  of: find.byType(LayeredKeyboard).last,
  matching: find.byWidgetPredicate(
    (Widget widget) =>
        widget is LayeredKeyboardKey && widget.binding.label == label,
  ),
);

Finder _selectKey(String label) => find.descendant(
  of: find.byType(KeymapView),
  matching: find.byWidgetPredicate(
    (Widget widget) =>
        widget is LayeredKeyboardKey && widget.binding.label == label,
  ),
);

Rect _cell(WidgetTester tester, Finder finder) => tester.getRect(finder);

/// The centre of the pad whose arms carry [labels] (up, right, down,
/// left): the average of the arms' centres.
Offset _padCenter(WidgetTester tester, List<String> labels) {
  final List<Offset> centers = <Offset>[
    for (final String label in labels) _cell(tester, _typingKey(label)).center,
  ];
  double dx = 0;
  double dy = 0;
  for (final Offset center in centers) {
    dx += center.dx;
    dy += center.dy;
  }
  return Offset(dx / centers.length, dy / centers.length);
}

/// The point [degrees] clockwise from up, [radius] from [center].
Offset _polar(Offset center, double degrees, double radius) {
  final double radians = degrees * math.pi / 180;
  return center + Offset(math.sin(radians), -math.cos(radians)) * radius;
}

void main() {
  testWidgets('rolling a held touch across the roll pad types both arms', (
    tester,
  ) async {
    await _pumpPage(tester);

    final Offset center = _padCenter(tester, const <String>[
      'Q',
      'W',
      'A',
      'S',
    ]);
    final double radius =
        (center.dy - _cell(tester, _typingKey('Q')).top) * 0.6;
    final TestGesture gesture = await tester.startGesture(
      _polar(center, 0, radius),
    );
    await tester.pump();
    await gesture.moveTo(_polar(center, 90, radius));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(_typed(tester), 'qw');
    expect(
      tester.widget<Text>(find.byKey(const Key('key-groups-log'))).data,
      contains('keyTap'),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a diagonal touch on the chord pad presses both neighbours', (
    tester,
  ) async {
    await _pumpPage(tester);

    final Offset center = _padCenter(tester, const <String>[
      'I',
      'O',
      'K',
      'L',
    ]);
    final double radius =
        (center.dy - _cell(tester, _typingKey('I')).top) * 0.6;
    await tester.tapAt(_polar(center, 45, radius));
    await tester.pumpAndSettle();

    expect(_typed(tester), contains('i'));
    expect(_typed(tester), contains('o'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long press in select mode reports the whole group', (
    tester,
  ) async {
    await _pumpPage(tester);

    final Finder up = _selectKey('Q');
    await tester.ensureVisible(up);
    await tester.pumpAndSettle();
    final Rect cell = _cell(tester, up);
    final TestGesture gesture = await tester.startGesture(
      Offset(cell.center.dx, cell.top + cell.height * 0.3),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.up();
    await tester.pump();

    expect(
      tester.widget<Text>(find.byKey(const Key('key-groups-group'))).data,
      'Group roll: roll.up, roll.right, roll.down, roll.left',
    );
    expect(tester.takeException(), isNull);
  });
}
