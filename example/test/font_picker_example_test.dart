import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';
import 'package:flutter_layered_keyboard_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('picking Roboto Mono letters the keys with it', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Typing'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(KeyboardIcons.gridView));
    await tester.pumpAndSettle();
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1200);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(PageView),
        matching: find.text('Appearance'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Fonts'));
    await tester.pumpAndSettle();
    // Roboto Mono is alone on the second page.
    await tester.drag(find.byType(PageView), const Offset(-320, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('font-option-Roboto Mono')));
    await tester.pumpAndSettle();

    // Back to the keys.
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.button == true &&
            widget.properties.label == 'Close appearance',
      ),
    );
    await tester.pumpAndSettle();

    // The empty field auto-capitalizes, so the key reads Q.
    final q = tester.widget<Text>(find.text('Q').first);
    expect(q.style?.fontFamily, 'Roboto Mono');
  });

  testWidgets('picking an icon pack resolves glyphs and keeps the panel', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Typing'));
    await tester.pumpAndSettle();

    expect(find.byIcon(KeyboardIcons.backspace), findsOneWidget);

    await tester.tap(find.byIcon(KeyboardIcons.gridView));
    await tester.pumpAndSettle();
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1200);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(PageView),
        matching: find.text('Appearance'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Icons'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Outlined'));
    await tester.pumpAndSettle();

    // The pack resolves at render time, so nothing swaps the keymap
    // out from under the panel.
    expect(find.byType(AppearancePanel), findsOneWidget);

    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.button == true &&
            widget.properties.label == 'Close appearance',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Symbols.backspace), findsOneWidget);
    expect(find.byIcon(KeyboardIcons.backspace), findsNothing);
  });

  testWidgets('the language starts from the system locale', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.localesTestValue = const [Locale('es')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Typing'));
    await tester.pumpAndSettle();

    // Spanish from the locale, without opening the picker. The empty
    // field auto-capitalizes, so the key reads Ñ.
    expect(find.text('Ñ'), findsWidgets);
  });

  testWidgets('Arabic from the system locale makes the field right-to-left', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.localesTestValue = const [Locale('ar')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Typing'));
    await tester.pumpAndSettle();

    // Arabic from the locale: the spacebar names it, and the field
    // itself follows the language's direction.
    expect(find.text('العربية'), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.textDirection, TextDirection.rtl);
  });

  testWidgets('Korean from the system locale composes Hangul syllables', (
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

    expect(find.text('한국어'), findsOneWidget);
    await tester.tap(find.text('ㅎ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ㅏ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ㄴ'));
    await tester.pumpAndSettle();

    final editable = tester.widget<EditableText>(find.byType(EditableText));
    expect(editable.controller.text, '한');
  });

  testWidgets('long-pressing the spacebar switches the letters language', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Typing'));
    await tester.pumpAndSettle();

    await tester.longPress(find.text('English (US)'));
    await tester.pumpAndSettle();
    expect(find.byType(LanguagePanel), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Español'),
      100,
      scrollable: find.descendant(
        of: find.byType(LanguagePanel),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.text('Español'));
    await tester.pumpAndSettle();

    // Spanish lays out its own ñ; the US layout has no ñ key. The
    // spacebar names the language it now belongs to.
    expect(find.byType(LanguagePanel), findsNothing);
    expect(find.text('ñ'), findsWidgets);
    expect(find.text('Español'), findsOneWidget);

    // And the keyboard's own words follow the language.
    await tester.tap(find.byIcon(KeyboardIcons.gridView));
    await tester.pumpAndSettle();
    expect(find.text('Portapapeles'), findsOneWidget);
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.text('Apariencia'), findsOneWidget);
  });

  testWidgets('follow system returns the letters to the device language', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Typing'));
    await tester.pumpAndSettle();

    await tester.longPress(find.text('English (US)'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Español'),
      100,
      scrollable: find.descendant(
        of: find.byType(LanguagePanel),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.text('Español'));
    await tester.pumpAndSettle();
    expect(find.text('Español'), findsOneWidget);

    await tester.longPress(find.text('Español'));
    await tester.pumpAndSettle();
    expect(find.byType(LanguagePanel), findsOneWidget);
    // The picker speaks the selected language's words.
    await tester.tap(find.text('Seguir el sistema'));
    await tester.pumpAndSettle();

    // The test's device locale is English, so following it brings back
    // the US layout and its name on the spacebar.
    expect(find.text('English (US)'), findsOneWidget);
  });
}
