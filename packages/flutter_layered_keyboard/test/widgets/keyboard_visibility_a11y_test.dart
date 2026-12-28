import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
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
      keymap: UsEnKeymap.standard,
      onKeyEvent: onKeyEvent,
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<void> pumpKeyboard(
    WidgetTester tester, {
    required LayeredKeyboardController controller,
    bool isVisible = true,
    bool enableFocusNavigation = false,
    KeySemanticLabelBuilder? semanticLabelBuilder,
    KeyboardStrings? strings,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LayeredKeyboard(
            controller: controller,
            theme: KeyboardTheme.materialLight,
            isVisible: isVisible,
            strings: strings,
            behavior: KeyboardBehavior(
              enableFocusNavigation: enableFocusNavigation,
              showPressPopups: false,
            ),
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

      final shouldIgnorePointer = tester.widget<IgnorePointer>(
        find
            .descendant(
              of: offstageFinder,
              matching: find.byType(IgnorePointer, skipOffstage: false),
              skipOffstage: false,
            )
            .first,
      );
      expect(shouldIgnorePointer.ignoring, isTrue);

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
      String builder(KeySemanticLabelDetails details) =>
          'local:${details.binding.label}:${details.isShifted}:'
          '${details.isCapsLocked}';

      await pumpKeyboard(tester, controller: c, semanticLabelBuilder: builder);
      await tester.pumpAndSettle();

      final scope = tester.widget<LayeredKeyboardScope>(
        find.byType(LayeredKeyboardScope),
      );
      expect(scope.semanticLabelBuilder, isNotNull);
      expect(
        scope.semanticLabelBuilder!(
          const KeySemanticLabelDetails(
            binding: KeyBinding(
              action: KeyboardAction.character('a'),
              label: 'a',
            ),
            defaultLabel: 'A',
            isShifted: true,
            isCapsLocked: false,
          ),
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

      KeyboardRuntime.of(c).tapBinding(
        const KeyBinding(
          action: KeyboardAction.layerTo('symbols'),
          label: '?123',
        ),
      );
      await tester.pump();
      expect(announcements, contains('symbols layer'));

      announcements.clear();
      KeyboardRuntime.of(
        c,
      ).tapBinding(const KeyBinding(action: KeyboardAction.capsLock()));
      await tester.pump();
      expect(announcements, contains('Caps Lock on'));

      announcements.clear();
      KeyboardRuntime.of(
        c,
      ).tapBinding(const KeyBinding(action: KeyboardAction.capsLock()));
      await tester.pump();
      expect(announcements, contains('Caps Lock off'));
    });

    testWidgets('a custom words set names the layer and Caps Lock', (
      tester,
    ) async {
      final c = createController();
      await pumpKeyboard(
        tester,
        controller: c,
        isVisible: true,
        strings: const KeyboardStrings(
          layer: 'lapisan',
          capsLockOn: 'Caps Lock aktif',
          capsLockOff: 'Caps Lock nonaktif',
        ),
      );
      await tester.pumpAndSettle();

      KeyboardRuntime.of(c).tapBinding(
        const KeyBinding(
          action: KeyboardAction.layerTo('symbols'),
          label: '?123',
        ),
      );
      await tester.pump();
      expect(announcements, contains('symbols lapisan'));

      announcements.clear();
      KeyboardRuntime.of(
        c,
      ).tapBinding(const KeyBinding(action: KeyboardAction.capsLock()));
      await tester.pump();
      expect(announcements, contains('Caps Lock aktif'));

      announcements.clear();
      KeyboardRuntime.of(
        c,
      ).tapBinding(const KeyBinding(action: KeyboardAction.capsLock()));
      await tester.pump();
      expect(announcements, contains('Caps Lock nonaktif'));
    });

    testWidgets('hidden keyboard does not announce state changes', (
      tester,
    ) async {
      final c = createController();
      await pumpKeyboard(tester, controller: c, isVisible: false);
      await tester.pumpAndSettle();
      announcements.clear();

      KeyboardRuntime.of(c).tapBinding(
        const KeyBinding(
          action: KeyboardAction.layerTo('symbols'),
          label: '?123',
        ),
      );
      KeyboardRuntime.of(
        c,
      ).tapBinding(const KeyBinding(action: KeyboardAction.capsLock()));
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

      KeyboardRuntime.of(c).tapBinding(
        const KeyBinding(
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
      await pumpKeyboard(tester, controller: c);
      await tester.pumpAndSettle();

      KeyboardRuntime.of(
        c,
      ).tapBinding(const KeyBinding(action: KeyboardAction.capsLock()));
      await tester.pump();
      expect(c.isCapsLocked, isTrue);

      KeyboardRuntime.of(
        c,
      ).tapBinding(const KeyBinding(action: KeyboardAction.capsLock()));
      await tester.pump();
      expect(c.isCapsLocked, isFalse);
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

      KeyboardRuntime.of(c).tapBinding(
        const KeyBinding(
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

      KeyboardRuntime.of(controller).incrementDimmedPopupCount();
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
