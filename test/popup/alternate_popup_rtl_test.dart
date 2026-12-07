import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/src/popup/alternate_popup.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// In an app-level RTL context the alternate popup's physical grid
/// must match `PopupGeometry`'s left-to-right columns, so dragging onto the
/// widget labelled `alternate_1` selects `alternate_1`.
void main() {
  testWidgets('RTL app selects the alternate physically under the finger', (
    tester,
  ) async {
    final events = <LayeredKeyboardEvent>[];
    const owner = KeyDefinition(
      action: KeyboardAction.character('e'),
      label: 'e',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('é'), label: 'é'),
        KeyAlternate(action: KeyboardAction.character('è'), label: 'è'),
      ],
    );
    const keymap = KeyboardKeymap(
      name: 'rtl',
      defaultLayerName: 'default',
      layers: {
        'default': KeyboardLayer(
          name: 'default',
          rows: [
            [owner],
          ],
        ),
      },
    );
    final controller = LayeredKeyboardController(
      keymap: keymap,
      onKeyEvent: events.add,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        // Wrapping only the keyboard would not reproduce this: the popup is
        // built in the app Overlay and inherits the app-level direction.
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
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

    final gesture = await tester.startGesture(tester.getCenter(find.text('e')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(AlternatePopup), findsOneWidget);
    expect(find.byKey(const Key('alternate_1')), findsOneWidget);

    final target = tester.getCenter(find.byKey(const Key('alternate_1')));
    await gesture.moveTo(target);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    final taps = events
        .where((e) => e.type == LayeredKeyboardEventType.keyTap)
        .toList();
    expect(taps, hasLength(1));
    expect(
      (taps.single.alternate!.action as CharacterAction).value,
      'è',
      reason: 'the visible alternate_1 must be the one selected',
    );
    expect(taps.single.alternate, owner.alternates[1]);
  });

  testWidgets('RTL multi-row popup maps every visible cell to its index', (
    tester,
  ) async {
    // A narrow surface makes five items wrap to multiple rows with a padding
    // cell; PopupGeometry then exercises the row/column mapping, not just a
    // single horizontal row.
    final previousSize = tester.view.physicalSize;
    tester.view.physicalSize = const Size(390, 2400); // 130x800 logical at 3x
    await tester.pump();
    addTearDown(() => tester.view.physicalSize = previousSize);

    final alternates = List<KeyAlternate>.generate(
      5,
      (i) => KeyAlternate(
        action: KeyboardAction.character('${i + 1}'),
        label: '${i + 1}',
      ),
    );
    final owner = KeyDefinition(
      action: const KeyboardAction.character('e'),
      label: 'e',
      alternates: alternates,
    );
    final keymap = KeyboardKeymap(
      name: 'rtl-multirow',
      defaultLayerName: 'default',
      layers: {
        'default': KeyboardLayer(
          name: 'default',
          rows: [
            [owner],
          ],
        ),
      },
    );
    final events = <LayeredKeyboardEvent>[];
    final controller = LayeredKeyboardController(
      keymap: keymap,
      onKeyEvent: events.add,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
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

    for (var i = 0; i < alternates.length; i++) {
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('e')),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlternatePopup), findsOneWidget);
      if (i == 0) {
        final centers = [
          for (var j = 0; j < alternates.length; j++)
            tester.getCenter(find.byKey(Key('alternate_$j'))),
        ];
        expect(
          centers.map((o) => o.dx).toSet().length,
          greaterThan(1),
          reason: 'grid must have more than one column',
        );
        expect(
          centers.map((o) => o.dy).toSet().length,
          greaterThan(1),
          reason: 'grid must have more than one row',
        );
        expect(find.byKey(const Key('alternate_5')), findsNothing);
      }

      await gesture.moveTo(tester.getCenter(find.byKey(Key('alternate_$i'))));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      final taps = events
          .where((e) => e.type == LayeredKeyboardEventType.keyTap)
          .toList();
      expect(taps.length, i + 1, reason: 'one tap per selection');
      expect(taps.last.alternate, alternates[i], reason: 'cell $i maps to $i');
    }

    // The partially filled last row has an empty cell; dragging there must
    // cancel rather than select an alternate.
    final beforePadding = events
        .where((e) => e.type == LayeredKeyboardEventType.keyTap)
        .length;
    final paddingGesture = await tester.startGesture(
      tester.getCenter(find.text('e')),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(AlternatePopup), findsOneWidget);
    final colX = tester.getCenter(find.byKey(const Key('alternate_1'))).dx;
    final rowY = tester.getCenter(find.byKey(const Key('alternate_4'))).dy;
    await paddingGesture.moveTo(Offset(colX, rowY));
    await tester.pump();
    await paddingGesture.up();
    await tester.pumpAndSettle();

    expect(
      events.where((e) => e.type == LayeredKeyboardEventType.keyTap).length,
      beforePadding,
      reason: 'a padding cell must not select an alternate',
    );
    expect(find.byType(AlternatePopup), findsNothing);
  });
}
