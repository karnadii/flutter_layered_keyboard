import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _theme = KeyboardTheme.materialLight.copyWith(
  keySpacing: 10,
  horizontalKeySpacing: 10,
  verticalKeySpacing: 10,
);

/// A one-layer keymap of [layout] whose members type their first letter.
Keymap _keymap(KeyboardLayout layout, Map<String, String> labels) => Keymap(
  name: 'groups',
  defaultLayerName: 'default',
  layouts: [layout],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: layout.id,
      bindings: {
        for (final entry in labels.entries)
          entry.key: KeyBinding.character(
            entry.value.toLowerCase(),
            label: entry.value,
          ),
      },
    ),
  ],
);

class _Harness {
  _Harness(this.events);

  final List<LayeredKeyboardEvent> events;

  List<String> get typed => [
    for (final event in events)
      if (event.type == LayeredKeyboardEventType.keyTap)
        if (event.effectiveAction case CharacterAction(character: final value))
          value,
  ];
}

Future<_Harness> _pump(
  WidgetTester tester,
  Keymap keymap, {
  KeyShapeHitPolicy policy = KeyShapeHitPolicy.nearest,
  KeyboardInteraction interaction = KeyboardInteraction.typing,
  ValueChanged<KeySelection>? onKeySelected,
  ValueChanged<KeyGroupSelection>? onGroupSelected,
  KeyMarks? marks,
  KeyboardStrings? strings,
  double width = 400,
}) async {
  final controller = LayeredKeyboardController(keymap: keymap);
  addTearDown(controller.dispose);
  final events = <LayeredKeyboardEvent>[];
  controller.addKeyEventListener(events.add);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: LayeredKeyboard(
              controller: controller,
              theme: _theme,
              feedback: KeyboardFeedback.none,
              behavior: KeyboardBehavior(
                showPressPopups: false,
                shapeHitPolicy: policy,
              ),
              interaction: interaction,
              onKeySelected: onKeySelected,
              onGroupSelected: onGroupSelected,
              marks: marks,
              strings: strings,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _Harness(events);
}

Rect _cell(WidgetTester tester, String label) => tester.getRect(
  find.byWidgetPredicate(
    (widget) => widget is LayeredKeyboardKey && widget.binding.label == label,
  ),
);

Future<void> _tap(WidgetTester tester, Offset point) async {
  await tester.tapAt(point);
  await tester.pump();
}

/// The point [degrees] clockwise from up, [radius] from [center].
Offset _polar(Offset center, double degrees, double radius) {
  final radians = degrees * math.pi / 180;
  return center + Offset(math.sin(radians), -math.cos(radians)) * radius;
}

void main() {
  testWidgets('a diamond member types, and its plate gap goes to the '
      'nearest member', (tester) async {
    final layout = KeyboardLayout(
      'diamond',
      RowNode([
        LayoutChild.flex(
          KeyGroups.diamond(
            id: 'face',
            top: 'y',
            right: 'b',
            bottom: 'a',
            left: 'x',
          ),
          1,
        ),
      ]),
    );
    final harness = await _pump(
      tester,
      _keymap(layout, {'y': 'Y', 'b': 'B', 'a': 'A', 'x': 'X'}),
    );

    await _tap(tester, _cell(tester, 'A').center);
    expect(harness.typed, ['a']);

    harness.events.clear();
    final y = _cell(tester, 'Y');
    // Just below the top button's cell, on the plate between the buttons:
    // the nearest member is the top one.
    await _tap(tester, Offset(y.center.dx, y.bottom + 3));
    expect(harness.typed, ['y']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a partitioned D-pad resolves sectors, edges and centre', (
    tester,
  ) async {
    final group = KeyGroups.dPad(id: 'd', center: 'press');
    final layout = KeyboardLayout(
      'dpad',
      RowNode([LayoutChild.flex(group, 1)]),
    );
    final harness = await _pump(
      tester,
      _keymap(layout, {
        'd.up': 'U',
        'd.right': 'R',
        'd.down': 'D',
        'd.left': 'L',
        'press': 'P',
      }),
    );

    final up = _cell(tester, 'U');
    final down = _cell(tester, 'D');
    // The slices' boxes end at the centre disc, so the group's centre is
    // midway between the up slice's bottom and the down slice's top.
    final center = Offset(up.center.dx, (up.bottom + down.top) / 2);
    final radius = (center.dy - up.top) * 0.6;

    await _tap(tester, _polar(center, 0, radius));
    expect(harness.typed, ['u']);

    harness.events.clear();
    // Either side of the boundary ray at 45 degrees is inside the
    // chord band (30 degrees wide, centred on the boundary), so both
    // neighbours press together.
    await _tap(tester, _polar(center, 43, radius));
    expect(harness.typed, ['u', 'r']);
    harness.events.clear();
    await _tap(tester, _polar(center, 47, radius));
    expect(harness.typed, ['u', 'r']);
    harness.events.clear();
    await _tap(tester, _polar(center, 90, radius));
    expect(harness.typed, ['r']);
    harness.events.clear();
    await _tap(tester, _polar(center, 180, radius));
    expect(harness.typed, ['d']);
    harness.events.clear();
    await _tap(tester, _polar(center, 270, radius));
    expect(harness.typed, ['l']);
    harness.events.clear();
    await _tap(tester, center);
    expect(harness.typed, ['p']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a dead centre hole and the outside of the plate take '
      'nothing', (tester) async {
    final group = const KeyGroupNode.partitioned(
      id: 'hat',
      centerRadius: 0.3,
      sectorIds: ['up', 'right', 'down', 'left'],
    );
    final layout = KeyboardLayout('hat', RowNode([LayoutChild.flex(group, 1)]));
    final harness = await _pump(
      tester,
      _keymap(layout, {'up': 'U', 'right': 'R', 'down': 'D', 'left': 'L'}),
      policy: KeyShapeHitPolicy.none,
    );

    final up = _cell(tester, 'U');
    final center = Offset(up.center.dx, up.bottom);
    await _tap(tester, center);
    expect(harness.events, isEmpty);

    // The corner of the fitted frame is outside the round plate.
    await _tap(tester, up.topLeft + const Offset(2, 2));
    expect(harness.events, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a rotated group is touched where it lies', (tester) async {
    final layout = KeyboardLayout(
      'rotated',
      CanvasNode(
        width: 4,
        height: 4,
        children: [
          CanvasChild(
            KeyGroups.diamond(
              id: 'face',
              top: 'y',
              right: 'b',
              bottom: 'a',
              left: 'x',
            ),
            x: 1,
            y: 1,
            width: 2,
            height: 2,
            rotation: 90,
          ),
        ],
      ),
    );
    final harness = await _pump(
      tester,
      _keymap(layout, {'y': 'Y', 'b': 'B', 'a': 'A', 'x': 'X'}),
    );

    // After a quarter turn the top button sits on the right.
    await _tap(tester, _cell(tester, 'Y').center);
    expect(harness.typed, ['y']);
    harness.events.clear();
    await _tap(tester, _cell(tester, 'X').center);
    expect(harness.typed, ['x']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a slice can be selected in select mode', (tester) async {
    final group = KeyGroups.dPad(id: 'd');
    final layout = KeyboardLayout(
      'dpad',
      RowNode([LayoutChild.flex(group, 1)]),
    );
    final selections = <KeySelection>[];
    await _pump(
      tester,
      _keymap(layout, {
        'd.up': 'U',
        'd.right': 'R',
        'd.down': 'D',
        'd.left': 'L',
      }),
      interaction: KeyboardInteraction.select,
      onKeySelected: selections.add,
    );

    final up = _cell(tester, 'U');
    await _tap(tester, Offset(up.center.dx, up.top + up.height * 0.3));
    expect(selections, hasLength(1));
    expect(selections.single.slotId, 'd.up');
    expect(selections.single.groupId, 'd');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long press selects the group in select mode', (tester) async {
    final group = KeyGroups.dPad(id: 'd');
    final layout = KeyboardLayout(
      'dpad',
      RowNode([LayoutChild.flex(group, 1)]),
    );
    final selections = <KeySelection>[];
    final groups = <KeyGroupSelection>[];
    await _pump(
      tester,
      _keymap(layout, {
        'd.up': 'U',
        'd.right': 'R',
        'd.down': 'D',
        'd.left': 'L',
      }),
      interaction: KeyboardInteraction.select,
      onKeySelected: selections.add,
      onGroupSelected: groups.add,
    );

    final up = _cell(tester, 'U');
    final gesture = await tester.startGesture(
      Offset(up.center.dx, up.top + up.height * 0.3),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.up();
    await tester.pump();

    expect(selections, isEmpty, reason: 'the lift selects no member');
    expect(groups, hasLength(1));
    expect(groups.single.groupId, 'd');
    expect(groups.single.layerName, 'default');
    expect(groups.single.memberIds, ['d.up', 'd.right', 'd.down', 'd.left']);
    expect(groups.single.bounds.width, greaterThan(0));
    expect(groups.single.bounds.height, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long press selects the member without onGroupSelected', (
    tester,
  ) async {
    final group = KeyGroups.dPad(id: 'd');
    final layout = KeyboardLayout(
      'dpad',
      RowNode([LayoutChild.flex(group, 1)]),
    );
    final selections = <KeySelection>[];
    await _pump(
      tester,
      _keymap(layout, {
        'd.up': 'U',
        'd.right': 'R',
        'd.down': 'D',
        'd.left': 'L',
      }),
      interaction: KeyboardInteraction.select,
      onKeySelected: selections.add,
    );

    final up = _cell(tester, 'U');
    final gesture = await tester.startGesture(
      Offset(up.center.dx, up.top + up.height * 0.3),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.up();
    await tester.pump();

    expect(selections, hasLength(1));
    expect(selections.single.slotId, 'd.up');
    expect(selections.single.groupId, 'd');
    expect(tester.takeException(), isNull);
  });

  testWidgets('an empty member slot selects with its group, and a long '
      'press selects the group', (tester) async {
    final group = KeyGroups.dPad(id: 'd');
    final layout = KeyboardLayout(
      'dpad',
      RowNode([LayoutChild.flex(group, 1)]),
    );
    final selections = <KeySelection>[];
    final groups = <KeyGroupSelection>[];
    await _pump(
      tester,
      // d.down has no binding: an empty slot.
      _keymap(layout, {'d.up': 'U', 'd.right': 'R', 'd.left': 'L'}),
      interaction: KeyboardInteraction.select,
      onKeySelected: selections.add,
      onGroupSelected: groups.add,
    );

    // The down sector has no label to find; aim below the centre,
    // which the left sector's centre row and the up sector's column fix.
    final up = _cell(tester, 'U');
    final left = _cell(tester, 'L');
    final center = Offset(up.center.dx, left.center.dy);
    final downPoint = _polar(center, 180, (center.dy - up.top) * 0.6);
    await _tap(tester, downPoint);
    expect(selections, hasLength(1));
    expect(selections.single.slotId, 'd.down');
    expect(selections.single.binding, isNull);
    expect(selections.single.groupId, 'd');

    final gesture = await tester.startGesture(downPoint);
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.up();
    await tester.pump();
    expect(groups, hasLength(1));
    expect(groups.single.groupId, 'd');
    expect(selections, hasLength(1), reason: 'no second member selection');
    expect(tester.takeException(), isNull);
  });

  testWidgets('bound and empty members offer the localized group action', (
    tester,
  ) async {
    final group = KeyGroups.dPad(id: 'd');
    final layout = KeyboardLayout(
      'dpad',
      RowNode([LayoutChild.flex(group, 1)]),
    );
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      // d.down has no binding: an empty slot.
      _keymap(layout, {'d.up': 'U', 'd.right': 'R', 'd.left': 'L'}),
      interaction: KeyboardInteraction.select,
      onKeySelected: (_) {},
      onGroupSelected: (_) {},
      strings: const KeyboardStrings(
        select: 'Choisir',
        selectGroup: 'Choisir le groupe',
      ),
    );

    List<String?> labelsOf(SemanticsNode node) => [
      for (final id
          in node.getSemanticsData().customSemanticsActionIds ?? const <int>[])
        CustomSemanticsAction.getAction(id)?.label,
    ];

    final bound = labelsOf(tester.getSemantics(find.text('U')));
    expect(bound, containsAll(<String?>['Choisir', 'Choisir le groupe']));

    final empty = labelsOf(
      tester.getSemantics(find.bySemanticsLabel('d.down')),
    );
    expect(
      empty,
      containsAll(<String?>['Choisir', 'Choisir le groupe']),
      reason: 'an empty member offers the same group action as a bound one',
    );
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('a mark on a group paints on its plate and is spoken', (
    tester,
  ) async {
    final group = KeyGroups.dPad(id: 'd');
    final layout = KeyboardLayout(
      'dpad',
      RowNode([LayoutChild.flex(group, 1)]),
    );
    final marks = KeyMarks({'d': const KeyMark.success()});
    addTearDown(marks.dispose);
    await _pump(
      tester,
      _keymap(layout, {
        'd.up': 'U',
        'd.right': 'R',
        'd.down': 'D',
        'd.left': 'L',
      }),
      marks: marks,
    );
    final handle = tester.ensureSemantics();
    // The plate carries the group label with the mark's, and no member
    // repeats the mark.
    expect(find.bySemanticsLabel('D-pad, tested'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('U, tested')), findsNothing);
    handle.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the group is a semantics container for its members', (
    tester,
  ) async {
    final group = KeyGroups.dPad(id: 'd');
    final layout = KeyboardLayout(
      'dpad',
      RowNode([LayoutChild.flex(group, 1)]),
    );
    await _pump(
      tester,
      _keymap(layout, {
        'd.up': 'U',
        'd.right': 'R',
        'd.down': 'D',
        'd.left': 'L',
      }),
    );
    final handle = tester.ensureSemantics();
    expect(find.bySemanticsLabel('D-pad'), findsOneWidget);
    handle.dispose();
  });
}
