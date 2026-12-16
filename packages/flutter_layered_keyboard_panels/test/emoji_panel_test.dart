import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('EmojiPanelController', () {
    test('records recents most-recent-first, deduplicates and caps', () {
      final changes = <List<EmojiEntry>>[];
      final controller = EmojiPanelController(
        maxRecents: 2,
        onRecentsChanged: changes.add,
      );
      addTearDown(controller.dispose);

      const a = EmojiEntry('😀', 'Grinning face');
      const b = EmojiEntry('🔥', 'Fire');
      const c = EmojiEntry('🚀', 'Rocket');

      controller.record(a);
      controller.record(b);
      controller.record(a);
      expect(controller.recentEmojis, [a, b]);

      controller.record(c);
      expect(controller.recentEmojis, [c, a]);
      expect(changes.length, 4);

      controller.clearRecents();
      expect(controller.recentEmojis, isEmpty);
    });
  });

  group('EmojiCatalog.search', () {
    test('matches by name, keyword and glyph', () {
      final rocket = EmojiCatalog.search('rocket');
      expect(rocket.any((e) => e.character == '🚀'), isTrue);

      final ramen = EmojiCatalog.search('ramen');
      expect(ramen.any((e) => e.character == '🍜'), isTrue);

      final direct = EmojiCatalog.search('🔥');
      expect(direct.any((e) => e.character == '🔥'), isTrue);
    });
  });

  group('EmojiPanel', () {
    Future<
      ({
        LayeredKeyboardController keyboard,
        EmojiPanelController emoji,
        TextEditingController field,
      })
    >
    pumpWithEmojiPanel(
      WidgetTester tester, {
      List<EmojiEntry> initialRecents = const [],
      KeyboardDataStore? store,
    }) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final keyboard = LayeredKeyboardController(
        keymap: UsEnKeymap.build(hasEmojiKey: true),
      );
      final emoji = EmojiPanelController(
        initialRecents: initialRecents,
        store: store,
      );
      final field = TextEditingController();
      addTearDown(keyboard.dispose);
      addTearDown(emoji.dispose);
      addTearDown(field.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: LayeredKeyboardInput(
            controller: keyboard,
            resolveKeymap: (_, _) => UsEnKeymap.build(hasEmojiKey: true),
            keyboardBuilder: (context, details) => LayeredKeyboard(
              controller: details.controller,
              theme: KeyboardTheme.materialDark,
              panels: EmojiPanel.panels(controller: emoji),
            ),
            child: Scaffold(
              body: TextField(controller: field, autofocus: true),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return (keyboard: keyboard, emoji: emoji, field: field);
    }

    testWidgets(
      'search pill shrinks to icon when category strip scrolls left',
      (tester) async {
        final env = await pumpWithEmojiPanel(tester);
        env.keyboard.panels.open(KeyboardPanelIds.emoji);
        await tester.pumpAndSettle();

        final pillFinder = find.byKey(
          const ValueKey('emoji-panel-search-pill'),
        );
        final expandedWidth = tester.getSize(pillFinder).width;
        expect(find.text('Search'), findsOneWidget);

        await tester.drag(
          find.byKey(const ValueKey('emoji-panel-categories')),
          const Offset(-120, 0),
        );
        await tester.pumpAndSettle();

        final shrunkWidth = tester.getSize(pillFinder).width;
        expect(shrunkWidth, lessThan(expandedWidth));
        expect(shrunkWidth, closeTo(tester.getSize(pillFinder).height, 2.0));
      },
    );

    testWidgets('tapping emoji inserts into field and records in recents', (
      tester,
    ) async {
      final env = await pumpWithEmojiPanel(tester);
      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();

      await tester.tap(find.text('😀').first);
      await tester.pumpAndSettle();

      expect(env.field.text, '😀');
      expect(env.emoji.recentEmojis.first.character, '😀');

      env.keyboard.panels.close();
      await tester.pumpAndSettle();
      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();
      expect(find.text('Recent Emoji'), findsOneWidget);
    });

    testWidgets('tapping an emoji saves it to the store', (tester) async {
      final store = InMemoryKeyboardDataStore();
      final env = await pumpWithEmojiPanel(tester, store: store);
      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();

      await tester.tap(find.text('😀').first);
      await tester.pumpAndSettle();

      expect(env.field.text, '😀');
      expect(await store.read(EmojiPanelController.storeKey), ['😀']);
    });

    testWidgets(
      'while private, an emoji is picked but not recorded or written',
      (tester) async {
        final store = InMemoryKeyboardDataStore();
        await store.write(EmojiPanelController.storeKey, ['🔥']);
        final env = await pumpWithEmojiPanel(tester, store: store);
        await env.emoji.ready;

        env.keyboard.isPrivateModeOn = true;
        env.keyboard.panels.open(KeyboardPanelIds.emoji);
        await tester.pumpAndSettle();

        // Recents from before private mode stay visible.
        expect(find.text('Recent Emoji'), findsOneWidget);

        // The smiley row sits under the bottom bar until the grid moves.
        await tester.drag(
          find.byKey(const ValueKey('emoji-panel-grid')),
          const Offset(0, -80),
        );
        await tester.pumpAndSettle();
        final grin = find.descendant(
          of: find.byKey(const ValueKey('emoji-panel-grid')),
          matching: find.text('😀'),
        );
        await tester.tap(grin.first);
        await tester.pumpAndSettle();

        expect(env.field.text, '😀');
        expect(
          [for (final entry in env.emoji.recentEmojis) entry.character],
          ['🔥'],
        );
        expect(await store.read(EmojiPanelController.storeKey), ['🔥']);

        // The control case: with private mode off, the pick is recorded
        // and written to the store.
        env.keyboard.isPrivateModeOn = false;
        await tester.tap(grin.first);
        await tester.pumpAndSettle();

        expect(env.field.text, '😀😀');
        expect(env.emoji.recentEmojis.first.character, '😀');
        expect(await store.read(EmojiPanelController.storeKey), ['😀', '🔥']);
      },
    );

    testWidgets('searching while private picks but does not record', (
      tester,
    ) async {
      final env = await pumpWithEmojiPanel(tester);
      env.keyboard.isPrivateModeOn = true;
      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('emoji-panel-search-pill')));
      await tester.pumpAndSettle();

      final grin = find.descendant(
        of: find.byKey(const ValueKey('emoji-search-results')),
        matching: find.text('😀'),
      );
      await tester.tap(grin.first);
      await tester.pumpAndSettle();

      expect(env.field.text, '😀');
      expect(env.emoji.recentEmojis, isEmpty);

      // The control case: with private mode off, the pick is recorded.
      env.keyboard.isPrivateModeOn = false;
      await tester.tap(grin.first);
      await tester.pumpAndSettle();

      expect(env.field.text, '😀😀');
      expect(env.emoji.recentEmojis.first.character, '😀');
    });

    testWidgets('the panel opens with recents loaded from the store', (
      tester,
    ) async {
      final store = InMemoryKeyboardDataStore();
      await store.write(EmojiPanelController.storeKey, ['🔥']);
      final env = await pumpWithEmojiPanel(tester, store: store);
      await env.emoji.ready;

      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();

      expect(env.emoji.recentEmojis.first.character, '🔥');
      expect(find.text('Recent Emoji'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('emoji-panel-grid')),
          matching: find.text('🔥'),
        ),
        findsWidgets,
      );
    });

    testWidgets('loading that ends while open does not move the grid', (
      tester,
    ) async {
      final store = _PendingReadStore(['🔥']);
      final env = await pumpWithEmojiPanel(tester, store: store);
      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();
      expect(find.text('Recent Emoji'), findsNothing);

      final emoji = find.descendant(
        of: find.byKey(const ValueKey('emoji-panel-grid')),
        matching: find.text('😀'),
      );
      final before = tester.getCenter(emoji);

      store.completeRead();
      await tester.pumpAndSettle();

      expect(env.emoji.recentEmojis.first.character, '🔥');
      // The open grid keeps the recents it opened with, where they were.
      expect(find.text('Recent Emoji'), findsNothing);
      expect(tester.getCenter(emoji), before);

      env.keyboard.panels.close();
      await tester.pumpAndSettle();
      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();
      expect(find.text('Recent Emoji'), findsOneWidget);
    });

    testWidgets('the emoji key opens the registered panel', (tester) async {
      final keyboard = LayeredKeyboardController(
        keymap: UsEnKeymap.build(hasEmojiKey: true),
      );
      addTearDown(keyboard.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.bottomCenter,
            child: LayeredKeyboard(
              controller: keyboard,
              panels: EmojiPanel.panels(),
            ),
          ),
        ),
      );

      await tester.tap(find.bySemanticsLabel('Emoji'));
      await tester.pumpAndSettle();
      expect(find.byType(EmojiPanel), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('emoji-panel-search-pill')));
      await tester.pumpAndSettle();
      expect(find.byType(EmojiSearchPanel), findsOneWidget);
    });

    testWidgets('the category strip follows the grid', (tester) async {
      final env = await pumpWithEmojiPanel(tester);
      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();
      final strip = find.byKey(const ValueKey('emoji-panel-categories'));
      final grid = find.byKey(const ValueKey('emoji-panel-grid'));
      final last = find.byKey(
        ValueKey('emoji-category-${EmojiCatalog.defaultCategories.last.id}'),
      );

      for (var i = 0; i < 30; i++) {
        await tester.drag(grid, const Offset(0, -400));
        await tester.pumpAndSettle();
      }
      expect(last, findsOneWidget);
      expect(tester.getRect(strip).contains(tester.getCenter(last)), isTrue);

      for (var i = 0; i < 30; i++) {
        await tester.drag(grid, const Offset(0, 400));
        await tester.pumpAndSettle();
      }
      expect(find.text('Search'), findsOneWidget);
    });

    testWidgets('picking an emoji does not move the grid', (tester) async {
      final env = await pumpWithEmojiPanel(tester);
      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();

      final emoji = find.descendant(
        of: find.byKey(const ValueKey('emoji-panel-grid')),
        matching: find.text('😀'),
      );
      final before = tester.getCenter(emoji);
      await tester.tap(emoji);
      await tester.pumpAndSettle();

      expect(tester.getCenter(emoji), before);
    });

    testWidgets('a kaomoji text tab opens its section, with no search', (
      tester,
    ) async {
      final env = await pumpWithEmojiPanel(tester);
      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('emoji-mode-kaomoji')));
      await tester.pumpAndSettle();

      // Kaomoji mode has text tabs by category and no search pill.
      expect(
        find.byKey(const ValueKey('emoji-panel-search-pill')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('emoji-kaomoji-tab-classic')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('emoji-kaomoji-tab-love')),
        findsOneWidget,
      );

      final love = EmojiCatalog.defaultKaomojiCategories.firstWhere(
        (category) => category.id == 'love',
      );
      await tester.tap(find.byKey(const ValueKey('emoji-kaomoji-tab-love')));
      await tester.pumpAndSettle();

      final grid = tester.getRect(
        find.byKey(const ValueKey('emoji-panel-kaomoji-grid')),
      );
      final first = tester.getRect(
        find.text(love.emojis.first.character).first,
      );
      expect(grid.contains(first.center), isTrue);
    });

    testWidgets('a screen reader can activate Backspace', (tester) async {
      final semantics = tester.ensureSemantics();
      final env = await pumpWithEmojiPanel(tester);
      env.field.text = 'ab';
      env.field.selection = const TextSelection.collapsed(offset: 2);
      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();

      tester.semantics.tap(find.semantics.byLabel('Backspace'));
      await tester.pumpAndSettle();

      expect(env.field.text, 'a');
      semantics.dispose();
    });

    testWidgets('kaomoji tab switches view and inserts emoticon', (
      tester,
    ) async {
      final env = await pumpWithEmojiPanel(tester);
      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('emoji-mode-kaomoji')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('emoji-panel-kaomoji-grid')),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text(':-D'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(':-D'));
      await tester.pumpAndSettle();

      expect(env.field.text, ':-D');
    });

    testWidgets('a tapped kaomoji becomes a kaomoji recent', (tester) async {
      final env = await pumpWithEmojiPanel(tester);
      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('emoji-mode-kaomoji')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(':-D'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(':-D'));
      await tester.pumpAndSettle();
      expect(env.field.text, ':-D');

      // Reopening the panel shows it under Recent in kaomoji mode.
      await tester.tap(find.byKey(const ValueKey('emoji-panel-abc')));
      await tester.pumpAndSettle();
      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('emoji-mode-kaomoji')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('emoji-kaomoji-tab-kaomoji-recent')),
        findsOneWidget,
      );
      expect(find.text(':-D'), findsWidgets);

      // It does not join the emoji recents.
      await tester.tap(find.byKey(const ValueKey('emoji-mode-emoji')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('emoji-panel-grid')),
          matching: find.text(':-D'),
        ),
        findsNothing,
      );
    });

    testWidgets('ABC and back buttons close the emoji panel', (tester) async {
      final env = await pumpWithEmojiPanel(tester);
      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();
      expect(env.keyboard.panels.topPanelId, KeyboardPanelIds.emoji);

      await tester.tap(find.byKey(const ValueKey('emoji-panel-abc')));
      await tester.pumpAndSettle();
      expect(env.keyboard.panels.topPanelId, isNull);

      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Close emoji panel'));
      await tester.pumpAndSettle();
      expect(env.keyboard.panels.topPanelId, isNull);
    });

    group('an emoji or kaomoji', () {
      Color? surfaceOf(WidgetTester tester, Finder button) =>
          (tester
                      .widget<DecoratedBox>(
                        find
                            .descendant(
                              of: button,
                              matching: find.byType(DecoratedBox),
                            )
                            .first,
                      )
                      .decoration
                  as BoxDecoration)
              .color;

      final smiley = find.byType(EmojiButton).first;

      for (final isKaomoji in [false, true]) {
        final name = isKaomoji ? 'kaomoji' : 'emoji';

        Future<void> open(WidgetTester tester) async {
          final env = await pumpWithEmojiPanel(tester);
          env.keyboard.panels.open('emoji');
          await tester.pumpAndSettle();
          if (!isKaomoji) return;
          await tester.tap(find.byKey(const ValueKey('emoji-mode-kaomoji')));
          await tester.pumpAndSettle();
        }

        testWidgets('$name: a quick tap shows as a press', (tester) async {
          await open(tester);
          final rest = surfaceOf(tester, smiley);
          await tester.tap(smiley);
          await tester.pump();
          expect(
            surfaceOf(tester, smiley),
            KeyboardTheme.materialDark.keyPressedColor,
          );
          await tester.pumpAndSettle();
          expect(surfaceOf(tester, smiley), rest);
        });

        testWidgets('$name: the mouse highlights it', (tester) async {
          await open(tester);
          final rest = surfaceOf(tester, smiley);
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          addTearDown(mouse.removePointer);
          await mouse.addPointer(location: Offset.zero);
          await mouse.moveTo(tester.getCenter(smiley));
          await tester.pumpAndSettle();
          expect(surfaceOf(tester, smiley), isNot(rest));

          await mouse.moveTo(Offset.zero);
          await tester.pumpAndSettle();
          expect(surfaceOf(tester, smiley), rest);
        });
      }
    });

    group('the bottom bar', () {
      final backspace = find.byKey(const ValueKey('emoji-panel-backspace'));
      final grid = find.byKey(const ValueKey('emoji-panel-grid'));

      Future<void> scroll(WidgetTester tester, double dy) async {
        await tester.drag(grid, Offset(0, dy));
        await tester.pumpAndSettle();
      }

      testWidgets('hides on the way down and returns on the way up', (
        tester,
      ) async {
        final env = await pumpWithEmojiPanel(tester);
        env.keyboard.panels.open('emoji');
        await tester.pumpAndSettle();
        expect(backspace.hitTestable(), findsOneWidget);

        await scroll(tester, -300);
        expect(backspace.hitTestable(), findsNothing);

        await scroll(tester, 80);
        expect(backspace.hitTestable(), findsOneWidget);

        await scroll(tester, -100);
        expect(backspace.hitTestable(), findsNothing);
        await tester.tap(find.byKey(const ValueKey('emoji-category-food')));
        await tester.pumpAndSettle();
        expect(backspace.hitTestable(), findsOneWidget);
      });

      testWidgets(
        'hides with accessible navigation on, backspace stays reachable',
        (tester) async {
          // Some devices report accessibleNavigation with no screen
          // reader actually navigating (a known Android quirk), which
          // must not disable hiding. The hidden bar only leaves focus;
          // its Backspace stays in the semantics tree, and scrolling
          // up or to the top brings the bar back.
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures(accessibleNavigation: true);
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );
          final env = await pumpWithEmojiPanel(tester);
          env.keyboard.panels.open('emoji');
          await tester.pumpAndSettle();
          await scroll(tester, -300);
          expect(backspace.hitTestable(), findsNothing);
          expect(find.bySemanticsLabel('Backspace'), findsOneWidget);

          await scroll(tester, 80);
          expect(backspace.hitTestable(), findsOneWidget);
        },
      );

      testWidgets('never covers the last row', (tester) async {
        final env = await pumpWithEmojiPanel(tester);
        env.keyboard.panels.open('emoji');
        await tester.pumpAndSettle();
        for (var i = 0; i < 12; i++) {
          await scroll(tester, -2000);
        }
        final last = find.bySemanticsLabel(
          EmojiCatalog.defaultCategories.last.emojis.last.name,
        );
        expect(
          tester.getRect(last.last).bottom,
          lessThanOrEqualTo(tester.getRect(backspace).top),
        );
      });
    });

    testWidgets('backspace button deletes backward and shouldRepeat on hold', (
      tester,
    ) async {
      final env = await pumpWithEmojiPanel(tester);
      env.field.text = 'abcd';
      env.field.selection = const TextSelection.collapsed(offset: 4);
      await tester.pump();

      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();

      final backspace = find.byKey(const ValueKey('emoji-panel-backspace'));
      final gesture = await tester.startGesture(tester.getCenter(backspace));
      await tester.pump(const Duration(milliseconds: 520));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(env.field.text.length, lessThan(3));
    });

    testWidgets(
      'search pill opens EmojiSearchPanel above full QWERTY and filters live',
      (tester) async {
        final env = await pumpWithEmojiPanel(tester);
        env.keyboard.panels.open(KeyboardPanelIds.emoji);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('emoji-panel-search-pill')));
        await tester.pumpAndSettle();

        expect(env.keyboard.panels.topPanelId, KeyboardPanelIds.emojiSearch);
        expect(find.text('Search emoji'), findsOneWidget);
        // Full QWERTY layer is visible below the search card.
        expect(find.text('q'), findsOneWidget);

        // Typing on the QWERTY keys types into the search box, not the field.
        await tester.tap(find.text('r'));
        await tester.tap(find.text('o'));
        await tester.tap(find.text('c'));
        await tester.tap(find.text('k'));
        await tester.pumpAndSettle();

        expect(env.field.text, isEmpty);
        expect(find.text('rock'), findsOneWidget);
        expect(find.text('🚀'), findsOneWidget);

        // Tapping a result inserts into the focused text field.
        await tester.tap(find.text('🚀'));
        await tester.pumpAndSettle();
        expect(env.field.text, '🚀');
        expect(env.emoji.recentEmojis.first.character, '🚀');

        // Clear resets query; back returns to EmojiPanel.
        await tester.tap(find.byKey(const ValueKey('emoji-search-clear')));
        await tester.pumpAndSettle();
        expect(find.text('Search'), findsOneWidget);

        await tester.tap(find.bySemanticsLabel('Back'));
        await tester.pumpAndSettle();
        expect(env.keyboard.panels.topPanelId, KeyboardPanelIds.emoji);
      },
    );

    testWidgets('the target toggle aims typing at the field or the search', (
      tester,
    ) async {
      final env = await pumpWithEmojiPanel(tester);
      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('emoji-panel-search-pill')));
      await tester.pumpAndSettle();

      String query() => tester
          .widget<Text>(find.byKey(const ValueKey('emoji-search-query')))
          .data!;

      await tester.tap(find.text('r'));
      await tester.pumpAndSettle();
      expect(query(), 'r');
      expect(env.field.text, isEmpty);

      // The toggle gives the keys back to the text field.
      await tester.tap(
        find.byKey(const ValueKey('emoji-search-target-toggle')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('x'));
      await tester.pumpAndSettle();
      expect(env.field.text, 'x');
      expect(query(), 'r');

      // Tapping the search box aims the keys there again.
      await tester.tap(find.byKey(const ValueKey('emoji-search-query')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('o'));
      await tester.pumpAndSettle();
      expect(query(), 'ro');
      expect(env.field.text, 'x');
    });

    testWidgets('the emoji key in search returns to the picker, back out', (
      tester,
    ) async {
      final env = await pumpWithEmojiPanel(tester);
      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('emoji-panel-search-pill')));
      await tester.pumpAndSettle();
      expect(env.keyboard.panels.topPanelId, KeyboardPanelIds.emojiSearch);

      // The emoji key on the keyboard below returns to the picker instead
      // of nesting another panel above the search.
      await tester.tap(find.bySemanticsLabel('Emoji'));
      await tester.pumpAndSettle();
      expect(env.keyboard.panels.stack, [KeyboardPanelIds.emoji]);

      // Back from the picker reaches the letters, with no search between.
      env.keyboard.panels.close();
      await tester.pumpAndSettle();
      expect(env.keyboard.panels.topPanelId, isNull);
    });

    testWidgets('tapping the field aims typing back at it', (tester) async {
      final env = await pumpWithEmojiPanel(tester);
      env.keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('emoji-panel-search-pill')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('r'));
      await tester.pumpAndSettle();
      expect(env.field.text, isEmpty);

      // Tapping the text field gives it the keys back, no toggle needed.
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      await tester.tap(find.text('x'));
      await tester.pumpAndSettle();
      expect(env.field.text, 'x');
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('emoji-search-query')))
            .data,
        'r',
      );
    });

    testWidgets('a tapped emoji reaches the field without an input above', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final field = TextEditingController();
      final keyboard = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      final target = TextEditingControllerTarget(field);
      addTearDown(target.dispose);
      keyboard.attachTarget(target);
      addTearDown(field.dispose);
      addTearDown(keyboard.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                TextField(controller: field),
                Expanded(
                  child: LayeredKeyboard(
                    controller: keyboard,
                    panels: EmojiPanel.panels(),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      keyboard.panels.open(KeyboardPanelIds.emoji);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('emoji-panel-search-pill')));
      await tester.pumpAndSettle();

      for (final letter in ['r', 'o', 'c', 'k']) {
        await tester.tap(find.text(letter));
        await tester.pumpAndSettle();
      }
      expect(field.text, isEmpty);

      // The tapped emoji lands in the field, not in the search box.
      await tester.tap(find.text('🚀'));
      await tester.pumpAndSettle();
      expect(field.text, '🚀');
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('emoji-search-query')))
            .data,
        'rock',
      );
    });
  });
}

/// A store whose read completes only when [completeRead] is called.
class _PendingReadStore implements KeyboardDataStore {
  _PendingReadStore(this.stored);

  final List<String> stored;

  /// Every write attempted, oldest first.
  final List<List<String>> writes = [];

  Completer<List<String>?>? _pendingRead;

  /// Completes the held read with [stored].
  void completeRead() {
    _pendingRead?.complete(List<String>.of(stored));
    _pendingRead = null;
  }

  @override
  Future<List<String>?> read(String key) {
    _pendingRead = Completer<List<String>?>();
    return _pendingRead!.future;
  }

  @override
  Future<void> write(String key, List<String> values) async {
    writes.add(List<String>.of(values));
  }

  @override
  Future<void> delete(String key) async {}
}
