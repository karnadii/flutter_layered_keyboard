import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Records every system clipboard call, so tests can prove nothing reads
/// the clipboard except paste and the panel's Add.
class _MockClipboard {
  String? text;
  int getCalls = 0;
  int setCalls = 0;
  bool failGet = false;
  bool failSet = false;

  /// When set, a get waits for it, so a test can move away mid-read.
  Completer<void>? getGate;

  void install(WidgetTester tester) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.getData') {
          getCalls++;
          if (failGet) {
            throw PlatformException(code: 'unavailable');
          }
          await getGate?.future;
          return {'text': text};
        }
        if (call.method == 'Clipboard.setData') {
          setCalls++;
          if (failSet) {
            throw PlatformException(code: 'unavailable');
          }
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

/// A keyboard with character keys and labelled clipboard keys.
KeyboardKeymap _clipKeymap() => KeyboardKeymap(
  name: 'clip-test',
  defaultLayerName: 'default',
  layers: {
    'default': KeyboardLayer.rows('default', [
      [KeyBinding.char('a'), KeyBinding.char('b'), KeyBinding.char('x')],
      [
        const KeyBinding(action: KeyboardAction.cut(), label: 'Cut'),
        const KeyBinding(action: KeyboardAction.copy(), label: 'Copy'),
        const KeyBinding(action: KeyboardAction.paste(), label: 'Paste'),
      ],
    ]),
  },
);

/// A keyboard with a multi-tap key and a paste key.
KeyboardKeymap _multiTapKeymap() => KeyboardKeymap(
  name: 'clip-multitap',
  defaultLayerName: 'default',
  layers: {
    'default': KeyboardLayer.rows('default', [
      [
        const KeyBinding(
          action: KeyboardAction.multiTap(['a', 'b', '2']),
          label: 'm2',
        ),
        const KeyBinding(action: KeyboardAction.paste(), label: 'Paste'),
        KeyBinding.char('x'),
      ],
    ]),
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the actions are labelled and have icons', () {
    expect(const KeyboardAction.cut().defaultLabel, 'Cut');
    expect(const KeyboardAction.copy().defaultLabel, 'Copy');
    expect(const KeyboardAction.paste().defaultLabel, 'Paste');
    expect(const KeyboardAction.cut().defaultSemanticLabel, 'Cut');
    expect(const KeyboardAction.copy().defaultSemanticLabel, 'Copy');
    expect(const KeyboardAction.paste().defaultSemanticLabel, 'Paste');
    // Checked against Material Symbols Rounded.
    expect(KeyboardIcons.contentCut, Symbols.content_cut_rounded);
    expect(KeyboardIcons.contentCopy, Symbols.content_copy_rounded);
    expect(KeyboardIcons.contentPaste, Symbols.content_paste_rounded);
    expect(KeyboardIcons.pushPin, Symbols.push_pin_rounded);
  });

  group('in a controller field', () {
    Future<
      ({
        LayeredKeyboardController keyboard,
        TextEditingController field,
        TextInputHandler handler,
      })
    >
    pumpControllerField(
      WidgetTester tester, {
      ClipboardPanelController? clipboard,
      required void Function(LayeredKeyboardEvent event) onKey,
      KeyboardKeymap? keymap,
    }) async {
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final field = TextEditingController();
      final handler = TextInputHandler(clipboard: clipboard);
      final keyboard = LayeredKeyboardController(
        keymap: keymap ?? _clipKeymap(),
        onKeyEvent: onKey,
      );
      addTearDown(field.dispose);
      addTearDown(handler.dispose);
      addTearDown(keyboard.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.bottomCenter,
            child: LayeredKeyboard(controller: keyboard),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return (keyboard: keyboard, field: field, handler: handler);
    }

    testWidgets('copy and cut set the system clipboard and keep entries', (
      tester,
    ) async {
      final mock = _MockClipboard()..install(tester);
      final clipboard = ClipboardPanelController();
      addTearDown(clipboard.dispose);
      late TextInputHandler handler;
      late TextEditingController field;
      final env = await pumpControllerField(
        tester,
        clipboard: clipboard,
        onKey: (event) => handler.applyEventToController(field, event),
      );
      handler = env.handler;
      field = env.field;

      field.text = 'hello world';
      field.selection = const TextSelection(baseOffset: 6, extentOffset: 11);

      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(mock.setCalls, 1);
      expect(mock.text, 'world');
      expect(mock.getCalls, 0, reason: 'copy never reads the clipboard');
      expect(field.text, 'hello world');
      expect([for (final e in clipboard.entries) e.text], ['world']);

      await tester.tap(find.text('Cut'));
      await tester.pumpAndSettle();
      expect(mock.text, 'world');
      expect(field.text, 'hello ');
      expect(field.selection, const TextSelection.collapsed(offset: 6));
      // The same text again is kept once, at the top.
      expect([for (final e in clipboard.entries) e.text], ['world']);
    });

    testWidgets('cut and copy do nothing without a selection', (tester) async {
      final mock = _MockClipboard()..install(tester);
      final clipboard = ClipboardPanelController();
      addTearDown(clipboard.dispose);
      late TextInputHandler handler;
      late TextEditingController field;
      final env = await pumpControllerField(
        tester,
        clipboard: clipboard,
        onKey: (event) => handler.applyEventToController(field, event),
      );
      handler = env.handler;
      field = env.field;

      field.text = 'abc';
      field.selection = const TextSelection.collapsed(offset: 1);

      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cut'));
      await tester.pumpAndSettle();

      expect(mock.setCalls, 0);
      expect(field.text, 'abc');
      expect(clipboard.entries, isEmpty);
    });

    testWidgets('paste inserts the system clipboard text', (tester) async {
      final mock = _MockClipboard()
        ..text = 'pasted'
        ..install(tester);
      late TextInputHandler handler;
      late TextEditingController field;
      final env = await pumpControllerField(
        tester,
        onKey: (event) => handler.applyEventToController(field, event),
      );
      handler = env.handler;
      field = env.field;

      field.text = 'ab';
      field.selection = const TextSelection.collapsed(offset: 1);

      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();

      expect(mock.getCalls, 1);
      expect(field.text, 'apastedb');
      expect(field.selection.baseOffset, 7);
    });

    testWidgets('paste applies to a TextTarget', (tester) async {
      final mock = _MockClipboard()
        ..text = 'into target'
        ..install(tester);
      final clipboard = ClipboardPanelController();
      addTearDown(clipboard.dispose);
      final field = TextEditingController(text: 'ab');
      final target = TextEditingControllerTarget(field);
      final handler = TextInputHandler(clipboard: clipboard);
      final keyboard = LayeredKeyboardController(
        keymap: _clipKeymap(),
        onKeyEvent: (event) => handler.applyEventToTarget(target, event),
      );
      addTearDown(field.dispose);
      addTearDown(target.dispose);
      addTearDown(handler.dispose);
      addTearDown(keyboard.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.bottomCenter,
            child: LayeredKeyboard(controller: keyboard),
          ),
        ),
      );
      await tester.pumpAndSettle();
      field.selection = const TextSelection(baseOffset: 0, extentOffset: 2);

      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(mock.text, 'ab');
      expect([for (final e in clipboard.entries) e.text], ['ab']);

      // Another app puts new text on the system clipboard.
      mock.text = 'into target';
      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      // A selection is replaced by the pasted text.
      expect(field.text, 'into target');

      field.selection = TextSelection(
        baseOffset: 0,
        extentOffset: field.text.length,
      );
      await tester.pump();
      await tester.tap(find.text('Cut'));
      await tester.pumpAndSettle();
      expect(field.text, '');
    });

    testWidgets(
      'a pending multi-tap letter settles before paste in a controller field',
      (tester) async {
        _MockClipboard()
          ..text = 'X'
          ..install(tester);
        late TextInputHandler handler;
        late TextEditingController field;
        final env = await pumpControllerField(
          tester,
          keymap: _multiTapKeymap(),
          onKey: (event) => handler.applyEventToController(field, event),
        );
        handler = env.handler;
        field = env.field;

        await tester.tap(find.text('m2'));
        await tester.pumpAndSettle();
        expect(field.text, 'a');

        await tester.tap(find.text('Paste'));
        await tester.pumpAndSettle();
        expect(field.text, 'aX');
      },
    );

    testWidgets('a failed platform call does not break typing', (tester) async {
      _MockClipboard()
        ..failSet = true
        ..failGet = true
        ..install(tester);
      late TextInputHandler handler;
      late TextEditingController field;
      final env = await pumpControllerField(
        tester,
        onKey: (event) => handler.applyEventToController(field, event),
      );
      handler = env.handler;
      field = env.field;

      field.text = 'abc';
      field.selection = const TextSelection(baseOffset: 0, extentOffset: 3);

      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      expect(field.text, 'abc');

      await tester.tap(find.text('x'));
      await tester.pumpAndSettle();
      expect(field.text, 'x');
    });

    testWidgets('while private, copy still sets but keeps nothing', (
      tester,
    ) async {
      final mock = _MockClipboard()..install(tester);
      final clipboard = ClipboardPanelController();
      addTearDown(clipboard.dispose);
      late TextInputHandler handler;
      late TextEditingController field;
      late LayeredKeyboardController keyboard;
      final env = await pumpControllerField(
        tester,
        clipboard: clipboard,
        onKey: (event) => handler.applyAndCapitalize(field, keyboard, event),
      );
      handler = env.handler;
      field = env.field;
      keyboard = env.keyboard;

      field.text = 'secret';
      field.selection = const TextSelection(baseOffset: 0, extentOffset: 6);
      keyboard.isPrivateModeOn = true;

      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(mock.text, 'secret');
      expect(clipboard.entries, isEmpty);

      // The control case: private off, the copy is kept.
      keyboard.isPrivateModeOn = false;
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect([for (final e in clipboard.entries) e.text], ['secret']);
    });

    testWidgets('while keeping is off, copy still sets but keeps nothing', (
      tester,
    ) async {
      final mock = _MockClipboard()..install(tester);
      final clipboard = ClipboardPanelController()..isEnabled = false;
      addTearDown(clipboard.dispose);
      late TextInputHandler handler;
      late TextEditingController field;
      late LayeredKeyboardController keyboard;
      final env = await pumpControllerField(
        tester,
        clipboard: clipboard,
        onKey: (event) => handler.applyAndCapitalize(field, keyboard, event),
      );
      handler = env.handler;
      field = env.field;
      keyboard = env.keyboard;

      field.text = 'secret';
      field.selection = const TextSelection(baseOffset: 0, extentOffset: 6);

      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(mock.text, 'secret');
      expect(clipboard.entries, isEmpty);

      // The control case: keeping on, the copy is kept.
      clipboard.isEnabled = true;
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect([for (final e in clipboard.entries) e.text], ['secret']);
    });
  });

  group('in an input field', () {
    Future<
      ({
        LayeredKeyboardController keyboard,
        ClipboardPanelController clipboard,
        TextEditingController field,
      })
    >
    pumpInput(
      WidgetTester tester, {
      required TextEditingController field,
      ClipboardPanelController? clipboard,
      KeyboardKeymap? keymap,
      Widget? fieldWidget,
      Map<String, KeyboardPanel> panels = const {},
    }) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final keyboard = LayeredKeyboardController(
        keymap: keymap ?? _clipKeymap(),
      );
      final clip = clipboard ?? ClipboardPanelController();
      addTearDown(keyboard.dispose);
      addTearDown(clip.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: LayeredKeyboardInput(
            controller: keyboard,
            clipboard: clipboard ?? clip,
            resolveKeymap: (_) => keymap ?? _clipKeymap(),
            keyboardBuilder: (context, details) => LayeredKeyboard(
              controller: details.controller,
              theme: KeyboardThemes.materialDark,
              feedback: details.feedback,
              panels: panels,
            ),
            child: Scaffold(body: fieldWidget ?? TextField(controller: field)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return (keyboard: keyboard, clipboard: clip, field: field);
    }

    testWidgets('cut, copy and paste go through the field', (tester) async {
      final mock = _MockClipboard()..install(tester);
      final field = TextEditingController(text: 'hello world');
      addTearDown(field.dispose);
      field.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
      final env = await pumpInput(
        tester,
        field: field,
        fieldWidget: TextField(controller: field, autofocus: true),
      );

      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(mock.text, 'hello');
      expect(mock.getCalls, 0);
      expect([for (final e in env.clipboard.entries) e.text], ['hello']);

      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      // The selection is replaced by the same text.
      expect(field.text, 'hello world');

      field.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
      await tester.pump();
      await tester.tap(find.text('Cut'));
      await tester.pumpAndSettle();
      expect(field.text, ' world');
    });

    testWidgets('paste runs the field formatters', (tester) async {
      _MockClipboard()
        ..text = 'a1b2'
        ..install(tester);
      final field = TextEditingController();
      addTearDown(field.dispose);
      await pumpInput(
        tester,
        field: field,
        fieldWidget: TextField(
          controller: field,
          autofocus: true,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9]')),
          ],
        ),
      );

      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      expect(field.text, '12');
    });

    testWidgets('paste in an obscured field works, copy and cut do not', (
      tester,
    ) async {
      final mock = _MockClipboard()
        ..text = 's3cret2'
        ..install(tester);
      final field = TextEditingController(text: 'password');
      addTearDown(field.dispose);
      field.selection = const TextSelection(baseOffset: 0, extentOffset: 8);
      final env = await pumpInput(
        tester,
        field: field,
        fieldWidget: TextField(
          controller: field,
          autofocus: true,
          obscureText: true,
        ),
      );

      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cut'));
      await tester.pumpAndSettle();
      expect(mock.setCalls, 0);
      expect(field.text, 'password');
      expect(env.clipboard.entries, isEmpty);

      field.selection = const TextSelection.collapsed(offset: 8);
      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      expect(field.text, 'passwords3cret2');
    });

    testWidgets('a shown password still refuses copy and cut', (tester) async {
      final mock = _MockClipboard()..install(tester);
      final field = TextEditingController(text: 'password');
      addTearDown(field.dispose);
      var obscure = true;
      late StateSetter update;
      final keyboard = LayeredKeyboardController(keymap: _clipKeymap());
      final clipboard = ClipboardPanelController();
      addTearDown(keyboard.dispose);
      addTearDown(clipboard.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: LayeredKeyboardInput(
            controller: keyboard,
            clipboard: clipboard,
            resolveKeymap: (_) => _clipKeymap(),
            keyboardBuilder: (context, details) => LayeredKeyboard(
              controller: details.controller,
              theme: KeyboardThemes.materialDark,
              feedback: details.feedback,
            ),
            child: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) {
                  update = setState;
                  return TextField(
                    controller: field,
                    autofocus: true,
                    obscureText: obscure,
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      field.selection = const TextSelection(baseOffset: 0, extentOffset: 8);

      update(() => obscure = false);
      await tester.pumpAndSettle();
      expect(keyboard.isPrivate, isTrue);

      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cut'));
      await tester.pumpAndSettle();
      expect(mock.setCalls, 0);
      expect(field.text, 'password');
      expect(clipboard.entries, isEmpty);
    });

    testWidgets('a pending multi-tap letter settles before paste', (
      tester,
    ) async {
      _MockClipboard()
        ..text = 'X'
        ..install(tester);
      final field = TextEditingController();
      addTearDown(field.dispose);
      await pumpInput(
        tester,
        field: field,
        keymap: _multiTapKeymap(),
        fieldWidget: TextField(controller: field, autofocus: true),
      );

      await tester.tap(find.text('m2'));
      await tester.pumpAndSettle();
      expect(field.text, 'a');

      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      expect(field.text, 'aX');
    });

    testWidgets('paste that finishes after moving fields lands nowhere', (
      tester,
    ) async {
      final mock = _MockClipboard()
        ..text = 'late'
        ..getGate = Completer<void>()
        ..install(tester);
      final first = TextEditingController(text: 'one');
      final second = TextEditingController(text: 'two');
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      await pumpInput(
        tester,
        field: first,
        fieldWidget: Column(
          children: [
            TextField(controller: first, autofocus: true),
            TextField(controller: second),
          ],
        ),
      );

      await tester.tap(find.text('Paste'));
      await tester.pump();
      expect(mock.getCalls, 1);

      // Move to the other field while the read is still running.
      await tester.tap(find.byType(TextField).last);
      await tester.pumpAndSettle();

      mock.getGate!.complete();
      await tester.pumpAndSettle();

      expect(first.text, 'one');
      expect(second.text, 'two');
    });

    testWidgets('paste that finishes after the field goes away is dropped', (
      tester,
    ) async {
      final mock = _MockClipboard()
        ..text = 'late'
        ..getGate = Completer<void>()
        ..install(tester);
      final field = TextEditingController(text: 'keep');
      addTearDown(field.dispose);
      await pumpInput(
        tester,
        field: field,
        fieldWidget: TextField(controller: field, autofocus: true),
      );

      await tester.tap(find.text('Paste'));
      await tester.pump();

      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pumpAndSettle();

      mock.getGate!.complete();
      await tester.pumpAndSettle();

      expect(field.text, 'keep');
      expect(tester.takeException(), isNull);
    });

    testWidgets('private typing sets the clipboard but keeps nothing', (
      tester,
    ) async {
      final mock = _MockClipboard()..install(tester);
      final field = TextEditingController(text: 'hello');
      addTearDown(field.dispose);
      field.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
      final env = await pumpInput(
        tester,
        field: field,
        fieldWidget: TextField(controller: field, autofocus: true),
      );

      env.keyboard.isPrivateModeOn = true;
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(mock.text, 'hello');
      expect(env.clipboard.entries, isEmpty);
    });
  });

  group('the radial edit menu', () {
    testWidgets('cuts, copies and pastes', (tester) async {
      final mock = _MockClipboard()..install(tester);
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final field = TextEditingController(text: 'hello world');
      addTearDown(field.dispose);
      field.selection = const TextSelection(baseOffset: 0, extentOffset: 6);

      final keymap = UsEnKeymap.defaultKeymap.withFloatingRegion(
        const FloatingRegion(
          'editMenu',
          between: [KeyId('f'), KeyId('g'), KeyId('c'), KeyId('v')],
          size: UsEnKeymap.defaultPointingStickSize,
        ),
        const RadialMenuSensor(icon: Icons.edit, semanticLabel: 'Edit menu'),
        binding: const RadialMenuBinding([
          RadialMenuItem(
            action: KeyboardAction.undo(),
            icon: KeyboardIcons.undo,
            semanticLabel: 'Undo',
          ),
          RadialMenuItem(
            action: KeyboardAction.cut(),
            icon: KeyboardIcons.contentCut,
            semanticLabel: 'Cut',
          ),
          RadialMenuItem(
            action: KeyboardAction.copy(),
            icon: KeyboardIcons.contentCopy,
            semanticLabel: 'Copy',
          ),
          RadialMenuItem(
            action: KeyboardAction.paste(),
            icon: KeyboardIcons.contentPaste,
            semanticLabel: 'Paste',
          ),
          RadialMenuItem(
            action: KeyboardAction.selectAll(),
            icon: Icons.select_all,
            semanticLabel: 'Select all',
          ),
        ]),
      );

      final keyboard = LayeredKeyboardController(keymap: keymap);
      addTearDown(keyboard.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: LayeredKeyboardInput(
            controller: keyboard,
            resolveKeymap: (_) => keymap,
            keyboardBuilder: (context, details) => LayeredKeyboard(
              controller: details.controller,
              theme: KeyboardThemes.materialDark,
              feedback: details.feedback,
            ),
            child: Scaffold(
              body: TextField(controller: field, autofocus: true),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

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
      expect(mock.text, 'hello ');
      expect(mock.getCalls, 0);
      expect(field.text, 'hello world');

      await flick(const Offset(-0.7, -0.7));
      expect(field.text, 'world');

      field.selection = const TextSelection.collapsed(offset: 5);
      await flick(const Offset(0.7, -0.7));
      await tester.pumpAndSettle();
      expect(field.text, 'worldhello ');
      expect(mock.getCalls, 1);
    });
  });
}
