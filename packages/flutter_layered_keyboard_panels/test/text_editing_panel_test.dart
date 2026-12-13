import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Records every system clipboard write, so a test can prove a copy.
class _MockClipboard {
  String? text;
  int setCalls = 0;

  void install(WidgetTester tester) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.getData') {
          return {'text': text};
        }
        if (call.method == 'Clipboard.setData') {
          setCalls++;
          text = (call.arguments as Map<dynamic, dynamic>)['text'] as String?;
          return null;
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<({LayeredKeyboardController keyboard, TextEditingController field})>
  pumpInput(
    WidgetTester tester, {
    required String text,
    required int selection,
  }) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final keyboard = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
    );
    final field = TextEditingController(text: text)
      ..selection = TextSelection.collapsed(offset: selection);
    addTearDown(keyboard.dispose);
    addTearDown(field.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: LayeredKeyboardInput(
          controller: keyboard,
          keyboardBuilder: (context, details) => LayeredKeyboard(
            controller: details.controller,
            theme: KeyboardThemes.materialDark,
            feedback: details.feedback,
            panels: TextEditingPanel.panels(),
          ),
          child: Scaffold(body: TextField(controller: field, autofocus: true)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (keyboard: keyboard, field: field);
  }

  Future<void> openPanel(
    WidgetTester tester,
    LayeredKeyboardController keyboard,
  ) async {
    keyboard.panels.open(KeyboardPanelIds.textEditing);
    await tester.pumpAndSettle();
    expect(find.byType(TextEditingPanel), findsOneWidget);
  }

  /// Taps the panel key announced as [label].
  Future<void> tapKeyLabel(WidgetTester tester, String label) async {
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.button == true &&
            widget.properties.label == label,
      ),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
  }

  /// Whether the panel key announced as [label] is enabled.
  bool? keyEnabled(WidgetTester tester, String label) {
    return tester
        .widget<Semantics>(
          find.byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                widget.properties.button == true &&
                widget.properties.label == label,
          ),
        )
        .properties
        .enabled;
  }

  testWidgets('cursor keys move, select extends, copy and paste', (
    tester,
  ) async {
    final mock = _MockClipboard()..install(tester);
    final env = await pumpInput(tester, text: 'hello world', selection: 5);
    await openPanel(tester, env.keyboard);

    // Delete is exactly the size of Paste: same column width and the
    // same row height as Select all, Copy and Paste.
    Size capOf(String label) => tester.getSize(
      find.descendant(
        of: find.bySemanticsLabel(label),
        matching: find.byType(AnimatedContainer),
      ),
    );
    expect(
      capOf('Delete previous word').width,
      closeTo(capOf('Paste').width, 0.01),
    );
    expect(
      capOf('Delete previous word').height,
      closeTo(capOf('Paste').height, 0.01),
    );
    expect(
      capOf('Delete previous word').width,
      closeTo(capOf('Select all').width, 0.01),
    );
    expect(
      capOf('Delete previous word').height,
      closeTo(capOf('Select all').height, 0.01),
    );
    expect(
      capOf('Move to start of line').width,
      closeTo(capOf('Move to end of line').width, 0.01),
    );

    // Nothing to copy yet.
    expect(keyEnabled(tester, 'Copy'), isFalse);

    await tapKeyLabel(tester, 'Move cursor right');
    expect(env.field.selection, const TextSelection.collapsed(offset: 6));

    // Selecting mode: the arrows extend the selection from the cursor.
    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    await tapKeyLabel(tester, 'Move cursor right');
    await tapKeyLabel(tester, 'Move cursor right');
    expect(env.field.selection.baseOffset, 6);
    expect(env.field.selection.extentOffset, 8);
    expect(keyEnabled(tester, 'Copy'), isTrue);

    await tapKeyLabel(tester, 'Copy');
    expect(mock.text, 'wo');

    await tapKeyLabel(tester, 'Select all');
    expect(
      env.field.selection,
      const TextSelection(baseOffset: 0, extentOffset: 11),
    );

    mock.text = 'pasted';
    await tapKeyLabel(tester, 'Paste');
    expect(env.field.text, 'pasted');
    expect(env.field.selection, const TextSelection.collapsed(offset: 6));

    // Leaving selecting mode, the same keys move the cursor again.
    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    await tapKeyLabel(tester, 'Move to start of line');
    expect(env.field.selection, const TextSelection.collapsed(offset: 0));
    await tapKeyLabel(tester, 'Move to end of line');
    expect(env.field.selection.extentOffset, 6);
    expect(env.field.selection.isCollapsed, isTrue);

    // Back closes the panel, the keyboard stays.
    await tapKeyLabel(tester, 'Back');
    expect(find.byType(TextEditingPanel), findsNothing);
    expect(find.byType(LayeredKeyboard), findsOneWidget);
    expect(env.keyboard.panels.topPanelId, isNull);
  });

  testWidgets('delete word removes the word before the cursor', (tester) async {
    _MockClipboard().install(tester);
    final env = await pumpInput(tester, text: 'hello world', selection: 11);
    await openPanel(tester, env.keyboard);

    await tapKeyLabel(tester, 'Delete previous word');
    expect(env.field.text, 'hello');
    expect(env.field.selection, const TextSelection.collapsed(offset: 5));
  });

  testWidgets('the panel is not built in by default', (tester) async {
    _MockClipboard().install(tester);
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final keyboard = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
    );
    addTearDown(keyboard.dispose);
    final events = <LayeredKeyboardEvent>[];
    keyboard.addKeyEventListener(events.add);

    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.bottomCenter,
          child: LayeredKeyboard(controller: keyboard),
        ),
      ),
    );
    await tester.pumpAndSettle();

    keyboard.panels.open(KeyboardPanelIds.textEditing);
    await tester.pumpAndSettle();
    expect(find.byType(TextEditingPanel), findsNothing);

    // Registered by the app, a cursor key is an ordinary key event.
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.bottomCenter,
          child: LayeredKeyboard(
            controller: keyboard,
            panels: TextEditingPanel.panels(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    keyboard.panels.open(KeyboardPanelIds.textEditing);
    await tester.pumpAndSettle();
    expect(find.byType(TextEditingPanel), findsOneWidget);

    events.clear();
    await tapKeyLabel(tester, 'Move cursor left');
    expect(
      events.any(
        (event) =>
            event.effectiveAction == const KeyboardAction.arrowLeft() &&
            event.type == LayeredKeyboardEventType.keyTap,
      ),
      isTrue,
    );
  });
}
