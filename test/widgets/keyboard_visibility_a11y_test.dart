import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/keyboard_row.dart';
import 'package:flutter_layered_keyboard/src/widgets/keyboard_announcement.dart'
    as vk_a11y;

/// Hidden-keyboard semantics/hit-testing/focus removal,
/// state announcements, reduce-motion handling, modifier-bar space
/// reservation, and semantic-label-builder pass-through.
void main() {
  LayeredKeyboardController createController({
    ValueChanged<LayeredKeyboardEvent>? onKeyEvent,
  }) {
    final c = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
      onKeyEvent: onKeyEvent,
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<void> pumpKeyboard(
    WidgetTester tester, {
    required LayeredKeyboardController controller,
    bool isVisible = true,
    bool showModifierBar = false,
    bool enableFocusNavigation = false,
    KeySemanticLabelBuilder? semanticLabelBuilder,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LayeredKeyboard(
            controller: controller,
            theme: KeyboardThemes.gboardLight,
            isVisible: isVisible,
            modifierBar: showModifierBar ? const ModifierIndicatorBar() : null,
            enableFocusNavigation: enableFocusNavigation,
            showPressPopups: false,
            feedback: KeyboardFeedback.none,
            semanticLabelBuilder: semanticLabelBuilder,
          ),
        ),
      ),
    );
  }

  group('hidden keyboard is inert', () {
    testWidgets('hidden keys are offstage, ignored, excluded and unfocusable', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final c = createController(onKeyEvent: events.add);
      await pumpKeyboard(tester, controller: c, isVisible: false);
      await tester.pumpAndSettle();

      // Default finders skip offstage widgets entirely; with
      // `skipOffstage: false` the same keys are still in the widget tree.
      expect(find.text('a'), findsNothing);
      expect(find.text('a', skipOffstage: false), findsWidgets);

      // ...but the content branch is fully inert.
      final offstageFinder = find.descendant(
        of: find.byType(LayeredKeyboard),
        matching: find.byType(Offstage),
      );
      expect(offstageFinder, findsOneWidget);
      expect(tester.widget<Offstage>(offstageFinder).offstage, isTrue);

      final ignorePointer = tester.widget<IgnorePointer>(
        find
            .descendant(
              of: offstageFinder,
              matching: find.byType(IgnorePointer, skipOffstage: false),
              skipOffstage: false,
            )
            .first,
      );
      expect(ignorePointer.ignoring, isTrue);

      final excludeSemantics = tester.widget<ExcludeSemantics>(
        find
            .descendant(
              of: offstageFinder,
              matching: find.byType(ExcludeSemantics, skipOffstage: false),
              skipOffstage: false,
            )
            .first,
      );
      expect(excludeSemantics.excluding, isTrue);

      final focusScopeFinder = find.descendant(
        of: offstageFinder,
        matching: find.byType(FocusScope, skipOffstage: false),
        skipOffstage: false,
      );
      expect(focusScopeFinder, findsOneWidget);
      final focusScope = tester.widget<FocusScope>(focusScopeFinder);
      expect(focusScope.canRequestFocus, isFalse);
      expect(focusScope.skipTraversal, isTrue);

      // Hit testing cannot reach the hidden keys.
      await tester.tap(
        find.text('a', skipOffstage: false).first,
        warnIfMissed: false,
      );
      await tester.pump();
      expect(events, isEmpty);

      // Hidden keys are absent from the semantics tree.
      expect(find.semantics.byLabel('a'), findsNothing);
    });

    testWidgets('visible keyboard remains interactive and announced', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final c = createController(onKeyEvent: events.add);
      await pumpKeyboard(tester, controller: c, isVisible: true);
      await tester.pumpAndSettle();

      final offstage = tester.widget<Offstage>(
        find.descendant(
          of: find.byType(LayeredKeyboard),
          matching: find.byType(Offstage),
        ),
      );
      expect(offstage.offstage, isFalse);

      final focusScope = tester.widget<FocusScope>(
        find.descendant(
          of: find.byType(LayeredKeyboard),
          matching: find.byType(FocusScope),
        ),
      );
      expect(focusScope.canRequestFocus, isTrue);
      expect(focusScope.skipTraversal, isFalse);

      await tester.tap(find.text('a').first);
      await tester.pump();
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyTap),
        isNotEmpty,
      );

      expect(find.semantics.byLabel('a'), findsWidgets);
    });
  });

  group('semanticLabelBuilder pass-through', () {
    testWidgets('builder reaches LayeredKeyboardScope', (tester) async {
      final c = createController();
      String builder(
        KeyDefinition key, {
        required bool isShifted,
        required bool isCapsLocked,
      }) => 'local:${key.label}:$isShifted:$isCapsLocked';

      await pumpKeyboard(tester, controller: c, semanticLabelBuilder: builder);
      await tester.pumpAndSettle();

      final scope = tester.widget<LayeredKeyboardScope>(
        find.byType(LayeredKeyboardScope),
      );
      expect(scope.semanticLabelBuilder, isNotNull);
      expect(
        scope.semanticLabelBuilder!(
          const KeyDefinition(
            action: KeyboardAction.character('a'),
            label: 'a',
          ),
          isShifted: true,
          isCapsLocked: false,
        ),
        'local:a:true:false',
      );
    });
  });

  group('state announcements', () {
    final announcements = <String>[];

    setUp(() {
      announcements.clear();
      vk_a11y.debugKeyboardAnnouncementSender =
          (view, message, direction) async {
            announcements.add(message);
          };
    });

    tearDown(() {
      vk_a11y.debugKeyboardAnnouncementSender = null;
    });

    testWidgets('visible keyboard announces layer and caps changes', (
      tester,
    ) async {
      final c = createController();
      await pumpKeyboard(tester, controller: c, isVisible: true);
      await tester.pumpAndSettle();

      c.tapKey(
        const KeyDefinition(
          action: KeyboardAction.layerTo('symbols'),
          label: '?123',
        ),
      );
      await tester.pump();
      expect(announcements, contains('symbols layer'));

      announcements.clear();
      c.tapKey(const KeyDefinition(action: KeyboardAction.capsLock()));
      await tester.pump();
      expect(announcements, contains('Caps Lock on'));

      announcements.clear();
      c.tapKey(const KeyDefinition(action: KeyboardAction.capsLock()));
      await tester.pump();
      expect(announcements, contains('Caps Lock off'));
    });

    testWidgets('hidden keyboard does not announce state changes', (
      tester,
    ) async {
      final c = createController();
      await pumpKeyboard(tester, controller: c, isVisible: false);
      await tester.pumpAndSettle();
      announcements.clear();

      c.tapKey(
        const KeyDefinition(
          action: KeyboardAction.layerTo('symbols'),
          label: '?123',
        ),
      );
      c.tapKey(const KeyDefinition(action: KeyboardAction.capsLock()));
      await tester.pump();

      expect(c.currentLayerName, 'symbols', reason: 'layer still changes');
      expect(c.isCapsLocked, isTrue, reason: 'caps state still changes');
      expect(announcements, isEmpty, reason: 'announcements=$announcements');
    });

    testWidgets('layer switch rebuilds with the new layer keys', (
      tester,
    ) async {
      final c = createController();
      await pumpKeyboard(tester, controller: c);
      await tester.pumpAndSettle();
      expect(find.text('a'), findsWidgets);

      c.tapKey(
        const KeyDefinition(
          action: KeyboardAction.layerTo('symbols'),
          label: '?123',
        ),
      );
      await tester.pump();

      expect(c.currentLayerName, 'symbols');
      expect(find.text('a'), findsNothing);
      expect(find.text('1'), findsWidgets);
    });

    testWidgets('caps lock toggle updates modifier state both ways', (
      tester,
    ) async {
      final c = createController();
      await pumpKeyboard(tester, controller: c, showModifierBar: true);
      await tester.pumpAndSettle();

      c.tapKey(const KeyDefinition(action: KeyboardAction.capsLock()));
      await tester.pump();
      expect(c.isCapsLocked, isTrue);
      expect(find.text('CAPS'), findsOneWidget);

      c.tapKey(const KeyDefinition(action: KeyboardAction.capsLock()));
      await tester.pump();
      expect(c.isCapsLocked, isFalse);
      expect(find.text('CAPS'), findsNothing);
    });
  });

  group('reduce motion', () {
    testWidgets('disableAnimations jumps visibility without animating', (
      tester,
    ) async {
      final c = createController();
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: LayeredKeyboard(controller: c, isVisible: true),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('a'), findsWidgets);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: LayeredKeyboard(controller: c, isVisible: false),
            ),
          ),
        ),
      );
      // No frames advanced beyond this one: with animations disabled the
      // keyboard must already be dismissed on the very next frame.
      await tester.pump();
      final offstage = tester.widget<Offstage>(
        find.descendant(
          of: find.byType(LayeredKeyboard),
          matching: find.byType(Offstage),
        ),
      );
      expect(offstage.offstage, isTrue);
    });
  });

  group('modifier bar reserves space', () {
    testWidgets('default bar reserves height and keeps keys steady', (
      tester,
    ) async {
      final c = createController();
      await pumpKeyboard(tester, controller: c, showModifierBar: true);
      await tester.pumpAndSettle();

      final barFinder = find.byType(ModifierIndicatorBar);
      expect(barFinder, findsOneWidget);
      expect(
        tester.widget<ModifierIndicatorBar>(barFinder).reserveSpace,
        isTrue,
      );

      final emptyBarHeight = tester.getSize(barFinder).height;
      expect(emptyBarHeight, greaterThan(0));
      final rowTopBefore = tester.getTopLeft(find.byType(KeyboardRow).first).dy;

      c.tapKey(const KeyDefinition(action: KeyboardAction.shift(), label: '⇧'));
      await tester.pumpAndSettle();

      final activeBarHeight = tester.getSize(barFinder).height;
      final rowTopAfter = tester.getTopLeft(find.byType(KeyboardRow).first).dy;

      expect(activeBarHeight, greaterThan(0));
      // The placeholder and the active bar are close enough that the key rows
      // do not visibly jump when a modifier is toggled.
      expect((rowTopAfter - rowTopBefore).abs(), lessThanOrEqualTo(4.0));
    });
  });

  group('D-pad focus retention', () {
    testWidgets('layer change restores focus into the keyboard', (
      tester,
    ) async {
      final c = createController();
      await pumpKeyboard(tester, controller: c, enableFocusNavigation: true);
      await tester.pumpAndSettle();

      Focus.of(tester.element(find.text('a').first)).requestFocus();
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, isNotNull);

      final scopeNode = tester
          .widget<FocusScope>(
            find.descendant(
              of: find.byType(LayeredKeyboard),
              matching: find.byType(FocusScope),
            ),
          )
          .focusNode!;

      c.tapKey(
        const KeyDefinition(
          action: KeyboardAction.layerTo('symbols'),
          label: '?123',
        ),
      );
      await tester.pump();
      await tester.pump();

      final primary = FocusManager.instance.primaryFocus;
      expect(primary, isNotNull);
      expect(
        scopeNode.hasFocus ||
            primary!.ancestors.any((node) => identical(node, scopeNode)),
        isTrue,
      );
    });
  });
  group('Dimming overlay reduced motion', () {
    testWidgets('uses a zero duration when animations are disabled', (
      tester,
    ) async {
      final controller = createController();
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: LayeredKeyboard(controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();

      controller.incrementDimmedPopupCount();
      await tester.pump();

      final dimContainers = tester
          .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
          .where((w) => ((w.decoration as BoxDecoration?)?.color?.a ?? 0) > 0)
          .toList();
      expect(dimContainers, isNotEmpty);
      expect(dimContainers.first.duration, Duration.zero);
    });
  });
}
