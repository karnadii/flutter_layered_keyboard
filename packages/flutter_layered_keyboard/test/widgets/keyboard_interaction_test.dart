import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_layered_keyboard/src/popup/alternate_popup.dart';
import 'package:flutter_layered_keyboard/src/popup/key_popup.dart';
import 'package:flutter_layered_keyboard/src/popup/popup_geometry.dart';
import 'package:flutter_layered_keyboard/src/popup/popup_overlay_manager.dart';
import 'package:flutter_layered_keyboard/src/widgets/key_gesture_handler.dart';

// Focus and physical keys, hover, semantics, popups, widget updates, platform
// themes and gesture edge cases.
void main() {
  LayeredKeyboardController createController() {
    final c = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(c.dispose);
    return c;
  }

  Future<void> pumpKeyboard(
    WidgetTester tester, {
    required LayeredKeyboardController controller,
    KeyboardTheme? theme,
    bool enableFocusNavigation = false,
    bool showPressPopups = true,
    bool enableHapticFeedback = false,
    bool enableSpacebarTrackpad = true,
    PressPopupBuilder? pressPopupBuilder,
    KeyBuilder? keyBuilder,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LayeredKeyboard(
            controller: controller,
            theme: theme ?? KeyboardTheme.materialLight,
            behavior: KeyboardBehavior(
              enableFocusNavigation: enableFocusNavigation,
              showPressPopups: showPressPopups,
              enableSpacebarTrackpad: enableSpacebarTrackpad,
            ),
            feedback: enableHapticFeedback
                ? const KeyboardHapticFeedback()
                : KeyboardFeedback.none,
            pressPopupBuilder: pressPopupBuilder,
            keyBuilder: keyBuilder,
          ),
        ),
      ),
    );
  }

  group('LayeredKeyboard didUpdateWidget', () {
    testWidgets('visibility toggle animates both ways', (tester) async {
      final c = createController();
      await pumpKeyboard(tester, controller: c);
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(controller: c, isVisible: false),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: LayeredKeyboard(controller: c, isVisible: true)),
        ),
      );
      await tester.pumpAndSettle();
    });

    testWidgets('show duration change and controller swap', (tester) async {
      final c1 = createController();
      final c2 = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(c2.dispose);
      await pumpKeyboard(tester, controller: c1);
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: c1,
              theme: KeyboardTheme.materialLight.copyWith(
                motion: const KeyboardMotionTheme(
                  showDuration: Duration(milliseconds: 1),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: LayeredKeyboard(controller: c2)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('a'), findsWidgets);
    });

    testWidgets('unbounded width falls back to maxWidth', (tester) async {
      final c = createController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                height: 600,
                child: LayeredKeyboard(controller: c),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('a'), findsWidgets);
    });
  });

  group('LayeredKeyboard platform themes', () {
    testWidgets('iOS theme resolves on iOS', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final c = createController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: LayeredKeyboard(controller: c)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('a'), findsWidgets);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('windows theme resolves on windows', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final c = createController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: LayeredKeyboard(controller: c)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('a'), findsWidgets);
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group('LayeredKeyboard custom widgets', () {
    testWidgets('shift, caps lock and ctrl state is tracked', (tester) async {
      final c = createController();
      await pumpKeyboard(tester, controller: c);
      await tester.pumpAndSettle();
      // One shift tap shifts; a second one caps.
      KeyboardRuntime.of(
        c,
      ).tapBinding(const KeyBinding(action: KeyboardAction.shift()));
      await tester.pump();
      expect(c.isShifted, isTrue);
      expect(c.isCapsLockShown, isFalse);
      KeyboardRuntime.of(
        c,
      ).tapBinding(const KeyBinding(action: KeyboardAction.shift()));
      await tester.pump();
      expect(c.isCapsLockShown, isTrue);
      KeyboardRuntime.of(c).tapBinding(
        const KeyBinding(action: KeyboardAction.modifier(ModifierType.ctrl)),
      );
      await tester.pump();
      expect(c.activeModifiers, contains(ModifierType.ctrl));
    });

    testWidgets('custom pressPopupBuilder is used for press popups', (
      tester,
    ) async {
      final c = createController();
      await pumpKeyboard(
        tester,
        controller: c,
        pressPopupBuilder: (context, details) {
          return Text('CP:${details.label}');
        },
      );
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a').first),
      );
      await tester.pump();
      expect(find.text('CP:a'), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  group('Focus and physical keyboard', () {
    testWidgets('focus key, arrows move, enter activates', (tester) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.standard,
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);
      await pumpKeyboard(tester, controller: c, enableFocusNavigation: true);
      await tester.pumpAndSettle();
      Focus.of(tester.element(find.text('a').first)).requestFocus();
      await tester.pump();
      expect(c.focusedBinding, isNotNull);
      // One more frame so the focused key rebuilds with focus visuals.
      await tester.pump();

      events.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyTap),
        isNotEmpty,
      );
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyDown),
        isNotEmpty,
      );
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyUp),
        isNotEmpty,
      );

      // Repeat while the key is held down.
      events.clear();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyRepeat),
        isNotEmpty,
      );

      // Non-select key is ignored.
      events.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(events, isEmpty);

      // Unfocus clears the controller's focused key.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      expect(c.focusedBinding, isNull);
    });

    testWidgets('focused key shows focus visuals', (tester) async {
      final c = createController();
      const theme = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
        focus: KeyboardFocusTheme(
          keyColor: Color(0xFF333333),
          border: BorderSide(color: Color(0xFF000000), width: 2),
          scale: 1.1,
          textStyle: TextStyle(fontSize: 9),
        ),
      );
      await pumpKeyboard(
        tester,
        controller: c,
        enableFocusNavigation: true,
        theme: theme,
      );
      await tester.pumpAndSettle();
      Focus.of(tester.element(find.text('a').first)).requestFocus();
      await tester.pump();
      expect(c.focusedBinding, isNotNull);
      // One more frame so the focused key rebuilds with focus visuals.
      await tester.pump();
    });
  });

  group('Semantics actions', () {
    testWidgets('tap and longPress semantic actions fire events', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.standard,
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);
      await pumpKeyboard(tester, controller: c);
      await tester.pumpAndSettle();

      final handle = tester.ensureSemantics();

      tester.semantics.performAction(
        find.semantics.byLabel('a'),
        SemanticsAction.tap,
      );
      await tester.pump();
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyTap),
        isNotEmpty,
      );

      // Intentional contract change: a semantic long-press on a key with
      // alternates opens the alternate popup instead of firing longPress.
      expect(find.byType(AlternatePopup), findsNothing);
      tester.semantics.performAction(
        find.semantics.byLabel('e'),
        SemanticsAction.longPress,
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlternatePopup), findsOneWidget);
      handle.dispose();
    });
  });

  group('Hover highlights keys', () {
    testWidgets('mouse enter and exit update hover state', (tester) async {
      final c = createController();
      await pumpKeyboard(tester, controller: c);
      await tester.pumpAndSettle();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: tester.getCenter(find.text('a').first));
      await mouse.moveTo(tester.getCenter(find.text('a').first));
      await tester.pump();
      await mouse.moveTo(const Offset(5, 5));
      await tester.pump();
    });
  });

  group('Press popup lifecycle', () {
    testWidgets('hold shows KeyPopup, release hides it', (tester) async {
      final c = createController();
      await pumpKeyboard(tester, controller: c);
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a').first),
      );
      await tester.pump();
      expect(find.byType(KeyPopup), findsOneWidget);
      await gesture.up();
      await tester.pump();
      expect(find.byType(KeyPopup), findsNothing);
    });

    testWidgets('unmount while pressed does not crash', (tester) async {
      final c = createController();
      await pumpKeyboard(tester, controller: c);
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a').first),
      );
      await tester.pump();
      expect(find.byType(KeyPopup), findsOneWidget);
      await tester.pumpWidget(Container());
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('actionKeyPressedColor and actionIconColor apply', (
      tester,
    ) async {
      const theme = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
        actionKeyColor: Color(0xFF111111),
        actionKeyPressedColor: Color(0xFF222222),
        actionIconColor: Color(0xFF333333),
      );
      final c = createController();
      await pumpKeyboard(tester, controller: c, theme: theme);
      await tester.pumpAndSettle();
      // Backspace has an icon and is an action key.
      final gesture = await tester.startGesture(
        tester.getCenter(find.byIcon(KeyboardIcons.backspace).first),
      );
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('directional border radius and press animation', (
      tester,
    ) async {
      const theme = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
        keyBorderRadius: BorderRadiusDirectional.all(Radius.circular(8)),
      );
      final c = createController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: c,
              theme: theme,
              behavior: const KeyboardBehavior(enableKeyPressAnimation: true),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a').first),
      );
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  group('Alternate popup flows', () {
    Keymap singleKeyMap(List<KeyAlternate> alternates) {
      return Keymap(
        name: 'single',
        defaultLayerName: 'default',
        layers: [
          KeyboardLayer.rows('default', [
            [
              KeyBinding(
                action: const KeyboardAction.character('e'),
                label: 'e',
                alternates: alternates,
              ),
            ],
          ]),
        ],
      );
    }

    testWidgets('empty grid cell renders placeholder', (tester) async {
      final c = LayeredKeyboardController(
        keymap: singleKeyMap([
          for (var i = 0; i < 15; i++)
            KeyAlternate(action: KeyboardAction.character('x$i'), label: 'x$i'),
        ]),
      );
      addTearDown(c.dispose);
      // Push the keyboard down so the popup can use multiple rows.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const SizedBox(height: 400),
                LayeredKeyboard(controller: c),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('e').first),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlternatePopup), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('uppercase alternates when shifted', (tester) async {
      final c = LayeredKeyboardController(
        keymap: singleKeyMap(const [
          KeyAlternate(action: KeyboardAction.character('é'), label: 'é'),
        ]),
      );
      addTearDown(c.dispose);
      await pumpKeyboard(tester, controller: c);
      await tester.pumpAndSettle();
      KeyboardRuntime.of(
        c,
      ).tapBinding(const KeyBinding(action: KeyboardAction.shift()));
      await tester.pump();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('E').first),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlternatePopup), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlternatePopup),
          matching: find.text('É'),
        ),
        findsOneWidget,
      );
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('glass theme alternate popup', (tester) async {
      final c = createController();
      await pumpKeyboard(tester, controller: c, theme: KeyboardTheme.iosLight);
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('e').first),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlternatePopup), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('drag highlights another alternate and selects it', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: singleKeyMap(const [
          KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
          KeyAlternate(action: KeyboardAction.character('2'), label: '2'),
          KeyAlternate(action: KeyboardAction.character('3'), label: '3'),
        ]),
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);
      await pumpKeyboard(tester, controller: c);
      await tester.pumpAndSettle();
      final center = tester.getCenter(find.text('e').first);
      final gesture = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlternatePopup), findsOneWidget);
      // Drag right toward another item, then release.
      await gesture.moveBy(const Offset(120, -40));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      final taps = events.where(
        (e) => e.type == LayeredKeyboardEventType.keyTap && e.alternate != null,
      );
      expect(taps, isNotEmpty);
    });

    testWidgets('release on empty cell cancels without tapping the base key', (
      tester,
    ) async {
      final alternates = [
        for (var i = 0; i < 15; i++)
          KeyAlternate(action: KeyboardAction.character('x$i'), label: 'x$i'),
      ];
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: singleKeyMap(alternates),
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);
      // Push the keyboard toward the bottom so the popup above the key has
      // room for multiple rows (leaving an empty grid cell).
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const SizedBox(height: 400),
                LayeredKeyboard(controller: c),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Measure the gesture handler itself: the production popup geometry
      // uses its RenderBox as the key box.
      final center = tester.getCenter(find.byType(KeyGestureHandler).first);
      final keySize = tester.getSize(find.byType(KeyGestureHandler).first);
      final scaleFactor = tester
          .widget<LayeredKeyboardScope>(find.byType(LayeredKeyboardScope))
          .scaleFactor;
      final keyTopLeft = center - Offset(keySize.width / 2, keySize.height / 2);
      final geometry = PopupGeometry(
        keySize: keySize,
        keyGlobalOffset: keyTopLeft,
        screenWidth: 800.0,
        screenHeight: 600.0,
        itemCount: alternates.length,
        scaleFactor: scaleFactor,
      );
      // Find an empty display cell.
      int? emptyRow;
      int? emptyCol;
      outer:
      for (var r = 0; r < geometry.rowCount; r++) {
        for (var col = 0; col < geometry.itemsPerRow; col++) {
          final displayIndex = r * geometry.itemsPerRow + col;
          if (displayIndex >= geometry.itemOrder.length ||
              geometry.itemOrder[displayIndex] < 0) {
            emptyRow = r;
            emptyCol = col;
            break outer;
          }
        }
      }
      expect(emptyRow, isNotNull, reason: 'layout should have an empty cell');
      final localPos = Offset(
        (geometry.leftPosition - keyTopLeft.dx) +
            geometry.popupPadding +
            emptyCol! * geometry.itemSize +
            geometry.itemSize / 2,
        -geometry.popupHeight -
            12.0 +
            geometry.popupPadding +
            emptyRow! * geometry.itemSize +
            geometry.itemSize / 2,
      );
      expect(
        geometry.computeHighlightedIndex(localPos),
        -1,
        reason: 'the test must land on an empty popup cell',
      );
      final gesture = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlternatePopup), findsOneWidget);
      await gesture.moveTo(keyTopLeft + localPos);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      final taps = events.where(
        (e) => e.type == LayeredKeyboardEventType.keyTap,
      );
      expect(taps, isEmpty, reason: 'a cancelled long-press must not tap');
      expect(find.byType(AlternatePopup), findsNothing);
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyUp),
        hasLength(1),
      );
    });

    testWidgets('multi-touch alternate selection emits exactly one keyTap', (
      tester,
    ) async {
      final alternates = const [
        KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
        KeyAlternate(action: KeyboardAction.character('2'), label: '2'),
      ];
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: singleKeyMap(alternates),
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);
      await pumpKeyboard(tester, controller: c);
      await tester.pumpAndSettle();

      final owner = await tester.startGesture(tester.getCenter(find.text('e')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlternatePopup), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 200));

      // A second finger selects an alternate through the popup's tap target.
      await tester.tap(find.byKey(const Key('alternate_1')));
      await tester.pumpAndSettle();
      // The long-press owner lifting later must not emit a second tap.
      await owner.up();
      await tester.pumpAndSettle();

      final taps = events
          .where((e) => e.type == LayeredKeyboardEventType.keyTap)
          .toList();
      expect(taps, hasLength(1));
      expect(taps.single.alternate, alternates[1]);
    });

    testWidgets('move after a second finger selects emits no spurious '
        'longPress', (tester) async {
      final alternates = const [
        KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
        KeyAlternate(action: KeyboardAction.character('2'), label: '2'),
      ];
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: singleKeyMap(alternates),
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);
      await pumpKeyboard(tester, controller: c);
      await tester.pumpAndSettle();

      final owner = await tester.startGesture(tester.getCenter(find.text('e')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlternatePopup), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.byKey(const Key('alternate_1')));
      await tester.pumpAndSettle();
      await owner.moveBy(const Offset(0, 20));
      await tester.pump();
      await owner.up();
      await tester.pumpAndSettle();

      final taps = events
          .where((e) => e.type == LayeredKeyboardEventType.keyTap)
          .toList();
      expect(taps, hasLength(1));
      expect(taps.single.alternate, alternates[1]);
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyLongPress),
        isEmpty,
        reason: 'selection must not be followed by a longPress',
      );
    });

    testWidgets('unmount while alternate popup shows', (tester) async {
      final c = LayeredKeyboardController(
        keymap: singleKeyMap(const [
          KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
          KeyAlternate(action: KeyboardAction.character('2'), label: '2'),
          KeyAlternate(action: KeyboardAction.character('3'), label: '3'),
        ]),
      );
      addTearDown(c.dispose);
      await pumpKeyboard(tester, controller: c);
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('e').first),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlternatePopup), findsOneWidget);
      expect(KeyboardRuntime.of(c).shouldDim, isTrue);
      await tester.pumpWidget(Container());
      await gesture.up();
      await tester.pumpAndSettle();
      expect(KeyboardRuntime.of(c).shouldDim, isFalse);
    });
  });

  group('KeyGestureHandler edge paths', () {
    Widget wrapGesture({
      required LayeredKeyboardController controller,
      required KeyBinding binding,
      bool enableHapticFeedback = false,
      bool? isPressedOverride,
      KeyboardTheme? theme,
    }) {
      return MaterialApp(
        home: Scaffold(
          body: Center(
            child: PopupOverlayManager(
              controller: controller,
              child: KeyGestureHandler(
                binding: binding,
                controller: controller,
                theme: theme ?? KeyboardTheme.materialLight,
                scaleFactor: 1.0,
                isPressedOverride: isPressedOverride,
                builder:
                    (
                      context,
                      isPressed,
                      isLongPressing,
                      highlightedIndex,
                      isHovered,
                      isSpacebarTrackpad,
                      slideProgress,
                    ) {
                      return Container(
                        width: 48,
                        height: 48,
                        color: isPressed ? Colors.blue : Colors.grey,
                      );
                    },
              ),
            ),
          ),
        ),
      );
    }

    Future<List<String>> mockHaptics(Future<void> Function() run) async {
      final calls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (
            MethodCall call,
          ) async {
            calls.add(call.method);
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });
      await run();
      return calls;
    }

    testWidgets('isPressedOverride transitions both ways', (tester) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.standard,
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);
      const def = KeyBinding(action: KeyboardAction.character('a'));
      await tester.pumpWidget(
        wrapGesture(controller: c, binding: def, isPressedOverride: true),
      );
      await tester.pump();
      // Override flips are visual only: no deferred keyUp, which keeps a
      // second keyboard sharing this controller from duplicating the release.
      await tester.pumpWidget(
        wrapGesture(controller: c, binding: def, isPressedOverride: false),
      );
      await tester.pump();
      await tester.pump();
      expect(events, isEmpty);
      // False -> true presses without events.
      events.clear();
      await tester.pumpWidget(
        wrapGesture(controller: c, binding: def, isPressedOverride: true),
      );
      await tester.pump();
      expect(events, isEmpty);
    });

    testWidgets('modifier tap uses modifier haptic', (tester) async {
      final c = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(c.dispose);
      await mockHaptics(() async {
        await tester.pumpWidget(
          wrapGesture(
            controller: c,
            binding: const KeyBinding(
              action: KeyboardAction.modifier(ModifierType.ctrl),
            ),
            enableHapticFeedback: true,
          ),
        );
        await tester.tap(find.byType(KeyGestureHandler));
        await tester.pump();
      });
    });

    testWidgets('second finger down is ignored without cancelling the first '
        'press', (tester) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.standard,
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);
      const def = KeyBinding(action: KeyboardAction.character('a'));
      await tester.pumpWidget(wrapGesture(controller: c, binding: def));
      final first = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump();
      final second = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump();

      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyDown),
        hasLength(1),
        reason: 'the second pointer must not restart the press',
      );
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyUp),
        isEmpty,
        reason: 'the second pointer must not release the first press',
      );

      await first.up();
      await tester.pumpAndSettle();
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyUp),
        hasLength(1),
      );

      await second.up();
      await tester.pumpAndSettle();
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyUp),
        hasLength(1),
        reason: 'the ignored pointer must not emit a second release',
      );
    });

    testWidgets('dragging off a normal key cancels press popup and tap', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.standard,
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);
      await pumpKeyboard(tester, controller: c);
      await tester.pumpAndSettle();
      final center = tester.getCenter(find.text('a').first);
      final gesture = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(KeyPopup), findsOneWidget);

      await gesture.moveBy(const Offset(0, -100));
      await tester.pump();

      expect(find.byType(KeyPopup), findsNothing);
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyUp),
        hasLength(1),
        reason: 'drag-off releases the key exactly once',
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyTap),
        isEmpty,
        reason: 'a late onTap must not fire after drag-off',
      );
    });

    testWidgets('small drag-off with alternates cannot revive a long press', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.standard,
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);
      await tester.pumpWidget(
        wrapGesture(
          controller: c,
          binding: const KeyBinding(
            action: KeyboardAction.character('a'),
            alternates: [
              KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
              KeyAlternate(action: KeyboardAction.character('2'), label: '2'),
            ],
          ),
        ),
      );

      // 12 px is past the 8 px hysteresis but inside touch slop: the
      // long-press recognizer must not revive the already-cancelled press.
      final center = tester.getCenter(find.byType(KeyGestureHandler));
      final gesture = await tester.startGesture(center.translate(0, -22));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveBy(const Offset(0, -12));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlternatePopup), findsNothing);

      await gesture.up();
      await tester.pumpAndSettle();

      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyUp),
        hasLength(1),
        reason: 'a cancelled press must not be released twice',
      );
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyTap),
        isEmpty,
      );
      expect(find.byType(AlternatePopup), findsNothing);
    });

    testWidgets('dragging off backspace stops repeat and releases once', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.standard,
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);
      await tester.pumpWidget(
        wrapGesture(
          controller: c,
          binding: const KeyBinding(action: KeyboardAction.backspace()),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 100));

      // Straight up, no horizontal word-swipe.
      await gesture.moveBy(const Offset(0, -100));
      await tester.pump();
      final repeatsAtExit = events
          .where((e) => e.type == LayeredKeyboardEventType.keyRepeat)
          .length;

      await tester.pump(const Duration(milliseconds: 500));
      await gesture.up();
      await tester.pumpAndSettle();

      final shouldRepeat = events
          .where((e) => e.type == LayeredKeyboardEventType.keyRepeat)
          .toList();
      expect(shouldRepeat.length, repeatsAtExit);
      expect(shouldRepeat, isEmpty, reason: 'no repeat after leaving the key');
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyUp),
        hasLength(1),
      );
      expect(
        events.where(
          (e) =>
              e.type == LayeredKeyboardEventType.keyTap &&
              e.binding.action is! BackspaceAction,
        ),
        isEmpty,
      );
    });

    testWidgets('pointer cancel cleans up pressed, trackpad and swipe', (
      tester,
    ) async {
      final c = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(c.dispose);
      // Plain press cancel.
      const charDef = KeyBinding(action: KeyboardAction.character('a'));
      await tester.pumpWidget(wrapGesture(controller: c, binding: charDef));
      var gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump();
      await gesture.cancel();
      await tester.pump();
      // Space trackpad cancel.
      const spaceDef = KeyBinding(action: KeyboardAction.space());
      await tester.pumpWidget(wrapGesture(controller: c, binding: spaceDef));
      gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      await gesture.cancel();
      await tester.pump();
      // Backspace swipe cancel.
      const backDef = KeyBinding(action: KeyboardAction.backspace());
      await tester.pumpWidget(wrapGesture(controller: c, binding: backDef));
      gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await gesture.moveBy(const Offset(-50, 0));
      await tester.pump();
      await gesture.cancel();
      await tester.pumpAndSettle();
    });

    testWidgets('backspace swipe fires twice past threshold twice', (
      tester,
    ) async {
      var deleteWords = 0;
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.standard,
        onKeyEvent: (event) {
          if (event.type == LayeredKeyboardEventType.keyTap &&
              event.binding.action is DeleteWordAction) {
            deleteWords++;
          }
        },
      );
      addTearDown(c.dispose);
      const def = KeyBinding(action: KeyboardAction.backspace());
      await tester.pumpWidget(wrapGesture(controller: c, binding: def));
      final center = tester.getCenter(find.byType(KeyGestureHandler));
      final gesture = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 100));
      await gesture.moveBy(const Offset(-50, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(-50, 0));
      await tester.pump();
      expect(deleteWords, 2);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('space trackpad velocity tiers emit jumps', (tester) async {
      var lefts = 0;
      var rights = 0;
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.standard,
        onKeyEvent: (event) {
          if (event.type != LayeredKeyboardEventType.keyTap) return;
          if (event.binding.action is ArrowLeftAction) lefts++;
          if (event.binding.action is ArrowRightAction) rights++;
        },
      );
      addTearDown(c.dispose);
      const def = KeyBinding(action: KeyboardAction.space());

      Future<void> move(TestGesture gesture, Offset offset, int index) async {
        // Explicit timestamps: TestGesture.moveBy otherwise uses zero, which
        // exercises the conservative slow-tier fallback rather than velocity.
        await gesture.moveBy(
          offset,
          timeStamp: Duration(milliseconds: 16 * index),
        );
        await tester.pump();
      }

      await tester.pumpWidget(wrapGesture(controller: c, binding: def));
      var gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      // Small moves at 60 Hz cross the threshold; the resulting velocity
      // selects the double-jump tier.
      for (var i = 1; i <= 3; i++) {
        await move(gesture, const Offset(10, 0), i);
      }
      await move(gesture, const Offset(10, 0), 4);
      expect(rights, 2);
      await gesture.up();
      await tester.pumpAndSettle();

      // Slow moves with small velocity stay in the single-jump tier.
      lefts = 0;
      rights = 0;
      await tester.pumpWidget(wrapGesture(controller: c, binding: def));
      gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      var index = 1;
      for (final dx in [20.0, 5.0, 5.0, 5.0, 5.0]) {
        await move(gesture, Offset(dx, 0), index++);
      }
      expect(rights, 1);
      await gesture.up();
      await tester.pumpAndSettle();

      // Fast flick: a large follow-up move selects the triple jump tier.
      lefts = 0;
      rights = 0;
      await tester.pumpWidget(wrapGesture(controller: c, binding: def));
      gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await move(gesture, const Offset(20, 0), 1);
      await move(gesture, const Offset(30, 0), 2);
      expect(rights, 3);
      await gesture.up();
      await tester.pumpAndSettle();

      // Leftward drag emits arrowLeft.
      lefts = 0;
      rights = 0;
      await tester.pumpWidget(wrapGesture(controller: c, binding: def));
      gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      index = 1;
      for (final dx in [-20.0, -10.0, -10.0]) {
        await move(gesture, Offset(dx, 0), index++);
      }
      expect(lefts, 2);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('slow drag into trackpad cleans up on long-press end', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.standard,
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);
      const def = KeyBinding(action: KeyboardAction.space());
      await tester.pumpWidget(wrapGesture(controller: c, binding: def));
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      // Hold still past the long-press timeout first: dragging before that
      // would defeat the long-press recognizer via touch slop, so no
      // LongPressEnd would fire at all.
      await tester.pump(const Duration(milliseconds: 400));
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      expect(find.byType(AlternatePopup), findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
      // No space inserted, no longPress emitted, exactly one keyUp.
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyTap),
        isEmpty,
      );
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyLongPress),
        isEmpty,
      );
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyUp),
        hasLength(1),
      );
    });

    testWidgets('custom action long-press emits longPress', (tester) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.standard,
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);
      const def = KeyBinding(action: KeyboardAction.custom('copy'));
      await tester.pumpWidget(wrapGesture(controller: c, binding: def));
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyLongPress),
        hasLength(1),
      );
    });

    testWidgets('long-press is suppressed for control keys', (tester) async {
      const defs = [
        KeyBinding(action: KeyboardAction.shift()),
        KeyBinding(action: KeyboardAction.capsLock()),
        KeyBinding(action: KeyboardAction.modifier(ModifierType.ctrl)),
        KeyBinding(action: KeyboardAction.layerTo('symbols')),
        KeyBinding(action: KeyboardAction.layerMomentary('symbols')),
        KeyBinding(action: KeyboardAction.noop(), label: 'x'),
      ];
      for (final def in defs) {
        final events = <LayeredKeyboardEvent>[];
        final c = LayeredKeyboardController(
          keymap: UsEnKeymap.standard,
          onKeyEvent: events.add,
        );
        addTearDown(c.dispose);
        await tester.pumpWidget(wrapGesture(controller: c, binding: def));
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(KeyGestureHandler)),
        );
        await tester.pump(const Duration(milliseconds: 400));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(
          events.where((e) => e.type == LayeredKeyboardEventType.keyLongPress),
          isEmpty,
          reason: '${def.action}',
        );
      }
    });

    testWidgets('holding backspace shouldRepeat with haptic ticks', (
      tester,
    ) async {
      var shouldRepeat = 0;
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.standard,
        onKeyEvent: (event) {
          if (event.type == LayeredKeyboardEventType.keyRepeat) shouldRepeat++;
        },
      );
      addTearDown(c.dispose);
      await mockHaptics(() async {
        await tester.pumpWidget(
          wrapGesture(
            controller: c,
            binding: const KeyBinding(action: KeyboardAction.backspace()),
            enableHapticFeedback: true,
          ),
        );
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(KeyGestureHandler)),
        );
        await tester.pump(const Duration(milliseconds: 700));
        await gesture.up();
        await tester.pumpAndSettle();
      });
      expect(shouldRepeat, greaterThan(2));
    });

    testWidgets('holding arrow shouldRepeat with haptic ticks', (tester) async {
      var shouldRepeat = 0;
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.standard,
        onKeyEvent: (event) {
          if (event.type == LayeredKeyboardEventType.keyRepeat) shouldRepeat++;
        },
      );
      addTearDown(c.dispose);
      await mockHaptics(() async {
        await tester.pumpWidget(
          wrapGesture(
            controller: c,
            binding: const KeyBinding(action: KeyboardAction.arrowLeft()),
            enableHapticFeedback: true,
          ),
        );
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(KeyGestureHandler)),
        );
        await tester.pump(const Duration(milliseconds: 700));
        await gesture.up();
        await tester.pumpAndSettle();
      });
      expect(shouldRepeat, greaterThan(2));
    });

    testWidgets('space shouldRepeat when trackpad is disabled', (tester) async {
      var spaces = 0;
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.standard,
        onKeyEvent: (event) {
          if (event.type == LayeredKeyboardEventType.keyRepeat &&
              event.binding.action is SpaceAction) {
            spaces++;
          }
        },
      );
      addTearDown(c.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: LayeredKeyboardScope.internal(
                controller: c,
                theme: KeyboardTheme.materialLight,
                feedback: KeyboardFeedback.none,
                showPressPopups: false,
                enableFocusNavigation: false,
                scaleFactor: 1.0,
                pressedBindings: ValueNotifier<Set<KeyBinding>>(
                  const <KeyBinding>{},
                ),
                enableSpacebarTrackpad: false,
                child: KeyGestureHandler(
                  binding: const KeyBinding(action: KeyboardAction.space()),
                  controller: c,
                  theme: KeyboardTheme.materialLight,
                  scaleFactor: 1.0,
                  builder:
                      (
                        context,
                        isPressed,
                        isLongPressing,
                        highlightedIndex,
                        isHovered,
                        isSpacebarTrackpad,
                        slideProgress,
                      ) {
                        return Container(
                          width: 48,
                          height: 48,
                          color: isPressed ? Colors.blue : Colors.grey,
                        );
                      },
                ),
              ),
            ),
          ),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 700));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(spaces, greaterThan(0));
    });

    testWidgets('momentary key hold switches layer while held', (tester) async {
      final c = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(c.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: PopupOverlayManager(
                controller: c,
                child: KeyGestureHandler(
                  binding: const KeyBinding(
                    action: KeyboardAction.layerMomentary('symbols'),
                  ),
                  controller: c,
                  theme: KeyboardTheme.materialLight,
                  scaleFactor: 1.0,
                  builder:
                      (
                        context,
                        isPressed,
                        isLongPressing,
                        highlightedIndex,
                        isHovered,
                        isSpacebarTrackpad,
                        slideProgress,
                      ) {
                        return Container(
                          width: 48,
                          height: 48,
                          color: isPressed ? Colors.blue : Colors.grey,
                        );
                      },
                ),
              ),
            ),
          ),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump();
      expect(c.currentLayerName, 'symbols');
      await gesture.up();
      await tester.pump();
      expect(c.currentLayerName, 'default');
    });
  });

  group('PopupOverlayManager', () {
    Future<PopupOverlayManagerState> pumpManager(
      WidgetTester tester,
      LayeredKeyboardController controller,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PopupOverlayManager(
              controller: controller,
              child: const SizedBox(width: 100, height: 100),
            ),
          ),
        ),
      );
      await tester.pump();
      return tester.state<PopupOverlayManagerState>(
        find.byType(PopupOverlayManager),
      );
    }

    const owner = KeyBinding(action: KeyboardAction.character('a'));
    const otherOwner = KeyBinding(action: KeyboardAction.character('b'));
    const theme = KeyboardTheme(
      board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
      keyColor: Color(0xFFE0E0E0),
      keyPressedColor: Color(0xFFC0C0C0),
      textColor: Color(0xFF000000),
    );

    testWidgets('press show/hide with owner checks', (tester) async {
      final c = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(c.dispose);
      final manager = await pumpManager(tester, c);
      manager.showPressPopup(
        owner: owner,
        label: 'a',
        theme: theme,
        offset: Offset.zero,
        size: const Size(36, 52),
        scaleFactor: 1.0,
      );
      await tester.pump();
      expect(find.byType(KeyPopup), findsOneWidget);
      // Wrong owner cannot hide.
      manager.hidePressPopup(owner: otherOwner);
      await tester.pump();
      expect(find.byType(KeyPopup), findsOneWidget);
      // Same press again refreshes without duplicating.
      manager.showPressPopup(
        owner: owner,
        label: 'a',
        theme: theme,
        offset: Offset.zero,
        size: const Size(36, 52),
        scaleFactor: 1.0,
      );
      await tester.pump();
      expect(find.byType(KeyPopup), findsOneWidget);
      manager.hidePressPopup(owner: owner);
      await tester.pump();
      expect(find.byType(KeyPopup), findsNothing);
    });

    testWidgets('press with custom builder', (tester) async {
      final c = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(c.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PopupOverlayManager(
              controller: c,
              pressPopupBuilder: (context, details) {
                return Text('default:${details.label}');
              },
              child: const SizedBox(width: 100, height: 100),
            ),
          ),
        ),
      );
      await tester.pump();
      final manager = tester.state<PopupOverlayManagerState>(
        find.byType(PopupOverlayManager),
      );
      manager.showPressPopup(
        owner: owner,
        label: 'a',
        theme: theme,
        offset: Offset.zero,
        size: const Size(36, 52),
        scaleFactor: 1.0,
        builder: (context, details) {
          return Text('custom:${details.label}');
        },
      );
      await tester.pump();
      expect(find.text('custom:a'), findsOneWidget);
      manager.hidePressPopup(owner: owner);
      await tester.pump();
      // Manager-level builder applies when no per-show builder given.
      manager.showPressPopup(
        owner: owner,
        label: 'b',
        theme: theme,
        offset: Offset.zero,
        size: const Size(36, 52),
        scaleFactor: 1.0,
      );
      await tester.pump();
      expect(find.text('default:b'), findsOneWidget);
      manager.hidePressPopup(owner: owner);
      await tester.pump();
    });

    testWidgets('single alternate does not dim, multiple do', (tester) async {
      final c = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(c.dispose);
      final manager = await pumpManager(tester, c);
      const one = [
        KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
      ];
      manager.showAlternatePopup(
        owner: owner,
        alternates: one,
        highlightedIndex: 0,
        theme: theme,
        offset: Offset.zero,
        size: const Size(36, 52),
        scaleFactor: 1.0,
        isUpperCase: false,
      );
      await tester.pump();
      expect(find.byType(AlternatePopup), findsOneWidget);
      expect(KeyboardRuntime.of(c).shouldDim, isFalse);
      manager.hideAlternatePopup(owner: owner);
      await tester.pump();

      const two = [
        KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
        KeyAlternate(action: KeyboardAction.character('2'), label: '2'),
      ];
      manager.showAlternatePopup(
        owner: owner,
        alternates: two,
        highlightedIndex: 0,
        theme: theme,
        offset: Offset.zero,
        size: const Size(36, 52),
        scaleFactor: 1.0,
        isUpperCase: false,
      );
      await tester.pump();
      expect(KeyboardRuntime.of(c).shouldDim, isTrue);
      // Non-owner hide is ignored.
      manager.hideAlternatePopup(owner: otherOwner);
      await tester.pump();
      expect(KeyboardRuntime.of(c).shouldDim, isTrue);
      manager.hideAlternatePopup(owner: owner);
      await tester.pump();
      expect(KeyboardRuntime.of(c).shouldDim, isFalse);
    });

    testWidgets('alternate takes precedence, press returns after', (
      tester,
    ) async {
      final c = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(c.dispose);
      final manager = await pumpManager(tester, c);
      manager.showPressPopup(
        owner: owner,
        label: 'a',
        theme: theme,
        offset: Offset.zero,
        size: const Size(36, 52),
        scaleFactor: 1.0,
      );
      await tester.pump();
      expect(find.byType(KeyPopup), findsOneWidget);
      const alternates = [
        KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
        KeyAlternate(action: KeyboardAction.character('2'), label: '2'),
      ];
      manager.showAlternatePopup(
        owner: owner,
        alternates: alternates,
        highlightedIndex: 0,
        theme: theme,
        offset: Offset.zero,
        size: const Size(36, 52),
        scaleFactor: 1.0,
        isUpperCase: false,
      );
      await tester.pump();
      expect(find.byType(AlternatePopup), findsOneWidget);
      expect(find.byType(KeyPopup), findsNothing);
      // Same-index update is a no-op.
      manager.updateAlternateHighlight(owner: owner, highlightedIndex: 0);
      await tester.pump();
      // Non-owner update is ignored.
      manager.updateAlternateHighlight(owner: otherOwner, highlightedIndex: 1);
      await tester.pump();
      expect(find.byType(AlternatePopup), findsOneWidget);
      manager.updateAlternateHighlight(owner: owner, highlightedIndex: 1);
      await tester.pump();
      manager.hideAlternatePopup(owner: owner);
      await tester.pump();
      expect(find.byType(KeyPopup), findsOneWidget);
      expect(find.byType(AlternatePopup), findsNothing);
    });

    testWidgets('dispose with active dim resets dimming', (tester) async {
      final c = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(c.dispose);
      await pumpManager(tester, c);
      final manager = tester.state<PopupOverlayManagerState>(
        find.byType(PopupOverlayManager),
      );
      const alternates = [
        KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
        KeyAlternate(action: KeyboardAction.character('2'), label: '2'),
      ];
      manager.showAlternatePopup(
        owner: owner,
        alternates: alternates,
        highlightedIndex: 0,
        theme: theme,
        offset: Offset.zero,
        size: const Size(36, 52),
        scaleFactor: 1.0,
        isUpperCase: false,
      );
      await tester.pump();
      expect(KeyboardRuntime.of(c).shouldDim, isTrue);
      await tester.pumpWidget(Container());
      expect(KeyboardRuntime.of(c).shouldDim, isFalse);
    });

    testWidgets('no overlay aborts show gracefully', (tester) async {
      final c = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(c.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: PopupOverlayManager(
            controller: c,
            child: const SizedBox(width: 100, height: 100),
          ),
        ),
      );
      final manager = tester.state<PopupOverlayManagerState>(
        find.byType(PopupOverlayManager),
      );
      manager.showPressPopup(
        owner: owner,
        label: 'a',
        theme: theme,
        offset: Offset.zero,
        size: const Size(36, 52),
        scaleFactor: 1.0,
      );
      await tester.pump();
      expect(find.byType(KeyPopup), findsNothing);
      // of() throws without a manager in scope.
      expect(
        () => PopupOverlayController.of(
          tester.element(find.byType(Directionality)),
        ),
        throwsAssertionError,
      );
    });

    testWidgets('disposed controller fails dim counting safely', (
      tester,
    ) async {
      var c = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      await pumpManager(tester, c);
      var manager = tester.state<PopupOverlayManagerState>(
        find.byType(PopupOverlayManager),
      );
      const two = [
        KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
        KeyAlternate(action: KeyboardAction.character('2'), label: '2'),
      ];
      // Disposing first makes incrementDimmedPopupCount throw inside the
      // manager, which must be caught without crashing.
      c.dispose();
      manager.showAlternatePopup(
        owner: owner,
        alternates: two,
        highlightedIndex: 0,
        theme: theme,
        offset: Offset.zero,
        size: const Size(36, 52),
        scaleFactor: 1.0,
        isUpperCase: false,
      );
      await tester.pump();
      expect(find.byType(AlternatePopup), findsOneWidget);
      // Fresh controller for the hide path: show with dim, dispose, then
      // hide hits the decrement catch. No addTearDown: disposed mid-test.
      c = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      await pumpManager(tester, c);
      manager = tester.state<PopupOverlayManagerState>(
        find.byType(PopupOverlayManager),
      );
      manager.showAlternatePopup(
        owner: owner,
        alternates: two,
        highlightedIndex: 0,
        theme: theme,
        offset: Offset.zero,
        size: const Size(36, 52),
        scaleFactor: 1.0,
        isUpperCase: false,
      );
      await tester.pump();
      expect(KeyboardRuntime.of(c).shouldDim, isTrue);
      c.dispose();
      manager.hideAlternatePopup(owner: owner);
      await tester.pump();
      expect(find.byType(AlternatePopup), findsNothing);
    });
  });

  group('Key visual states', () {
    Keymap modifierKeymap() => Keymap(
      name: 'modifier',
      defaultLayerName: 'default',
      layers: [
        KeyboardLayer.rows('default', [
          [
            const KeyBinding(
              action: KeyboardAction.modifier(ModifierType.ctrl),
              label: 'Ctrl',
            ),
            const KeyBinding(action: KeyboardAction.character('a'), label: 'a'),
          ],
        ]),
      ],
    );

    testWidgets('active modifier highlights its key', (tester) async {
      final c = LayeredKeyboardController(keymap: modifierKeymap());
      addTearDown(c.dispose);
      await pumpKeyboard(tester, controller: c);
      await tester.pumpAndSettle();
      KeyboardRuntime.of(c).tapBinding(
        const KeyBinding(action: KeyboardAction.modifier(ModifierType.ctrl)),
      );
      await tester.pump();
      expect(c.isModifierActive(ModifierType.ctrl), isTrue);
    });

    testWidgets('hover falls back without hoverColor', (tester) async {
      const theme = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
      );
      final c = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(c.dispose);
      await pumpKeyboard(tester, controller: c, theme: theme);
      await tester.pumpAndSettle();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: tester.getCenter(find.text('a').first));
      await mouse.moveTo(tester.getCenter(find.text('a').first));
      await tester.pump();
      await mouse.moveTo(const Offset(5, 5));
      await tester.pump();
    });

    testWidgets('actionIconColor fallback when absent', (tester) async {
      const theme = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
      );
      final c = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(c.dispose);
      await pumpKeyboard(tester, controller: c, theme: theme);
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.byIcon(KeyboardIcons.backspace).first),
      );
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });
}
