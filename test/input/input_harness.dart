import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Records what the platform's text input is told, as short strings.
List<String> recordPlatformTextInput(WidgetTester tester) {
  final log = <String>[];
  String typeOf(Object? configuration) =>
      ((configuration! as Map)['inputType'] as Map)['name']
          .toString()
          .split('.')
          .last;
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.textInput,
    (call) async {
      if (call.method == 'TextInput.setClient') {
        log.add('client:${typeOf((call.arguments as List)[1])}');
      } else {
        log.add(call.method.split('.').last);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.textInput,
      null,
    ),
  );
  return log;
}

Widget inputApp({
  required Widget body,
  bool enabled = true,
  ValueChanged<bool>? onEnabledChanged,
  LayeredKeyboardKeyHandler? onKey,
  TextInputHandler? textInputHandler,
  SuggestionProvider? suggestionProvider,
  KeyboardFeedback feedback = const KeyboardHapticFeedback(),
  GlobalKey<NavigatorState>? navigatorKey,
}) {
  return MaterialApp(
    navigatorKey: navigatorKey,
    builder: (context, child) => LayeredKeyboardInput(
      enabled: enabled,
      onEnabledChanged: onEnabledChanged,
      onKey: onKey,
      textInputHandler: textInputHandler,
      suggestionProvider: suggestionProvider,
      feedback: feedback,
      child: child!,
    ),
    home: Scaffold(body: body),
  );
}

Finder get keyboard => find.byType(LayeredKeyboard);

Finder keyWhere(bool Function(KeyBinding key) test) => find.byWidgetPredicate(
  (widget) => widget is LayeredKeyboardKey && test(widget.definition),
);

Finder charKey(String value) => keyWhere(
  (key) => switch (key.action) {
    CharacterAction(value: final v) => v == value,
    _ => false,
  },
);

Finder actionKey<T extends KeyboardAction>() =>
    keyWhere((key) => key.action is T);

Future<void> focusField(WidgetTester tester, [Finder? field]) async {
  await tester.tap(field ?? find.byType(TextField));
  await tester.pumpAndSettle();
}

Future<void> press(WidgetTester tester, Finder key) async {
  await tester.tap(key);
  await tester.pumpAndSettle();
}

KeyboardKeymap shownKeymap(WidgetTester tester) =>
    tester.widget<LayeredKeyboard>(keyboard).controller.keymap;
