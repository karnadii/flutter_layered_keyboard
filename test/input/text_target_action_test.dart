import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an action inside a batch sees the text typed before it', () {
    final controller = TextEditingController();
    final seen = <String>[];
    final target = TextEditingControllerTarget(
      controller,
      onAction: (_) => seen.add(controller.text),
    );
    addTearDown(() {
      target.dispose();
      controller.dispose();
    });

    target.batch(() {
      target.commitText('hi');
      target.performAction(TextInputAction.send);
      target.commitText('!');
    });

    expect(seen, ['hi']);
    expect(controller.text, 'hi!');
  });
}
