import 'package:flutter_layered_keyboard_example/devices_example.dart';
import 'package:flutter_layered_keyboard_example/gamepad_example.dart';
import 'package:flutter_layered_keyboard_example/host_typing_example.dart';
import 'package:flutter_layered_keyboard_example/keypad_example.dart';
import 'package:flutter_layered_keyboard_example/knobs_example.dart';
import 'package:flutter_layered_keyboard_example/pointing_stick_example.dart';
import 'package:flutter_layered_keyboard_example/radial_menu_example.dart';
import 'package:flutter_layered_keyboard_example/touchpad_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The width of the events/actions card holding [hint], when it exists.
double cardWidth(WidgetTester tester, Finder hint) {
  final card = find.ancestor(of: hint, matching: find.byType(Container)).first;
  return tester.getSize(card).width;
}

void main() {
  // Every page with an events/actions log: the card must span the page's
  // content width (800 minus its 16dp padding each side) even while empty,
  // when its hint text alone would shrink-wrap it to the text width.
  final cases = <(String, Widget, String)>[
    (
      'Knob and slider',
      const KnobAndSliderExample(),
      'No events yet — turn a knob.',
    ),
    ('Devices', const DevicesExample(), 'No events yet — press a key.'),
    (
      'PC typing',
      const HostTypingExample(),
      'No keys yet — type on the keyboard.',
    ),
    (
      'Radial menu',
      const RadialMenuExample(),
      'No actions yet — flick the menu button.',
    ),
    (
      'Pointing stick',
      const PointingStickExample(),
      'No events yet — push the stick.',
    ),
    ('Touchpad', const TouchpadExample(), 'No events yet — touch the pad.'),
    ('Phone keypad', const PhoneKeypadExample(), 'No keys yet — tap the pad.'),
  ];

  for (final (name, page, hintText) in cases) {
    testWidgets('$name events card is full width while empty', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: page)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final hint = find.text(hintText);
      expect(hint, findsOneWidget, reason: 'empty card shows its hint');
      expect(cardWidth(tester, hint), 800 - 32);
    });
  }

  testWidgets('Gamepad events card is full width while empty', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: GamepadExample())),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final card = find.byKey(const Key('gamepad-events'));
    expect(card, findsOneWidget);
    expect(tester.getSize(card).width, 800 - 32);
  });
}
