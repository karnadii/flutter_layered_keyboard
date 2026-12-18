import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a locale change rebuilds the stick key in the new language', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.localesTestValue = const [Locale('ko')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Typing'));
    await tester.pumpAndSettle();

    final ownKey = find.text('Own key').first;
    await tester.ensureVisible(ownKey);
    await tester.pumpAndSettle();
    await tester.tap(ownKey);
    await tester.pumpAndSettle();

    Keymap keymap() => tester
        .widget<LayeredKeyboard>(find.byType(LayeredKeyboard))
        .controller
        .keymap;
    bool types(String character) => keymap()
        .layer(keymap().defaultLayerName)!
        .bindings
        .values
        .any(
          (binding) =>
              binding.action is CharacterAction &&
              (binding.action as CharacterAction).character == character,
        );

    expect(types('ㅎ'), isTrue, reason: 'Korean from the locale');
    expect(types('ل'), isFalse);

    tester.platformDispatcher.localesTestValue = const [Locale('ar')];
    await tester.pumpAndSettle();

    expect(types('ㅎ'), isFalse, reason: 'Arabic after the live change');
    expect(types('ل'), isTrue);
  });
}
