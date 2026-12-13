import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Records every system clipboard read, so tests can prove opening the
/// panel reads nothing.
class _MockClipboard {
  String? text;
  int getCalls = 0;
  bool failGet = false;

  void install(WidgetTester tester) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.getData') {
          getCalls++;
          if (failGet) {
            throw PlatformException(code: 'unavailable');
          }
          return {'text': text};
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

/// A feedback that records the events it is given.
class _RecordingFeedback implements KeyboardFeedback {
  final List<KeyboardFeedbackEvent> events = [];

  @override
  void perform(KeyboardFeedbackEvent event) => events.add(event);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<
    ({
      LayeredKeyboardController keyboard,
      ClipboardPanelController clipboard,
      TextEditingController field,
      _RecordingFeedback feedback,
    })
  >
  pumpInput(
    WidgetTester tester, {
    required ClipboardPanelController clipboard,
    bool enableFocusNavigation = false,
    TextScaler? textScaler,
    bool disableAnimations = false,
    TextDirection textDirection = TextDirection.ltr,
  }) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final keyboard = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    final field = TextEditingController();
    final feedback = _RecordingFeedback();
    addTearDown(keyboard.dispose);
    addTearDown(field.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: textDirection,
          child: MediaQuery(
            data: MediaQueryData(
              textScaler: textScaler ?? TextScaler.noScaling,
              disableAnimations: disableAnimations,
            ),
            child: LayeredKeyboardInput(
              controller: keyboard,
              clipboardHistory: clipboard,
              feedback: feedback,
              keyboardBuilder: (context, details) => LayeredKeyboard(
                controller: details.controller,
                theme: KeyboardTheme.materialDark,
                feedback: details.feedback,
                behavior: KeyboardBehavior(
                  enableFocusNavigation: enableFocusNavigation,
                ),
                panels: ClipboardPanel.panels(controller: clipboard),
              ),
              child: Scaffold(
                body: TextField(controller: field, autofocus: true),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (
      keyboard: keyboard,
      clipboard: clipboard,
      field: field,
      feedback: feedback,
    );
  }

  Future<void> openPanel(
    WidgetTester tester,
    LayeredKeyboardController keyboard,
  ) async {
    keyboard.panels.open(KeyboardPanelIds.clipboard);
    await tester.pumpAndSettle();
    expect(find.byType(ClipboardPanel), findsOneWidget);
  }

  /// Whether the card for [text] says it is selected.
  bool? cardSelected(WidgetTester tester, String text) {
    return tester
        .widget<Semantics>(
          find.byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                widget.properties.button == true &&
                widget.properties.label == text,
          ),
        )
        .properties
        .selected;
  }

  /// Taps the bar button announced as [label].
  Future<void> tapBySemanticsLabel(WidgetTester tester, String label) async {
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

  /// Runs the custom semantics action [label] on the card for [text].
  Future<void> invokeCustomAction(
    WidgetTester tester,
    String text,
    String label,
  ) async {
    final handle = tester.ensureSemantics();
    final node = tester.getSemantics(find.bySemanticsLabel(text));
    final data = node.getSemanticsData();
    final ids = data.customSemanticsActionIds ?? const <int>[];
    final id = ids.firstWhere(
      (id) => CustomSemanticsAction.getAction(id)?.label == label,
    );
    tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(
      node.id,
      SemanticsAction.customAction,
      id,
    );
    await tester.pumpAndSettle();
    handle.dispose();
  }

  testWidgets('opening reads nothing, tapping inserts and stays open', (
    tester,
  ) async {
    final mock = _MockClipboard()..install(tester);
    final clipboard = ClipboardPanelController()
      ..add('first entry')
      ..add('second entry');
    addTearDown(clipboard.dispose);
    final env = await pumpInput(tester, clipboard: clipboard);

    await openPanel(tester, env.keyboard);
    expect(mock.getCalls, 0);
    expect(find.text('second entry'), findsOneWidget);
    expect(find.text('first entry'), findsOneWidget);

    env.feedback.events.clear();
    await tester.tap(find.text('first entry'));
    await tester.pumpAndSettle();

    expect(env.field.text, 'first entry');
    expect(env.keyboard.panels.topPanelId, KeyboardPanelIds.clipboard);
    expect(
      env.feedback.events.where(
        (event) => event.type == KeyboardFeedbackType.press,
      ),
      isNotEmpty,
      reason: 'tapping a card gives feedback like a key',
    );
  });

  testWidgets('a long press starts selecting; the header pins and deletes', (
    tester,
  ) async {
    _MockClipboard().install(tester);
    final clipboard = ClipboardPanelController()
      ..add('keep me')
      ..add('delete me');
    addTearDown(clipboard.dispose);
    final env = await pumpInput(tester, clipboard: clipboard);
    await openPanel(tester, env.keyboard);

    await tester.longPress(find.text('delete me'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('clipboard-panel-delete')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('clipboard-panel-pin')), findsOneWidget);
    expect(find.byKey(const ValueKey('clipboard-panel-add')), findsOneWidget);
    expect(cardSelected(tester, 'delete me'), isTrue);
    expect(cardSelected(tester, 'keep me'), isFalse);
    // Only the selected card's circle carries a check.
    expect(find.byIcon(KeyboardIcons.done), findsOneWidget);

    // A tap in selecting mode selects; it does not insert.
    await tester.tap(find.text('keep me'));
    await tester.pumpAndSettle();
    expect(env.field.text, isEmpty);
    expect(find.text('2 selected'), findsOneWidget);

    // Pinning the selection at once, and staying in selecting mode.
    await tester.tap(find.byKey(const ValueKey('clipboard-panel-pin')));
    await tester.pumpAndSettle();
    expect(clipboard.entries.where((e) => e.isPinned), hasLength(2));
    expect(find.text('Select items'), findsOneWidget);
    expect(find.byIcon(KeyboardIcons.done), findsNothing);
    expect(
      tester
          .widget<KeyboardBarButton>(
            find.byKey(const ValueKey('clipboard-panel-delete')),
          )
          .isEnabled,
      isFalse,
    );

    // Deleting the last entry leaves selecting mode.
    await tester.tap(find.text('delete me'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('clipboard-panel-delete')));
    await tester.pumpAndSettle();
    expect([for (final e in clipboard.entries) e.text], ['keep me']);
    expect(find.text('Select items'), findsOneWidget);

    await tester.tap(find.text('keep me'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('clipboard-panel-delete')));
    await tester.pumpAndSettle();
    expect(clipboard.entries, isEmpty);
    expect(find.text('Clipboard'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('clipboard-panel-switch')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('clipboard-panel-delete')), findsNothing);
  });

  testWidgets('pin and delete are custom semantics actions', (tester) async {
    _MockClipboard().install(tester);
    final clipboard = ClipboardPanelController()..add('semantics entry');
    addTearDown(clipboard.dispose);
    final env = await pumpInput(tester, clipboard: clipboard);
    await openPanel(tester, env.keyboard);

    await invokeCustomAction(tester, 'semantics entry', 'Pin');
    expect(clipboard.entries.single.isPinned, isTrue);

    await invokeCustomAction(tester, 'semantics entry', 'Unpin');
    expect(clipboard.entries.single.isPinned, isFalse);

    await invokeCustomAction(tester, 'semantics entry', 'Delete');
    expect(clipboard.entries, isEmpty);
  });

  testWidgets('Add saves a typed preset as a pinned entry', (tester) async {
    final mock = _MockClipboard()
      ..text = 'from system'
      ..install(tester);
    final clipboard = ClipboardPanelController();
    addTearDown(clipboard.dispose);
    final env = await pumpInput(tester, clipboard: clipboard);
    await openPanel(tester, env.keyboard);
    expect(mock.getCalls, 0);
    expect(find.byKey(const ValueKey('clipboard-panel-empty')), findsOneWidget);

    // Add opens the panel above the keys; it does not read the system
    // clipboard.
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Add to clipboard'), findsOneWidget);
    expect(find.textContaining('Type a preset to keep here'), findsOneWidget);
    expect(mock.getCalls, 0);
    final field = find.byKey(const ValueKey('clipboard-add-field'));
    expect(
      tester
          .widget<KeyboardBarButton>(
            find.byKey(const ValueKey('clipboard-add-save')),
          )
          .isEnabled,
      isFalse,
      reason: 'nothing typed yet',
    );

    // The keys below type into the draft, not the field behind the panel.
    for (final character in 'xyzab'.split('')) {
      env.keyboard.tapBinding(KeyBinding.character(character));
    }
    await tester.pumpAndSettle();
    final draft = (tester.widget<Text>(field).textSpan as TextSpan).text;
    expect(draft, isNotEmpty);
    expect(env.field.text, isEmpty);
    expect(
      tester
          .widget<KeyboardBarButton>(
            find.byKey(const ValueKey('clipboard-add-save')),
          )
          .isEnabled,
      isTrue,
    );

    await tester.tap(find.byKey(const ValueKey('clipboard-add-save')));
    await tester.pumpAndSettle();
    expect(find.text('Add to clipboard'), findsNothing);
    expect(find.text('Clipboard'), findsOneWidget);
    expect([for (final e in clipboard.entries) e.text], [draft]);
    expect(
      clipboard.entries.single.isPinned,
      isTrue,
      reason: 'a preset is kept for later use',
    );
    expect(find.text(draft!), findsOneWidget);
    expect(find.text('Pinned'), findsOneWidget);
    expect(mock.getCalls, 0);

    // With entries there, Add is in the selecting header, not the normal
    // one, and cancelling it keeps nothing.
    expect(find.byKey(const ValueKey('clipboard-panel-add')), findsNothing);
    await tester.longPress(find.text(draft));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('clipboard-panel-add')));
    await tester.pumpAndSettle();
    expect(find.text('Add to clipboard'), findsOneWidget);
    env.keyboard.tapBinding(KeyBinding.character('q'));
    await tester.pumpAndSettle();
    await tapBySemanticsLabel(tester, 'Cancel');
    expect(find.text('Add to clipboard'), findsNothing);
    expect(clipboard.entries, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the add panel toggle aims typing at the preset or the field', (
    tester,
  ) async {
    _MockClipboard().install(tester);
    final clipboard = ClipboardPanelController();
    addTearDown(clipboard.dispose);
    final env = await pumpInput(tester, clipboard: clipboard);
    await openPanel(tester, env.keyboard);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    String draft() =>
        (tester
                    .widget<Text>(
                      find.byKey(const ValueKey('clipboard-add-field')),
                    )
                    .textSpan
                as TextSpan)
            .text!;

    env.keyboard.tapBinding(KeyBinding.character('a'));
    await tester.pumpAndSettle();
    expect(draft(), 'a');
    expect(env.field.text, isEmpty);

    // The toggle gives the keys back to the text field.
    await tester.tap(find.byKey(const ValueKey('clipboard-add-target-toggle')));
    await tester.pumpAndSettle();
    env.keyboard.tapBinding(KeyBinding.character('b'));
    await tester.pumpAndSettle();
    expect(env.field.text, 'b');
    expect(draft(), 'a');

    // Tapping the draft aims the keys there again.
    await tester.tap(find.byKey(const ValueKey('clipboard-add-field')));
    await tester.pumpAndSettle();
    env.keyboard.tapBinding(KeyBinding.character('c'));
    await tester.pumpAndSettle();
    expect(draft(), 'ac');
    expect(env.field.text, 'b');
  });

  testWidgets('deleting several in selecting mode keeps the rest', (
    tester,
  ) async {
    _MockClipboard().install(tester);
    final clipboard = ClipboardPanelController()
      ..add('pinned entry')
      ..add('plain one')
      ..add('plain two');
    clipboard.pin(
      clipboard.entries.firstWhere((e) => e.text == 'pinned entry'),
    );
    addTearDown(clipboard.dispose);
    final env = await pumpInput(tester, clipboard: clipboard);
    await openPanel(tester, env.keyboard);

    expect(find.text('Pinned'), findsOneWidget);
    expect(find.text('Recent'), findsOneWidget);

    await tester.ensureVisible(find.text('plain one'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('plain one'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('plain two'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('plain two'));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('clipboard-panel-delete')));
    await tester.pumpAndSettle();

    expect([for (final e in clipboard.entries) e.text], ['pinned entry']);
    expect(find.text('plain one'), findsNothing);
    expect(find.text('pinned entry'), findsOneWidget);
    // Still selecting, now with nothing picked.
    expect(find.text('Select items'), findsOneWidget);

    // Close leaves selecting mode and keeps the panel open.
    await tapBySemanticsLabel(tester, 'Close selection');
    expect(find.text('Clipboard'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('clipboard-panel-switch')),
      findsOneWidget,
    );
    expect(env.keyboard.panels.topPanelId, KeyboardPanelIds.clipboard);
  });

  testWidgets('the switch turns keeping off and on in the panel', (
    tester,
  ) async {
    _MockClipboard().install(tester);
    final clipboard = ClipboardPanelController()
      ..add('pinned entry')
      ..add('plain entry');
    clipboard.pin(clipboard.entries.last);
    addTearDown(clipboard.dispose);
    final env = await pumpInput(tester, clipboard: clipboard);
    await openPanel(tester, env.keyboard);

    final switchKey = const ValueKey('clipboard-panel-switch');
    expect(
      tester.widget<KeyboardBarButton>(find.byKey(switchKey)).isSelected,
      isTrue,
    );
    expect(
      tester.widget<KeyboardBarButton>(find.byKey(switchKey)).icon,
      KeyboardIcons.toggleOn,
    );
    expect(find.byKey(const ValueKey('clipboard-panel-edit')), findsOneWidget);

    await tester.tap(find.byKey(switchKey));
    await tester.pumpAndSettle();
    expect(clipboard.isEnabled, isFalse);
    expect(clipboard.entries, isEmpty);
    expect(find.text('pinned entry'), findsNothing);
    expect(find.text('plain entry'), findsNothing);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('clipboard-panel-disabled')))
          .data,
      contains('Keeps what you copy'),
    );
    expect(
      tester.widget<KeyboardBarButton>(find.byKey(switchKey)).isSelected,
      isFalse,
    );
    expect(
      tester.widget<KeyboardBarButton>(find.byKey(switchKey)).icon,
      KeyboardIcons.toggleOff,
    );
    expect(find.byKey(const ValueKey('clipboard-panel-edit')), findsNothing);

    await tester.tap(find.text('Turn on'));
    await tester.pumpAndSettle();
    expect(clipboard.isEnabled, isTrue);
    // The pinned entry is back; the unpinned one was dropped at once.
    expect(find.text('pinned entry'), findsOneWidget);
    expect(find.text('plain entry'), findsNothing);
    expect(
      tester.widget<KeyboardBarButton>(find.byKey(switchKey)).isSelected,
      isTrue,
    );
  });

