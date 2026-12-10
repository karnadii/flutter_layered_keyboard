import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/letters_keymap.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the edit menu cuts, copies and pastes', (tester) async {
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String;
        }
        return call.method == 'Clipboard.getData' ? {'text': clipboard} : null;
      },
    );
    final text = TextEditingController(text: 'hello world')
      ..selection = const TextSelection(baseOffset: 0, extentOffset: 6);
    final target = TextEditingControllerTarget(text);
    final controller = LayeredKeyboardController(
      keymap: lettersKeymap(),
      onKeyEvent: (event) => handleClipboardAction(event, target),
    );
    addTearDown(text.dispose);
    addTearDown(target.dispose);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.bottomCenter,
          child: LayeredKeyboard(controller: controller),
        ),
      ),
    );

    /// Flicks from the menu toward [direction].
    Future<void> flick(Offset direction) async {
      final gesture = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel('Edit menu')),
      );
      await tester.pump();
      for (var step = 0; step < 6; step++) {
        await gesture.moveBy(direction * 14);
        await tester.pump();
      }
      await gesture.up();
      await tester.pumpAndSettle();
    }

    // Copy is straight up, cut to its left and paste to its right.
    await flick(const Offset(0, -1));
    expect(clipboard, 'hello ');
    expect(text.text, 'hello world');

    await flick(const Offset(-0.7, -0.7));
    expect(text.text, 'world');

    text.selection = const TextSelection.collapsed(offset: 5);
    await flick(const Offset(0.7, -0.7));
    expect(text.text, 'worldhello ');
  });

  test('the menu keeps clear of the stick', () {
    for (final stick in [null, ...PointingStickPlacement.values]) {
      final keymap = lettersKeymap(stick: stick);
      expect(
        keymap.sensors.containsKey(editMenuId),
        stick != PointingStickPlacement.gv,
      );
      expect(
        keymap.sensors.containsKey(UsEnKeymap.pointingStickId),
        stick != null,
      );
    }
  });
}
