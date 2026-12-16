import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/lock_lights.dart';
import 'package:flutter_layered_keyboard_example/tester/keyboard_tester_page.dart';
import 'package:flutter_layered_keyboard_example/tester/tester_layouts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pumpTester(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1400, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: KeyboardTesterPage())),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(
  WidgetTester tester,
  LogicalKeyboardKey logical,
  PhysicalKeyboardKey physical, {
  String? platform,
}) async {
  await tester.sendKeyDownEvent(
    logical,
    physicalKey: physical,
    platform: platform,
  );
  await tester.pump();
  await tester.sendKeyUpEvent(
    logical,
    physicalKey: physical,
    platform: platform,
  );
  await tester.pump();
}

void main() {
  test('the boards import with every physical key paired', () {
    expect(ansiTesterLayout.keyCount, 104);
    expect(ansiTesterLayout.unmapped, isEmpty);
    expect(isoTesterLayout.keyCount, 105);
    expect(isoTesterLayout.unmapped, isEmpty);
    expect(
      isoTesterLayout.slotFor.keys,
      contains(PhysicalKeyboardKey.intlBackslash),
    );
  });

  testWidgets('a pressed key is tested, logged and decoded', (tester) async {
    await _pumpTester(tester);
    expect(find.text('0 / 104'), findsOneWidget);

    await tester.sendKeyDownEvent(
      LogicalKeyboardKey.keyA,
      physicalKey: PhysicalKeyboardKey.keyA,
    );
    await tester.pump();
    expect(find.text('Held now'), findsOneWidget);
    expect(find.text('Key A'), findsOneWidget);
    expect(find.text('0x00070004'), findsOneWidget);

    await tester.sendKeyUpEvent(
      LogicalKeyboardKey.keyA,
      physicalKey: PhysicalKeyboardKey.keyA,
    );
    await tester.pump();
    expect(find.text('1 / 104'), findsOneWidget);
    expect(find.textContaining('DOWN   Key A'), findsOneWidget);
    expect(find.textContaining('UP     Key A'), findsOneWidget);

    // The board highlights the key the layout maps A to.
    final slot = ansiTesterLayout.slotFor[PhysicalKeyboardKey.keyA];
    expect(slot, isNotNull);
    final view = tester.widget<KeymapView>(find.byType(KeymapView));
    expect(view.marks?[slot!]?.kind, KeyMarkKind.success);
  });

  testWidgets('left and right modifiers are separate keys', (tester) async {
    await _pumpTester(tester);
    await _tap(
      tester,
      LogicalKeyboardKey.shiftLeft,
      PhysicalKeyboardKey.shiftLeft,
    );
    await _tap(
      tester,
      LogicalKeyboardKey.shiftRight,
      PhysicalKeyboardKey.shiftRight,
    );
    expect(find.text('2 / 104'), findsOneWidget);
  });

  testWidgets('a key pressed again too soon is chatter', (tester) async {
    await _pumpTester(tester);
    // Simulated events share one timestamp, so the second press lands
    // within any threshold of the first release.
    await _tap(tester, LogicalKeyboardKey.keyE, PhysicalKeyboardKey.keyE);
    await _tap(tester, LogicalKeyboardKey.keyE, PhysicalKeyboardKey.keyE);
    expect(find.textContaining('CHATTER'), findsOneWidget);
  });

  testWidgets('a key the board lacks is listed apart', (tester) async {
    await _pumpTester(tester);
    await _tap(
      tester,
      LogicalKeyboardKey.audioVolumeUp,
      PhysicalKeyboardKey.audioVolumeUp,
    );
    expect(find.text('Not on this board:'), findsOneWidget);
    expect(find.text('0 / 104'), findsOneWidget);
  });

  testWidgets('the off-board list follows the chosen board', (tester) async {
    await _pumpTester(tester);
    // The ISO board has the key the ANSI board lacks. No Android key code
    // exists for it, so the event is simulated as macOS sends it.
    await _tap(
      tester,
      LogicalKeyboardKey.intlBackslash,
      PhysicalKeyboardKey.intlBackslash,
      platform: 'macos',
    );
    expect(find.text('Not on this board:'), findsOneWidget);

    await tester.tap(find.text('ISO'));
    await tester.pumpAndSettle();
    expect(find.text('Not on this board:'), findsNothing);
  });

  testWidgets('ISO and reset', (tester) async {
    await _pumpTester(tester);
    await _tap(tester, LogicalKeyboardKey.keyQ, PhysicalKeyboardKey.keyQ);
    await tester.tap(find.text('ISO'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 105'), findsOneWidget);
    expect(find.byType(KeymapView), findsOneWidget);

    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(find.text('0 / 105'), findsOneWidget);
    expect(find.text('No key events yet'), findsOneWidget);
  });

  testWidgets('the tester fits a 360 px phone in light and dark', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: const Scaffold(body: KeyboardTesterPage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$brightness');
    }
  });

  testWidgets('keys do not reach the rest of the app', (tester) async {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var activated = 0;
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              TextButton(
                focusNode: focus,
                onPressed: () => activated++,
                child: const Text('Elsewhere'),
              ),
              const Expanded(child: KeyboardTesterPage()),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    focus.requestFocus();
    await tester.pump();

    await _tap(tester, LogicalKeyboardKey.space, PhysicalKeyboardKey.space);
    await _tap(tester, LogicalKeyboardKey.enter, PhysicalKeyboardKey.enter);
    await _tap(
      tester,
      LogicalKeyboardKey.arrowDown,
      PhysicalKeyboardKey.arrowDown,
    );
    expect(activated, 0);
    expect(focus.hasFocus, isFalse);
    expect(find.text('3 / 104'), findsOneWidget);
  });

  testWidgets('the lock lights follow the system lock state', (tester) async {
    await _pumpTester(tester);
    LockLight light(String label) => tester
        .widgetList<LockLight>(find.byType(LockLight))
        .firstWhere((light) => light.label == label);

    expect(light('Caps').isOn, isFalse);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.capsLock);
    await tester.pump();
    expect(light('Caps').isOn, isTrue);

    await tester.sendKeyUpEvent(LogicalKeyboardKey.capsLock);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.capsLock);
    await tester.pump();
    expect(light('Caps').isOn, isFalse);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.capsLock);
    await tester.pump();

    // The UI says where a platform reports no lock.
    expect(
      find.textContaining('lock modes the system reports'),
      findsOneWidget,
    );
  });

  testWidgets('a key event does not rebuild the board', (tester) async {
    await _pumpTester(tester);
    final before = tester.widget<KeymapView>(find.byType(KeymapView));
    await _tap(tester, LogicalKeyboardKey.keyA, PhysicalKeyboardKey.keyA);
    final after = tester.widget<KeymapView>(find.byType(KeymapView));
    expect(identical(before, after), isTrue);
  });
}