  testWidgets('back leaves selecting mode before closing the panel', (
    tester,
  ) async {
    _MockClipboard().install(tester);
    final clipboard = ClipboardPanelController()..add('entry');
    addTearDown(clipboard.dispose);
    final env = await pumpInput(tester, clipboard: clipboard);
    await openPanel(tester, env.keyboard);

    await tester.longPress(find.text('entry'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsNothing);
    expect(find.text('Clipboard'), findsOneWidget);
    expect(env.keyboard.panels.topPanelId, KeyboardPanelIds.clipboard);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ClipboardPanel), findsNothing);
    expect(find.byType(LayeredKeyboard), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('an entry that expires while selected leaves the selection', (
    tester,
  ) async {
    _MockClipboard().install(tester);
    var now = DateTime(2026, 1, 1, 12);
    final clipboard = ClipboardPanelController(clock: () => now)
      ..add('old entry');
    addTearDown(clipboard.dispose);
    final env = await pumpInput(tester, clipboard: clipboard);
    await openPanel(tester, env.keyboard);

    await tester.longPress(find.text('old entry'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);

    now = now.add(const Duration(hours: 2));
    clipboard.add('fresh entry');
    await tester.pumpAndSettle();

    expect(find.text('old entry'), findsNothing);
    expect(find.text('fresh entry'), findsOneWidget);
    expect(find.text('Select items'), findsOneWidget);
    expect(
      tester
          .widget<KeyboardBarButton>(
            find.byKey(const ValueKey('clipboard-panel-delete')),
          )
          .isEnabled,
      isFalse,
    );
  });

  testWidgets('while private the panel says so and old entries still work', (
    tester,
  ) async {
    final mock = _MockClipboard()
      ..text = 'should not be read'
      ..install(tester);
    final clipboard = ClipboardPanelController()..add('before private');
    addTearDown(clipboard.dispose);
    final env = await pumpInput(tester, clipboard: clipboard);
    env.keyboard.isPrivateModeOn = true;

    await openPanel(tester, env.keyboard);
    final line = tester.widget<Text>(
      find.byKey(const ValueKey('clipboard-panel-private')),
    );
    expect(line.data, contains('Private'));

    // Add lives in the selecting header now, disabled while private.
    await tester.longPress(find.text('before private'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<KeyboardBarButton>(
            find.byKey(const ValueKey('clipboard-panel-add')),
          )
          .isEnabled,
      isFalse,
    );
    await tester.tap(find.byKey(const ValueKey('clipboard-panel-add')));
    await tester.pumpAndSettle();
    expect(find.text('Add to clipboard'), findsNothing);
    expect(mock.getCalls, 0, reason: 'nothing is read while private');
    expect([for (final e in clipboard.entries) e.text], ['before private']);

    await tapBySemanticsLabel(tester, 'Close selection');
    await tester.tap(find.text('before private'));
    await tester.pumpAndSettle();
    expect(env.field.text, 'before private');

    // Wiping what was kept is most wanted just now. (Scoped: the field
    // now holds the same text.)
    await tester.longPress(
      find.descendant(
        of: find.byType(ClipboardPanel),
        matching: find.text('before private'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('clipboard-panel-delete')));
    await tester.pumpAndSettle();
    expect(clipboard.entries, isEmpty);
  });

  testWidgets('cards show at most five lines, in their own direction', (
    tester,
  ) async {
    _MockClipboard().install(tester);
    const longText = 'one\ntwo\nthree\nfour\nfive';
    const arabic = 'مرحبا بالعالم';
    final clipboard = ClipboardPanelController()
      ..add(longText)
      ..add(arabic);
    addTearDown(clipboard.dispose);
    final env = await pumpInput(
      tester,
      clipboard: clipboard,
      textDirection: TextDirection.rtl,
    );
    await openPanel(tester, env.keyboard);

    final cardText = tester.widget<Text>(find.text(longText));
    expect(cardText.maxLines, 5);
    expect(cardText.overflow, TextOverflow.ellipsis);
    expect(cardText.textAlign, TextAlign.start);

    await tester.tap(find.text(arabic));
    await tester.pumpAndSettle();
    expect(env.field.text, arabic);
  });

  testWidgets('large text and reduced motion still insert', (tester) async {
    _MockClipboard().install(tester);
    const longText = 'a long entry that needs three lines at least';
    final clipboard = ClipboardPanelController()..add(longText);
    addTearDown(clipboard.dispose);
    final env = await pumpInput(
      tester,
      clipboard: clipboard,
      textScaler: const TextScaler.linear(2),
      disableAnimations: true,
    );
    await openPanel(tester, env.keyboard);

    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text(longText));
    await tester.pumpAndSettle();
    await tester.tap(find.text(longText));
    await tester.pumpAndSettle();
    expect(env.field.text, longText);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cards take focus and activate from the keyboard', (
    tester,
  ) async {
    // Outside `LayeredKeyboardInput`, which excludes focus from its
    // keyboard subtree, cards focus and activate like keys and bar buttons.
    _MockClipboard().install(tester);
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final clipboard = ClipboardPanelController()..add('focusable entry');
    addTearDown(clipboard.dispose);
    final keyboard = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(keyboard.dispose);
    final events = <LayeredKeyboardEvent>[];
    keyboard.addKeyEventListener(events.add);

    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.bottomCenter,
          child: LayeredKeyboard(
            controller: keyboard,
            behavior: const KeyboardBehavior(enableFocusNavigation: true),
            panels: ClipboardPanel.panels(controller: clipboard),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    keyboard.panels.open(KeyboardPanelIds.clipboard);
    await tester.pumpAndSettle();

    Focus.of(tester.element(find.text('focusable entry'))).requestFocus();
    await tester.pump();
    events.clear();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(
      events.any(
        (event) =>
            event.effectiveAction ==
                const KeyboardAction.character('focusable entry') &&
            event.type == LayeredKeyboardEventType.keyTap,
      ),
      isTrue,
    );
  });

  testWidgets('the panel is not built in by default', (tester) async {
    _MockClipboard().install(tester);
    final clipboard = ClipboardPanelController()..add('entry');
    addTearDown(clipboard.dispose);
    final keyboard = LayeredKeyboardController(keymap: UsEnKeymap.standard);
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

    keyboard.panels.open(KeyboardPanelIds.clipboard);
    await tester.pumpAndSettle();
    expect(find.byType(ClipboardPanel), findsNothing);

    // Registered by the app, a tap with no field types the text as a key.
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.bottomCenter,
          child: LayeredKeyboard(
            controller: keyboard,
            panels: ClipboardPanel.panels(controller: clipboard),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    keyboard.panels.open(KeyboardPanelIds.clipboard);
    await tester.pumpAndSettle();
    expect(find.byType(ClipboardPanel), findsOneWidget);

    events.clear();
    await tester.tap(find.text('entry'));
    await tester.pumpAndSettle();
    expect(
      events.any(
        (event) =>
            event.effectiveAction == const KeyboardAction.character('entry') &&
            event.type == LayeredKeyboardEventType.keyTap,
      ),
      isTrue,
    );
  });
}
