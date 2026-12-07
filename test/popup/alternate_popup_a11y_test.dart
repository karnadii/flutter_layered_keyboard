import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/src/popup/alternate_popup.dart';
import 'package:flutter_layered_keyboard/src/popup/key_popup.dart';
import 'package:flutter_layered_keyboard/src/popup/popup_container.dart';
import 'package:flutter_layered_keyboard/src/popup/popup_geometry.dart';
import 'package:flutter_layered_keyboard/src/popup/popup_overlay_manager.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Accessibility and motion of the popups.
///
/// The popups render inside an [AnimatedPopupShell], which returns a
/// [Positioned] widget, so each pump supplies a [Stack] ancestor. A local
/// [MediaQuery] supplies deterministic screen geometry and lets the tests
/// control the text scaler / disableAnimations flags.
void main() {
  const theme = KeyboardTheme(
    backgroundColor: Color(0xFFFFFFFF),
    keyColor: Color(0xFFE0E0E0),
    keyPressedColor: Color(0xFFC0C0C0),
    textColor: Color(0xFF000000),
  );

  const keyOffset = Offset(400.0, 500.0);
  const keySize = Size(36.0, 52.0);

  Widget wrap(
    Widget child, {
    MediaQueryData media = const MediaQueryData(size: Size(400, 800)),
  }) {
    return MaterialApp(
      home: MediaQuery(
        data: media,
        child: Scaffold(body: Stack(children: [child])),
      ),
    );
  }

  AlternatePopup buildAlternatePopup({
    KeyboardTheme popupTheme = theme,
    ValueChanged<int>? onAlternateSelected,
  }) {
    return AlternatePopup(
      alternates: const [
        KeyAlternate(
          action: KeyboardAction.character('a'),
          label: 'Alpha',
          semanticLabel: 'Alpha option',
          icon: Icons.check,
        ),
        KeyAlternate(
          action: KeyboardAction.character('b'),
          label: 'Beta',
          semanticLabel: 'Beta option',
        ),
      ],
      highlightedIndex: 0,
      theme: popupTheme,
      keyGlobalOffset: keyOffset,
      keySize: keySize,
      onAlternateSelected: onAlternateSelected,
    );
  }

  group('AlternatePopup accessibility', () {
    testWidgets('alternate icon is rendered as an Icon', (tester) async {
      await tester.pumpWidget(wrap(buildAlternatePopup()));

      expect(find.byIcon(Icons.check), findsOneWidget);
    });

    testWidgets('each alternate exposes a button Semantics node with a '
        'readable label', (tester) async {
      await tester.pumpWidget(wrap(buildAlternatePopup()));
      // The shell's entrance animation starts at opacity 0, which hides the
      // subtree from semantics until it completes.
      await tester.pumpAndSettle();

      final buttons = find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.button == true,
      );
      expect(buttons, findsNWidgets(2));

      final handle = tester.ensureSemantics();
      expect(find.semantics.byLabel('Alpha option'), findsOneWidget);
      expect(find.semantics.byLabel('Beta option'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('tapping a button selects the alternate via the optional '
        'callback', (tester) async {
      final selected = <int>[];
      await tester.pumpWidget(
        wrap(buildAlternatePopup(onAlternateSelected: selected.add)),
      );
      await tester.pumpAndSettle();
      final handle = tester.ensureSemantics();

      tester.semantics.performAction(
        find.semantics.byLabel('Beta option'),
        SemanticsAction.tap,
      );
      await tester.pump();
      expect(selected, [1]);

      tester.semantics.performAction(
        find.semantics.byLabel('Alpha option'),
        SemanticsAction.tap,
      );
      await tester.pump();
      expect(selected, [1, 0]);
      handle.dispose();
    });

    testWidgets('labels use FittedBox and do not overflow at 2x text '
        'scaling', (tester) async {
      await tester.pumpWidget(
        wrap(
          buildAlternatePopup(),
          media: const MediaQueryData(
            size: Size(400, 800),
            textScaler: TextScaler.linear(2.0),
          ),
        ),
      );

      expect(
        find.byWidgetPredicate(
          (widget) => widget is FittedBox && widget.fit == BoxFit.scaleDown,
        ),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('KeyboardPopupTheme.textStyle is honored by alternate labels', (
      tester,
    ) async {
      const themed = KeyboardTheme(
        backgroundColor: Color(0xFFFFFFFF),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
        popup: KeyboardPopupTheme(
          textStyle: TextStyle(
            fontFamily: 'TestFont',
            fontSize: 11,
            fontWeight: FontWeight.w200,
          ),
        ),
      );
      // Text-only alternates so both labels can be inspected as [Text]s.
      await tester.pumpWidget(
        wrap(
          const AlternatePopup(
            alternates: [
              KeyAlternate(
                action: KeyboardAction.character('a'),
                label: 'Alpha',
                semanticLabel: 'Alpha option',
              ),
              KeyAlternate(
                action: KeyboardAction.character('b'),
                label: 'Beta',
                semanticLabel: 'Beta option',
              ),
            ],
            highlightedIndex: 0,
            theme: themed,
            keyGlobalOffset: keyOffset,
            keySize: keySize,
          ),
        ),
      );

      Text labelStyleFor(String text) => tester.widget<Text>(find.text(text));

      // Alpha is highlighted: size/weight are merged in for that state, but
      // the themed family and resolved color are preserved.
      final highlighted = labelStyleFor('Alpha').style!;
      expect(highlighted.fontFamily, 'TestFont');
      expect(highlighted.fontWeight, FontWeight.bold);
      expect(highlighted.color, const Color(0xFF000000));

      // Beta is not highlighted: the themed size/weight are used as-is.
      final normal = labelStyleFor('Beta').style!;
      expect(normal.fontFamily, 'TestFont');
      expect(normal.fontSize, 11);
      expect(normal.fontWeight, FontWeight.w200);
      expect(normal.color, const Color(0xFF000000));
    });
  });

  group('theme fields reach popup rendering', () {
    testWidgets('AlternatePopup uses KeyboardPopupTheme.borderRadius', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          AlternatePopup(
            alternates: const [
              KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
            ],
            highlightedIndex: 0,
            theme: theme.copyWith(
              popup: const KeyboardPopupTheme(
                borderRadius: BorderRadius.all(Radius.circular(4)),
              ),
            ),
            keyGlobalOffset: keyOffset,
            keySize: keySize,
          ),
        ),
      );

      final container = tester.widget<PopupContainer>(
        find.byType(PopupContainer),
      );
      expect(
        container.borderRadius,
        const BorderRadius.all(Radius.circular(4)),
      );
    });

    testWidgets('AlternatePopup keeps the exact computed radius when silent', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          const AlternatePopup(
            alternates: [
              KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
            ],
            highlightedIndex: 0,
            theme: theme,
            keyGlobalOffset: keyOffset,
            keySize: keySize,
          ),
        ),
      );

      final geometry = PopupGeometry(
        keySize: keySize,
        keyGlobalOffset: keyOffset,
        screenWidth: 400,
        screenHeight: 800,
        itemCount: 1,
      );
      final selectionRadius = ((geometry.itemSize - 8.0) / 2) * 1.15;
      final container = tester.widget<PopupContainer>(
        find.byType(PopupContainer),
      );
      expect(
        container.borderRadius,
        BorderRadius.circular(selectionRadius + geometry.popupPadding),
      );
    });

    testWidgets('focus highlight from the keyboard scope reaches the popup', (
      tester,
    ) async {
      final themed = theme.copyWith(
        popup: const KeyboardPopupTheme(highlightColor: Color(0xFF111111)),
        focus: const KeyboardFocusTheme(highlightColor: Color(0xFF222222)),
      );
      final controller = LayeredKeyboardController(
        keymap: const KeyboardKeymap(
          name: 'focus-highlight',
          defaultLayerName: 'default',
          layers: {
            'default': KeyboardLayer(
              name: 'default',
              rows: [
                [
                  KeyDefinition(
                    action: KeyboardAction.character('e'),
                    label: 'e',
                    alternates: [
                      KeyAlternate(
                        action: KeyboardAction.character('1'),
                        label: '1',
                      ),
                    ],
                  ),
                ],
              ],
            ),
          },
        ),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              theme: themed,
              enableFocusNavigation: true,
              feedback: KeyboardFeedback.none,
              showPressPopups: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final handle = tester.ensureSemantics();

      tester.semantics.longPress(find.semantics.byLabel('e'));
      await tester.pumpAndSettle();
      expect(find.byType(AlternatePopup), findsOneWidget);

      final highlighted = tester.widget<Container>(
        find.descendant(
          of: find.byKey(const Key('alternate_0')),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Container &&
                widget.decoration is BoxDecoration &&
                (widget.decoration! as BoxDecoration).shape == BoxShape.circle,
          ),
        ),
      );
      expect(
        (highlighted.decoration! as BoxDecoration).color,
        const Color(0xFF222222),
        reason: 'focus highlight must win for a focusable popup',
      );
      handle.dispose();
    });
  });

  testWidgets('pointer-opened focusable popup uses focus highlight', (
    tester,
  ) async {
    Future<Color> highlightFor(bool focusable) async {
      final themed = theme.copyWith(
        popup: const KeyboardPopupTheme(highlightColor: Color(0xFF111111)),
        focus: const KeyboardFocusTheme(highlightColor: Color(0xFF222222)),
      );
      final controller = LayeredKeyboardController(
        keymap: const KeyboardKeymap(
          name: 'pointer-focus',
          defaultLayerName: 'default',
          layers: {
            'default': KeyboardLayer(
              name: 'default',
              rows: [
                [
                  KeyDefinition(
                    action: KeyboardAction.character('e'),
                    label: 'e',
                    alternates: [
                      KeyAlternate(
                        action: KeyboardAction.character('1'),
                        label: '1',
                      ),
                    ],
                  ),
                ],
              ],
            ),
          },
        ),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              theme: themed,
              enableFocusNavigation: focusable,
              feedback: KeyboardFeedback.none,
              showPressPopups: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('e')),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlternatePopup), findsOneWidget);
      final highlighted = tester.widget<Container>(
        find.descendant(
          of: find.byKey(const Key('alternate_0')),
          matching: find.byWidgetPredicate(
            (w) =>
                w is Container &&
                w.decoration is BoxDecoration &&
                (w.decoration! as BoxDecoration).shape == BoxShape.circle,
          ),
        ),
      );
      final color = (highlighted.decoration! as BoxDecoration).color!;
      await gesture.up();
      await tester.pumpAndSettle();
      return color;
    }

    expect(await highlightFor(true), const Color(0xFF222222));
    expect(await highlightFor(false), const Color(0xFF111111));
  });

  group('uppercase labels follow the inserted text', () {
    testWidgets('character corner hint uppercases after shift', (tester) async {
      final controller = LayeredKeyboardController(
        keymap: const KeyboardKeymap(
          name: 'hint-character',
          defaultLayerName: 'default',
          layers: {
            'default': KeyboardLayer(
              name: 'default',
              rows: [
                [
                  KeyDefinition(
                    action: KeyboardAction.character('e'),
                    label: 'e',
                    alternates: [
                      KeyAlternate(
                        action: KeyboardAction.character('é'),
                        label: 'é',
                      ),
                    ],
                  ),
                ],
              ],
            ),
          },
        ),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: LayeredKeyboard(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();
      controller.tapKey(const KeyDefinition(action: KeyboardAction.shift()));
      await tester.pumpAndSettle();

      expect(controller.isUpperCase, isTrue);
      expect(find.text('É'), findsOneWidget);
      expect(find.text('é'), findsNothing);
    });

    testWidgets('character alternate uppercases display and semantics; '
        'macro alternate does not', (tester) async {
      await tester.pumpWidget(
        wrap(
          const AlternatePopup(
            alternates: [
              KeyAlternate(action: KeyboardAction.character('é'), label: 'é'),
              KeyAlternate(
                action: KeyboardAction.macro('gmail.com'),
                label: 'gmail.com',
              ),
            ],
            highlightedIndex: 0,
            theme: theme,
            keyGlobalOffset: keyOffset,
            keySize: keySize,
            isUpperCase: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('É'), findsOneWidget);
      expect(find.text('é'), findsNothing);
      expect(find.text('gmail.com'), findsOneWidget);
      expect(find.text('GMAIL.COM'), findsNothing);

      final handle = tester.ensureSemantics();
      expect(find.semantics.byLabel('É'), findsOneWidget);
      expect(find.semantics.byLabel('gmail.com'), findsOneWidget);
      expect(find.semantics.byLabel('GMAIL.COM'), findsNothing);
      handle.dispose();
    });

    testWidgets('key-face corner hint keeps a macro alternate lowercase', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: const KeyboardKeymap(
          name: 'hint',
          defaultLayerName: 'default',
          layers: {
            'default': KeyboardLayer(
              name: 'default',
              rows: [
                [
                  KeyDefinition(
                    action: KeyboardAction.character('e'),
                    label: 'e',
                    alternates: [
                      KeyAlternate(
                        action: KeyboardAction.macro('gmail.com'),
                        label: 'gmail.com',
                      ),
                    ],
                  ),
                ],
              ],
            ),
          },
        ),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: LayeredKeyboard(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();
      controller.tapKey(const KeyDefinition(action: KeyboardAction.shift()));
      await tester.pumpAndSettle();

      expect(find.text('gmail.com'), findsOneWidget);
      expect(find.text('GMAIL.COM'), findsNothing);
    });

    testWidgets('explicit semantic labels are never uppercased', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          const AlternatePopup(
            alternates: [
              KeyAlternate(
                action: KeyboardAction.character('é'),
                label: 'é',
                semanticLabel: 'accented e',
              ),
            ],
            highlightedIndex: 0,
            theme: theme,
            keyGlobalOffset: keyOffset,
            keySize: keySize,
            isUpperCase: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('É'), findsOneWidget);
      final handle = tester.ensureSemantics();
      expect(find.semantics.byLabel('accented e'), findsOneWidget);
      handle.dispose();
    });
  });

  group('KeyPopup accessibility and scaling', () {
    testWidgets('label uses FittedBox with scaleDown', (tester) async {
      await tester.pumpWidget(
        wrap(
          const KeyPopup(
            label: 'A',
            theme: theme,
            keyGlobalOffset: keyOffset,
            keySize: keySize,
          ),
        ),
      );

      expect(
        find.byWidgetPredicate(
          (widget) => widget is FittedBox && widget.fit == BoxFit.scaleDown,
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'KeyboardPopupTheme.textStyle font size is honored by the label',
      (tester) async {
        const themed = KeyboardTheme(
          backgroundColor: Color(0xFFFFFFFF),
          keyColor: Color(0xFFE0E0E0),
          keyPressedColor: Color(0xFFC0C0C0),
          textColor: Color(0xFF000000),
          popup: KeyboardPopupTheme(textStyle: TextStyle(fontSize: 11)),
        );
        await tester.pumpWidget(
          wrap(
            const KeyPopup(
              label: 'A',
              theme: themed,
              keyGlobalOffset: keyOffset,
              keySize: keySize,
            ),
          ),
        );

        final style = tester
            .widget<DefaultTextStyle>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is DefaultTextStyle && widget.style.fontSize == 11,
              ),
            )
            .style;
        expect(style.fontSize, 11);
        // The Text itself stays style-less so it inherits the resolved style.
        expect(tester.widget<Text>(find.text('A')).style, isNull);
      },
    );
  });

  group('overlay lifecycle and dim balance', () {
    testWidgets('replacing a large alternate popup with a one-item popup '
        'releases dim', (tester) async {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );
      addTearDown(controller.dispose);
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
      final manager = tester.state<PopupOverlayManagerState>(
        find.byType(PopupOverlayManager),
      );
      const owner = KeyDefinition(action: KeyboardAction.character('e'));
      final many = List<KeyAlternate>.generate(
        5,
        (i) =>
            KeyAlternate(action: KeyboardAction.character('$i'), label: '$i'),
      );
      manager.showAlternatePopup(
        owner: owner,
        alternates: many,
        highlightedIndex: 0,
        theme: theme,
        offset: keyOffset,
        size: keySize,
        scaleFactor: 1.0,
        isUpperCase: false,
      );
      await tester.pumpAndSettle();
      expect(controller.shouldDim, isTrue);

      manager.showAlternatePopup(
        owner: owner,
        alternates: const [
          KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
        ],
        highlightedIndex: 0,
        theme: theme,
        offset: keyOffset,
        size: keySize,
        scaleFactor: 1.0,
        isUpperCase: false,
      );
      await tester.pumpAndSettle();

      expect(controller.shouldDim, isFalse);
      expect(find.byType(AlternatePopup), findsOneWidget);
    });

    testWidgets('semantic dismiss barrier closes the popup without a tap', (
      tester,
    ) async {
      final taps = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: taps.add,
      );
      addTearDown(controller.dispose);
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
      final manager = tester.state<PopupOverlayManagerState>(
        find.byType(PopupOverlayManager),
      );
      const owner = KeyDefinition(action: KeyboardAction.character('e'));
      manager.showAlternatePopup(
        owner: owner,
        alternates: const [
          KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
        ],
        highlightedIndex: 0,
        theme: theme,
        offset: keyOffset,
        size: keySize,
        scaleFactor: 1.0,
        isUpperCase: false,
        showDismissBarrier: true,
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlternatePopup), findsOneWidget);

      await tester.tap(find.byKey(const Key('alternate-dismiss')));
      await tester.pumpAndSettle();

      expect(find.byType(AlternatePopup), findsNothing);
      expect(taps, isEmpty, reason: 'dismissing must not insert text');
    });
  });

  group('semantic popup lifecycle end-to-end', () {
    testWidgets('semantic long-press opens a dismissible popup with no tap', (
      tester,
    ) async {
      final taps = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: const KeyboardKeymap(
          name: 'semantic',
          defaultLayerName: 'default',
          layers: {
            'default': KeyboardLayer(
              name: 'default',
              rows: [
                [
                  KeyDefinition(
                    action: KeyboardAction.character('e'),
                    label: 'e',
                    alternates: [
                      KeyAlternate(
                        action: KeyboardAction.character('1'),
                        label: '1',
                      ),
                      KeyAlternate(
                        action: KeyboardAction.character('2'),
                        label: '2',
                      ),
                    ],
                  ),
                ],
              ],
            ),
          },
        ),
        onKeyEvent: taps.add,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              feedback: KeyboardFeedback.none,
              showPressPopups: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final handle = tester.ensureSemantics();

      tester.semantics.longPress(find.semantics.byLabel('e'));
      await tester.pumpAndSettle();

      expect(find.byType(AlternatePopup), findsOneWidget);
      expect(find.byKey(const Key('alternate-dismiss')), findsOneWidget);
      expect(find.semantics.byLabel('Dismiss alternates'), findsOneWidget);

      tester.semantics.tap(find.semantics.byLabel('Dismiss alternates'));
      await tester.pumpAndSettle();

      expect(find.byType(AlternatePopup), findsNothing);
      expect(taps, isEmpty, reason: 'cancel must not select an alternate');
      handle.dispose();
    });
  });

  testWidgets('dismiss barrier covers the screen and items remain tappable', (
    tester,
  ) async {
    final selected = <int>[];
    final controller = LayeredKeyboardController(
      keymap: const KeyboardKeymap(
        name: 'barrier',
        defaultLayerName: 'default',
        layers: {
          'default': KeyboardLayer(
            name: 'default',
            rows: [
              [
                KeyDefinition(
                  action: KeyboardAction.character('e'),
                  label: 'e',
                  alternates: [
                    KeyAlternate(
                      action: KeyboardAction.character('1'),
                      label: '1',
                    ),
                    KeyAlternate(
                      action: KeyboardAction.character('2'),
                      label: '2',
                    ),
                  ],
                ),
              ],
            ],
          ),
        },
      ),
    );
    addTearDown(controller.dispose);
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
    final manager = tester.state<PopupOverlayManagerState>(
      find.byType(PopupOverlayManager),
    );
    manager.showAlternatePopup(
      owner: const KeyDefinition(action: KeyboardAction.character('e')),
      alternates: const [
        KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
        KeyAlternate(action: KeyboardAction.character('2'), label: '2'),
      ],
      highlightedIndex: 0,
      theme: theme,
      offset: keyOffset,
      size: keySize,
      scaleFactor: 1.0,
      isUpperCase: false,
      showDismissBarrier: true,
      onAlternateSelected: selected.add,
    );
    await tester.pumpAndSettle();

    final barrier = tester.getRect(find.byKey(const Key('alternate-dismiss')));
    final screen = MediaQuery.sizeOf(
      tester.element(find.byType(AlternatePopup)),
    );
    expect(barrier.size, screen, reason: 'barrier must cover the screen');

    // Items are later in the Stack, so they win over the barrier beneath.
    await tester.tap(find.byKey(const Key('alternate_1')));
    await tester.pumpAndSettle();
    expect(selected, [1], reason: 'the item must win over the barrier beneath');
  });

  group('Popup motion respects MediaQuery.disableAnimations', () {
    testWidgets('alternate popup uses zero duration when animations are '
        'disabled', (tester) async {
      await tester.pumpWidget(
        wrap(
          buildAlternatePopup(),
          media: const MediaQueryData(
            size: Size(400, 800),
            disableAnimations: true,
          ),
        ),
      );

      final tween = tester.widget<TweenAnimationBuilder<double>>(
        find.byWidgetPredicate((widget) => widget is TweenAnimationBuilder),
      );
      expect(tween.duration, Duration.zero);
    });

    testWidgets('alternate popup keeps 180ms when animations are enabled', (
      tester,
    ) async {
      await tester.pumpWidget(wrap(buildAlternatePopup()));

      final tween = tester.widget<TweenAnimationBuilder<double>>(
        find.byWidgetPredicate((widget) => widget is TweenAnimationBuilder),
      );
      expect(tween.duration, const Duration(milliseconds: 180));
    });

    testWidgets('key popup uses zero duration when animations are disabled', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          const KeyPopup(
            label: 'A',
            theme: theme,
            keyGlobalOffset: keyOffset,
            keySize: keySize,
          ),
          media: const MediaQueryData(
            size: Size(400, 800),
            disableAnimations: true,
          ),
        ),
      );

      final tween = tester.widget<TweenAnimationBuilder<double>>(
        find.byWidgetPredicate((widget) => widget is TweenAnimationBuilder),
      );
      expect(tween.duration, Duration.zero);
    });
  });

  group('accessible alternate selection end-to-end', () {
    const alternateOwner = KeyDefinition(
      action: KeyboardAction.character('a'),
      label: 'a',
      alternates: [
        KeyAlternate(
          action: KeyboardAction.character('1'),
          label: 'One',
          semanticLabel: 'One option',
        ),
        KeyAlternate(
          action: KeyboardAction.character('2'),
          label: 'Two',
          semanticLabel: 'Two option',
        ),
      ],
    );

    /// Pumps a real overlay manager, opens [alternateOwner]'s alternate popup,
    /// and returns the controller's key-tap events.
    Future<List<LayeredKeyboardEvent>> pumpManagerWithAlternates(
      WidgetTester tester,
    ) async {
      final taps = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: (event) {
          if (event.type == LayeredKeyboardEventType.keyTap) taps.add(event);
        },
      );
      addTearDown(controller.dispose);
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
      final manager = tester.state<PopupOverlayManagerState>(
        find.byType(PopupOverlayManager),
      );
      manager.showAlternatePopup(
        owner: alternateOwner,
        alternates: alternateOwner.alternates,
        highlightedIndex: 0,
        theme: theme,
        offset: keyOffset,
        size: keySize,
        scaleFactor: 1.0,
        isUpperCase: false,
      );
      // Let the shell's entrance animation finish so the items are hittable.
      await tester.pumpAndSettle();
      expect(find.byType(AlternatePopup), findsOneWidget);
      return taps;
    }

    testWidgets('pointer tap selects the alternate and dismisses the popup', (
      tester,
    ) async {
      final taps = await pumpManagerWithAlternates(tester);

      await tester.tap(find.text('Two'));
      await tester.pumpAndSettle();

      expect(taps, hasLength(1));
      expect(taps.single.key, alternateOwner);
      expect(taps.single.alternate, alternateOwner.alternates[1]);
      expect(find.byType(AlternatePopup), findsNothing);
    });

    testWidgets('semantics tap selects the alternate and dismisses the popup', (
      tester,
    ) async {
      final taps = await pumpManagerWithAlternates(tester);
      final handle = tester.ensureSemantics();

      tester.semantics.tap(find.semantics.byLabel('Two option'));
      await tester.pumpAndSettle();

      expect(taps, hasLength(1));
      expect(taps.single.key, alternateOwner);
      expect(taps.single.alternate, alternateOwner.alternates[1]);
      expect(find.byType(AlternatePopup), findsNothing);
      handle.dispose();
    });
  });

  group('callback propagation and focus highlight', () {
    test('press popup data carries no alternate callback', () {
      const data = PopupOverlayData.press(
        label: 'a',
        theme: theme,
        offset: Offset.zero,
        size: keySize,
        scaleFactor: 1.0,
      );
      expect(data.onAlternateSelected, isNull);
    });

    testWidgets('custom callback is forwarded through the controller and '
        'survives a highlight update', (tester) async {
      final selected = <int>[];
      final taps = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: (event) {
          if (event.type == LayeredKeyboardEventType.keyTap) taps.add(event);
        },
      );
      addTearDown(controller.dispose);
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

      const owner = KeyDefinition(
        action: KeyboardAction.character('a'),
        alternates: [
          KeyAlternate(action: KeyboardAction.character('1'), label: 'One'),
          KeyAlternate(action: KeyboardAction.character('2'), label: 'Two'),
        ],
      );
      tester
          .widget<PopupOverlayController>(find.byType(PopupOverlayController))
          .showAlternatePopup(
            owner: owner,
            alternates: owner.alternates,
            highlightedIndex: 0,
            theme: theme,
            offset: keyOffset,
            size: keySize,
            scaleFactor: 1.0,
            isUpperCase: false,
            onAlternateSelected: selected.add,
          );
      await tester.pumpAndSettle();

      // Changing the highlight rebuilds the data via copyWith, which must
      // preserve the caller's callback.
      final manager = tester.state<PopupOverlayManagerState>(
        find.byType(PopupOverlayManager),
      );
      manager.updateAlternateHighlight(owner: owner, highlightedIndex: 1);
      await tester.pump();

      await tester.tap(find.byKey(const Key('alternate_1')));
      await tester.pump();

      // A custom callback replaces the default (no controller key tap).
      expect(selected, [1]);
      expect(taps, isEmpty);
    });

    testWidgets(
      'enableFocusNavigation chooses the focus highlight color, default '
      'chooses the popup highlight color',
      (tester) async {
        const themed = KeyboardTheme(
          backgroundColor: Color(0xFFFFFFFF),
          keyColor: Color(0xFFE0E0E0),
          keyPressedColor: Color(0xFFC0C0C0),
          textColor: Color(0xFF000000),
          popup: KeyboardPopupTheme(highlightColor: Color(0xFF111111)),
          focus: KeyboardFocusTheme(highlightColor: Color(0xFF222222)),
        );

        Widget buildPopup({required bool enableFocusNavigation}) {
          return wrap(
            AlternatePopup(
              alternates: const [
                KeyAlternate(
                  action: KeyboardAction.character('1'),
                  label: 'One',
                ),
              ],
              highlightedIndex: 0,
              theme: themed,
              keyGlobalOffset: keyOffset,
              keySize: keySize,
              enableFocusNavigation: enableFocusNavigation,
            ),
          );
        }

        Color highlightedColor() {
          final container = tester.widget<Container>(
            find.descendant(
              of: find.byKey(const Key('alternate_0')),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is Container &&
                    widget.decoration is BoxDecoration &&
                    (widget.decoration! as BoxDecoration).shape ==
                        BoxShape.circle,
              ),
            ),
          );
          return (container.decoration! as BoxDecoration).color!;
        }

        await tester.pumpWidget(buildPopup(enableFocusNavigation: true));
        await tester.pumpAndSettle();
        expect(highlightedColor(), const Color(0xFF222222));

        await tester.pumpWidget(buildPopup(enableFocusNavigation: false));
        await tester.pumpAndSettle();
        expect(highlightedColor(), const Color(0xFF111111));
      },
    );
  });
}
