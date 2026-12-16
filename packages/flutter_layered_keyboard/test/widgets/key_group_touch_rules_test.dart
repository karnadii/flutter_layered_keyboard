import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _theme = KeyboardTheme.materialLight.copyWith(
  keySpacing: 10,
  horizontalKeySpacing: 10,
  verticalKeySpacing: 10,
);

/// A one-layer keymap of [layout] holding [bindings].
Keymap _keymap(KeyboardLayout layout, Map<String, KeyBinding> bindings) =>
    Keymap(
      name: 'groups',
      defaultLayerName: 'default',
      layouts: [layout],
      layers: [
        KeyboardLayer(name: 'default', layoutId: layout.id, bindings: bindings),
      ],
    );

/// Character bindings for [labels] (slot id to label and character).
Map<String, KeyBinding> _chars(Map<String, String> labels) => {
  for (final entry in labels.entries)
    entry.key: KeyBinding.character(
      entry.value.toLowerCase(),
      label: entry.value,
    ),
};

class _Harness {
  _Harness(this.controller);

  final LayeredKeyboardController controller;
  final List<LayeredKeyboardEvent> events = [];

  /// Downs, taps and ups as `down:U`, `tap:U`, `up:U` by binding label.
  List<String> get log => [
    for (final event in events)
      if (event.type == LayeredKeyboardEventType.keyDown ||
          event.type == LayeredKeyboardEventType.keyTap ||
          event.type == LayeredKeyboardEventType.keyUp)
        '${switch (event.type) {
          LayeredKeyboardEventType.keyDown => 'down',
          LayeredKeyboardEventType.keyTap => 'tap',
          _ => 'up',
        }}:${event.binding.label}',
  ];

  List<String> get typed => [
    for (final event in events)
      if (event.type == LayeredKeyboardEventType.keyTap)
        if (event.effectiveAction case CharacterAction(character: final value))
          value,
  ];

  int count(String label, LayeredKeyboardEventType type) => events
      .where((event) => event.type == type && event.binding.label == label)
      .length;
}

Future<_Harness> _pump(
  WidgetTester tester,
  Keymap keymap, {
  bool enableFocusNavigation = false,
  KeyboardSizing sizing = const KeyboardSizing.stretched(),
}) async {
  final controller = LayeredKeyboardController(keymap: keymap);
  addTearDown(controller.dispose);
  final harness = _Harness(controller);
  controller.addKeyEventListener(harness.events.add);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 400,
            child: LayeredKeyboard(
              controller: controller,
              theme: _theme,
              feedback: KeyboardFeedback.none,
              sizing: sizing,
              behavior: KeyboardBehavior(
                showPressPopups: false,
                enableFocusNavigation: enableFocusNavigation,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return harness;
}

/// The cross of four arms (and an optional centre) in a 3 by 3 frame.
KeyGroupNode _cross({
  KeyGroupTouch touch = KeyGroupTouch.roll,
  bool centre = false,
}) => KeyGroupNode(
  id: 'arrows',
  width: 3,
  height: 3,
  outline: const KeyGroupOutline.union(padding: 0.08),
  touch: touch,
  members: [
    const CanvasChild(KeySlot('up'), x: 1, y: 0, width: 1, height: 1),
    const CanvasChild(KeySlot('right'), x: 2, y: 1, width: 1, height: 1),
    const CanvasChild(KeySlot('down'), x: 1, y: 2, width: 1, height: 1),
    const CanvasChild(KeySlot('left'), x: 0, y: 1, width: 1, height: 1),
    if (centre)
      const CanvasChild(KeySlot('press'), x: 1, y: 1, width: 1, height: 1),
  ],
);

const _armLabels = {'up': 'U', 'right': 'R', 'down': 'D', 'left': 'L'};

Rect _cell(WidgetTester tester, String label) => tester.getRect(
  find.byWidgetPredicate(
    (widget) => widget is LayeredKeyboardKey && widget.binding.label == label,
  ),
);

Offset _polar(Offset center, double degrees, double radius) {
  final radians = degrees * math.pi / 180;
  return center + Offset(math.sin(radians), -math.cos(radians)) * radius;
}

void main() {
  group('roll', () {
    testWidgets('rolls across all four arms and into the centre', (
      tester,
    ) async {
      final layout = KeyboardLayout(
        'cross',
        RowNode([LayoutChild.flex(_cross(centre: true), 1)]),
      );
      final harness = await _pump(
        tester,
        _keymap(layout, _chars({..._armLabels, 'press': 'P'})),
      );

      final gesture = await tester.startGesture(_cell(tester, 'U').center);
      await tester.pump();
      for (final label in ['R', 'D', 'P', 'L']) {
        await gesture.moveTo(_cell(tester, label).center);
        await tester.pump();
      }
      await gesture.up();
      await tester.pump();

      expect(harness.log, [
        'down:U',
        'tap:U',
        'up:U',
        'down:R',
        'tap:R',
        'up:R',
        'down:D',
        'tap:D',
        'up:D',
        'down:P',
        'tap:P',
        'up:P',
        'down:L',
        'tap:L',
        'up:L',
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('rolls a partitioned D-pad across sectors and centre', (
      tester,
    ) async {
      final layout = KeyboardLayout(
        'dpad',
        RowNode([
          LayoutChild.flex(
            KeyGroups.dPad(id: 'd', center: 'press', touch: KeyGroupTouch.roll),
            1,
          ),
        ]),
      );
      final harness = await _pump(
        tester,
        _keymap(
          layout,
          _chars({
            ..._armLabels.map((k, v) => MapEntry('d.$k', v)),
            'press': 'P',
          }).map((key, value) => MapEntry(key.replaceFirst('d.', 'd.'), value)),
        ),
      );
      // Slot ids are d.up etc; rebuild bindings under them plainly.
      final up = _cell(tester, 'U');
      final down = _cell(tester, 'D');
      final center = Offset(up.center.dx, (up.bottom + down.top) / 2);
      final radius = (center.dy - up.top) * 0.6;

      final gesture = await tester.startGesture(_polar(center, 0, radius));
      await tester.pump();
      for (final degrees in [90.0, 180.0, 270.0]) {
        await gesture.moveTo(_polar(center, degrees, radius));
        await tester.pump();
      }
      await gesture.moveTo(center);
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(harness.log, [
        'down:U',
        'tap:U',
        'up:U',
        'down:R',
        'tap:R',
        'up:R',
        'down:D',
        'tap:D',
        'up:D',
        'down:L',
        'tap:L',
        'up:L',
        'down:P',
        'tap:P',
        'up:P',
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('leaving the plate keeps the last member until it returns', (
      tester,
    ) async {
      final layout = KeyboardLayout(
        'canvas',
        CanvasNode(
          width: 4,
          height: 4.6,
          children: [
            CanvasChild(_cross(), x: 0.5, y: 0.8, width: 3, height: 3),
          ],
        ),
      );
      final harness = await _pump(tester, _keymap(layout, _chars(_armLabels)));

      final up = _cell(tester, 'U');
      final gesture = await tester.startGesture(up.center);
      await tester.pump();
      // Above the plate, still inside the keyboard.
      await gesture.moveTo(Offset(up.center.dx, up.top - up.height * 0.7));
      await tester.pump();
      expect(harness.log, ['down:U'], reason: 'no release outside the plate');

      await gesture.moveTo(_cell(tester, 'R').center);
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(harness.log, [
        'down:U',
        'tap:U',
        'up:U',
        'down:R',
        'tap:R',
        'up:R',
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a member held by another touch stays until its last '
        'touch leaves', (tester) async {
      final layout = KeyboardLayout(
        'cross',
        RowNode([LayoutChild.flex(_cross(), 1)]),
      );
      final harness = await _pump(tester, _keymap(layout, _chars(_armLabels)));

      final first = await tester.startGesture(_cell(tester, 'U').center);
      await tester.pump();
      final second = await tester.startGesture(_cell(tester, 'U').center);
      await tester.pump();
      expect(harness.log, ['down:U'], reason: 'one press for two touches');

      await first.moveTo(_cell(tester, 'R').center);
      await tester.pump();
      expect(harness.log, [
        'down:U',
        'down:R',
      ], reason: 'U stays down under the second touch');

      await first.up();
      await tester.pump();
      await second.moveTo(_cell(tester, 'L').center);
      await tester.pump();
      await second.up();
      await tester.pump();

      expect(harness.log, [
        'down:U',
        'down:R',
        'tap:R',
        'up:R',
        'tap:U',
        'up:U',
        'down:L',
        'tap:L',
        'up:L',
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('two touches drive two members at once', (tester) async {
      final layout = KeyboardLayout(
        'cross',
        RowNode([LayoutChild.flex(_cross(), 1)]),
      );
      final harness = await _pump(tester, _keymap(layout, _chars(_armLabels)));

      final first = await tester.startGesture(_cell(tester, 'U').center);
      await tester.pump();
      final second = await tester.startGesture(_cell(tester, 'R').center);
      await tester.pump();
      await first.moveTo(_cell(tester, 'D').center);
      await tester.pump();
      await first.up();
      await tester.pump();
      await second.up();
      await tester.pump();

      expect(harness.log, [
        'down:U',
        'down:R',
        'tap:U',
        'up:U',
        'down:D',
        'tap:D',
        'up:D',
        'tap:R',
        'up:R',
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('rolls in a rotated group', (tester) async {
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
                touch: KeyGroupTouch.roll,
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
        _keymap(layout, _chars({'y': 'Y', 'b': 'B', 'a': 'A', 'x': 'X'})),
      );

      // A quarter turn puts the top button on the right and the right
      // button at the bottom.
      final gesture = await tester.startGesture(_cell(tester, 'Y').center);
      await tester.pump();
      await gesture.moveTo(_cell(tester, 'B').center);
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(harness.log, [
        'down:Y',
        'tap:Y',
        'up:Y',
        'down:B',
        'tap:B',
        'up:B',
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('rolls at true-unit sizing', (tester) async {
      final layout = KeyboardLayout(
        'dpad',
        RowNode([
          LayoutChild.flex(
            KeyGroups.dPad(id: 'd', touch: KeyGroupTouch.roll),
            1,
          ),
        ]),
      );
      final harness = await _pump(
        tester,
        _keymap(
          layout,
          _chars({'d.up': 'U', 'd.right': 'R', 'd.down': 'D', 'd.left': 'L'}),
        ),
        sizing: const KeyboardSizing.units(unitSize: 48),
      );

      final up = _cell(tester, 'U');
      final down = _cell(tester, 'D');
      final center = Offset(up.center.dx, (up.bottom + down.top) / 2);
      final radius = (center.dy - up.top) * 0.6;
      final gesture = await tester.startGesture(_polar(center, 0, radius));
      await tester.pump();
      await gesture.moveTo(_polar(center, 90, radius));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(harness.log, [
        'down:U',
        'tap:U',
        'up:U',
        'down:R',
        'tap:R',
        'up:R',
      ]);
      expect(tester.takeException(), isNull);
    });
  });

  group('chord', () {
    testWidgets('enters and leaves every band of a four-key D-pad', (
      tester,
    ) async {
      final layout = KeyboardLayout(
        'dpad',
        RowNode([LayoutChild.flex(KeyGroups.dPad(id: 'd'), 1)]),
      );
      final harness = await _pump(
        tester,
        _keymap(
          layout,
          _chars({'d.up': 'U', 'd.right': 'R', 'd.down': 'D', 'd.left': 'L'}),
        ),
      );
      final up = _cell(tester, 'U');
      final down = _cell(tester, 'D');
      final center = Offset(up.center.dx, (up.bottom + down.top) / 2);
      final radius = (center.dy - up.top) * 0.6;

      final gesture = await tester.startGesture(_polar(center, 0, radius));
      await tester.pump();
      for (final degrees in [
        45.0,
        90.0,
        135.0,
        180.0,
        225.0,
        270.0,
        315.0,
        0.0,
      ]) {
        await gesture.moveTo(_polar(center, degrees, radius));
        await tester.pump();
      }
      await gesture.up();
      await tester.pump();

      expect(harness.log, [
        'down:U',
        'down:R',
        'tap:U',
        'up:U',
        'down:D',
        'tap:R',
        'up:R',
        'down:L',
        'tap:D',
        'up:D',
        'down:U',
        'tap:L',
        'up:L',
        'tap:U',
        'up:U',
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a touch starting in a band presses both neighbours', (
      tester,
    ) async {
      final layout = KeyboardLayout(
        'dpad',
        RowNode([LayoutChild.flex(KeyGroups.dPad(id: 'd'), 1)]),
      );
      final harness = await _pump(
        tester,
        _keymap(
          layout,
          _chars({'d.up': 'U', 'd.right': 'R', 'd.down': 'D', 'd.left': 'L'}),
        ),
      );
      final up = _cell(tester, 'U');
      final down = _cell(tester, 'D');
      final center = Offset(up.center.dx, (up.bottom + down.top) / 2);
      final radius = (center.dy - up.top) * 0.6;

      final gesture = await tester.startGesture(_polar(center, 45, radius));
      await tester.pump();
      expect(harness.count('U', LayeredKeyboardEventType.keyDown), 1);
      expect(harness.count('R', LayeredKeyboardEventType.keyDown), 1);

      await gesture.up();
      await tester.pump();
      expect(harness.count('U', LayeredKeyboardEventType.keyUp), 1);
      expect(harness.count('R', LayeredKeyboardEventType.keyUp), 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('two members chord together at the sides', (tester) async {
      final layout = const KeyboardLayout(
        'pair',
        RowNode([
          LayoutChild.flex(
            KeyGroupNode(
              id: 'pair',
              width: 3,
              height: 1,
              touch: KeyGroupTouch.chord,
              members: [
                CanvasChild(KeySlot('left'), x: 0, y: 0, width: 1, height: 1),
                CanvasChild(KeySlot('right'), x: 2, y: 0, width: 1, height: 1),
              ],
            ),
            1,
          ),
        ]),
      );
      final harness = await _pump(
        tester,
        _keymap(layout, _chars({'left': 'A', 'right': 'B'})),
      );

      final left = _cell(tester, 'A');
      final right = _cell(tester, 'B');
      final gesture = await tester.startGesture(right.center);
      await tester.pump();
      // Above the middle: the boundary between the two neighbours there.
      await gesture.moveTo(
        Offset((left.center.dx + right.center.dx) / 2, left.center.dy - 12),
      );
      await tester.pump();
      expect(harness.log, ['down:B', 'down:A']);

      await gesture.moveTo(right.center);
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(harness.log, [
        'down:B',
        'down:A',
        'tap:A',
        'up:A',
        'tap:B',
        'up:B',
      ]);
      expect(tester.takeException(), isNull);
    });
  });

  group('changes mid-press', () {
    testWidgets('a layer change mid-roll releases each press once, '
        'with no tap from the replaced bindings', (tester) async {
      final layout = KeyboardLayout(
        'dpad',
        RowNode([
          LayoutChild.flex(
            KeyGroups.dPad(id: 'd', touch: KeyGroupTouch.roll),
            1,
          ),
        ]),
      );
      Keymap keymapFor(Map<String, String> labels) => Keymap(
        name: 'two',
        defaultLayerName: 'first',
        layouts: [layout],
        layers: [
          KeyboardLayer(
            name: 'first',
            layoutId: 'dpad',
            bindings: _chars({
              'd.up': 'U',
              'd.right': 'R',
              'd.down': 'D',
              'd.left': 'L',
            }),
          ),
          KeyboardLayer(
            name: 'second',
            layoutId: 'dpad',
            bindings: _chars(labels),
          ),
        ],
      );
      final harness = await _pump(
        tester,
        keymapFor({'d.up': '1', 'd.right': '2', 'd.down': '3', 'd.left': '4'}),
      );
      final up = _cell(tester, 'U');
      final down = _cell(tester, 'D');
      final center = Offset(up.center.dx, (up.bottom + down.top) / 2);
      final radius = (center.dy - up.top) * 0.6;

      final gesture = await tester.startGesture(_polar(center, 0, radius));
      await tester.pump();
      await gesture.moveTo(_polar(center, 90, radius));
      await tester.pump();

      harness.controller.switchLayer('second');
      await tester.pumpAndSettle();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(harness.log, ['down:U', 'tap:U', 'up:U', 'down:R', 'up:R']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a keymap change mid-chord releases each press once', (
      tester,
    ) async {
      final layout = KeyboardLayout(
        'dpad',
        RowNode([LayoutChild.flex(KeyGroups.dPad(id: 'd'), 1)]),
      );
      final harness = await _pump(
        tester,
        _keymap(
          layout,
          _chars({'d.up': 'U', 'd.right': 'R', 'd.down': 'D', 'd.left': 'L'}),
        ),
      );
      final up = _cell(tester, 'U');
      final down = _cell(tester, 'D');
      final center = Offset(up.center.dx, (up.bottom + down.top) / 2);
      final radius = (center.dy - up.top) * 0.6;

      final gesture = await tester.startGesture(_polar(center, 0, radius));
      await tester.pump();
      await gesture.moveTo(_polar(center, 45, radius));
      await tester.pump();
      expect(harness.log, ['down:U', 'down:R']);

      harness.controller.keymap = _keymap(
        const KeyboardLayout(
          'plain',
          RowNode([LayoutChild.flex(KeySlot('z'), 1)]),
        ),
        _chars({'z': 'Z'}),
      );
      await tester.pumpAndSettle();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(harness.count('U', LayeredKeyboardEventType.keyDown), 1);
      expect(harness.count('U', LayeredKeyboardEventType.keyUp), 1);
      expect(harness.count('R', LayeredKeyboardEventType.keyDown), 1);
      expect(harness.count('R', LayeredKeyboardEventType.keyUp), 1);
      expect(harness.count('U', LayeredKeyboardEventType.keyTap), 0);
      expect(harness.count('R', LayeredKeyboardEventType.keyTap), 0);
      expect(harness.count('Z', LayeredKeyboardEventType.keyDown), 0);
      expect(tester.takeException(), isNull);
    });
  });

  group('behaviours and turned-off gestures', () {
    Keymap holdTapKeymap() {
      final layout = KeyboardLayout(
        'cross',
        RowNode([LayoutChild.flex(_cross(), 1)]),
      );
      return _keymap(layout, {
        ..._chars(_armLabels),
        'right': KeyBinding.holdTap(
          tap: const KeyboardAction.character('r'),
          hold: const KeyboardAction.modifier(ModifierType.ctrl),
          tappingTerm: const Duration(milliseconds: 120),
          label: 'R',
        ),
      });
    }

    testWidgets('a hold-tap member taps when rolled away quickly', (
      tester,
    ) async {
      final harness = await _pump(tester, holdTapKeymap());
      final gesture = await tester.startGesture(_cell(tester, 'U').center);
      await tester.pump();
      await gesture.moveTo(_cell(tester, 'R').center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.moveTo(_cell(tester, 'D').center);
      await tester.pump();
      expect(harness.controller.isModifierActive(ModifierType.ctrl), isFalse);

      await gesture.up();
      await tester.pump();
      expect(harness.log, [
        'down:U',
        'tap:U',
        'up:U',
        'down:R',
        'tap:R',
        'up:R',
        'down:D',
        'tap:D',
        'up:D',
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a hold-tap member holds when rolled away late', (
      tester,
    ) async {
      final harness = await _pump(tester, holdTapKeymap());
      final gesture = await tester.startGesture(_cell(tester, 'U').center);
      await tester.pump();
      await gesture.moveTo(_cell(tester, 'R').center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        harness.controller.isModifierActive(ModifierType.ctrl),
        isTrue,
        reason: 'the hold side activated while rolling onto the member',
      );

      await gesture.moveTo(_cell(tester, 'D').center);
      await tester.pump();
      expect(
        harness.controller.isModifierActive(ModifierType.ctrl),
        isFalse,
        reason: 'rolling away releases the hold',
      );

      await gesture.up();
      await tester.pump();
      expect(harness.count('R', LayeredKeyboardEventType.keyTap), 0);
      expect(harness.count('R', LayeredKeyboardEventType.keyDown), 1);
      expect(harness.count('R', LayeredKeyboardEventType.keyUp), 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a tap-dance member hears its press and release', (
      tester,
    ) async {
      final layout = KeyboardLayout(
        'cross',
        RowNode([LayoutChild.flex(_cross(), 1)]),
      );
      final harness = await _pump(
        tester,
        _keymap(layout, {
          ..._chars(_armLabels),
          'right': KeyBinding.behavior(
            const TapDanceBehavior(
              taps: [KeyboardAction.character('r')],
              tappingTerm: Duration(milliseconds: 120),
            ),
            label: 'R',
          ),
        }),
      );

      final gesture = await tester.startGesture(_cell(tester, 'U').center);
      await tester.pump();
      await gesture.moveTo(_cell(tester, 'R').center);
      await tester.pump();
      await gesture.moveTo(_cell(tester, 'D').center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await gesture.up();
      await tester.pump();

      expect(harness.count('R', LayeredKeyboardEventType.keyDown), 1);
      expect(harness.count('R', LayeredKeyboardEventType.keyUp), 1);
      expect(harness.typed, contains('r'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('alternates and the slide down stay off in a roll group', (
      tester,
    ) async {
      final layout = KeyboardLayout(
        'cross',
        RowNode([LayoutChild.flex(_cross(), 1)]),
      );
      final harness = await _pump(
        tester,
        _keymap(layout, {
          ..._chars(_armLabels),
          'up': KeyBinding.character(
            'u',
            label: 'U',
            alternates: [KeyAlternate.character('1')],
          ),
        }),
      );

      final up = _cell(tester, 'U');
      final gesture = await tester.startGesture(
        up.center + const Offset(0, -6),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.byKey(LayeredKeyboardWidgetKeys.alternateCell(0)),
        findsNothing,
        reason: 'a long press opens no alternates popup here',
      );
      // Slide down a little, still on the up member by angle.
      await gesture.moveTo(up.center + const Offset(0, 10));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(harness.typed, ['u'], reason: 'the slide types the key itself');
      expect(tester.takeException(), isNull);
    });

    testWidgets('the spacebar trackpad stays off in a roll group', (
      tester,
    ) async {
      final layout = KeyboardLayout(
        'cross',
        RowNode([LayoutChild.flex(_cross(), 1)]),
      );
      final harness = await _pump(
        tester,
        _keymap(layout, {
          ..._chars(_armLabels),
          'left': const KeyBinding.space(label: 'L'),
        }),
      );

      final left = _cell(tester, 'L');
      final gesture = await tester.startGesture(left.center);
      await tester.pump();
      await gesture.moveTo(left.center + const Offset(18, 0));
      await tester.pump();
      await gesture.moveTo(left.center + const Offset(36, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(
        harness.events.where(
          (event) =>
              event.effectiveAction is ArrowRightAction ||
              event.effectiveAction is ArrowLeftAction,
        ),
        isEmpty,
        reason: 'no cursor moves from the slide',
      );
      expect(harness.count('L', LayeredKeyboardEventType.keyDown), 1);
      expect(harness.count('L', LayeredKeyboardEventType.keyUp), 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the Backspace word swipe stays off in a roll group', (
      tester,
    ) async {
      final layout = KeyboardLayout(
        'cross',
        RowNode([LayoutChild.flex(_cross(), 1)]),
      );
      final harness = await _pump(
        tester,
        _keymap(layout, {
          ..._chars(_armLabels),
          'down': const KeyBinding.backspace(label: 'D'),
        }),
      );

      final down = _cell(tester, 'D');
      final gesture = await tester.startGesture(down.center);
      await tester.pump();
      await gesture.moveTo(down.center + const Offset(-20, 0));
      await tester.pump();
      await gesture.moveTo(down.center + const Offset(-38, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(harness.count('D', LayeredKeyboardEventType.keyTap), 1);
      expect(
        harness.events.where(
          (event) => event.effectiveAction is DeleteWordAction,
        ),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('focus', () {
    testWidgets('directional focus enters, moves inside and leaves; '
        'tab follows declaration order', (tester) async {
      final layout = KeyboardLayout(
        'around',
        CanvasNode(
          width: 5,
          height: 5,
          children: [
            const CanvasChild(KeySlot('top'), x: 2, y: 0, width: 1, height: 1),
            CanvasChild(
              KeyGroups.dPad(
                id: 'd',
                center: 'press',
                touch: KeyGroupTouch.roll,
              ),
              x: 1,
              y: 1,
              width: 3,
              height: 3,
            ),
            const CanvasChild(
              KeySlot('bottom'),
              x: 2,
              y: 4,
              width: 1,
              height: 1,
            ),
            const CanvasChild(KeySlot('left'), x: 0, y: 2, width: 1, height: 1),
            const CanvasChild(
              KeySlot('right'),
              x: 4,
              y: 2,
              width: 1,
              height: 1,
            ),
          ],
        ),
      );
      final harness = await _pump(
        tester,
        _keymap(layout, {
          ..._chars({
            'd.up': 'U',
            'd.right': 'R',
            'd.down': 'D',
            'd.left': 'L',
            'press': 'P',
          }),
          'top': KeyBinding.character('t', label: 'Top'),
          'bottom': KeyBinding.character('b', label: 'Bot'),
          'left': KeyBinding.character('l', label: 'Lft'),
          'right': KeyBinding.character('r', label: 'Rgt'),
        }),
        enableFocusNavigation: true,
      );

      void focusLabel(String label) {
        Focus.of(tester.element(find.text(label))).requestFocus();
      }

      String? focused() => harness.controller.focusedBinding?.label;

      Future<void> arrow(LogicalKeyboardKey key, String expected) async {
        await tester.sendKeyEvent(key);
        await tester.pump();
        expect(focused(), expected, reason: 'after ${key.keyLabel}');
      }

      focusLabel('Top');
      await tester.pump();
      expect(focused(), 'Top');
      await arrow(LogicalKeyboardKey.arrowDown, 'U');
      await arrow(LogicalKeyboardKey.arrowRight, 'R');
      await arrow(LogicalKeyboardKey.arrowDown, 'D');
      await arrow(LogicalKeyboardKey.arrowLeft, 'L');
      await arrow(LogicalKeyboardKey.arrowUp, 'U');
      await arrow(LogicalKeyboardKey.arrowDown, 'P');
      await arrow(LogicalKeyboardKey.arrowRight, 'R');
      await arrow(LogicalKeyboardKey.arrowLeft, 'P');
      await arrow(LogicalKeyboardKey.arrowDown, 'D');
      await arrow(LogicalKeyboardKey.arrowDown, 'Bot');
      await arrow(LogicalKeyboardKey.arrowUp, 'D');

      focusLabel('Lft');
      await tester.pump();
      await arrow(LogicalKeyboardKey.arrowRight, 'L');
      await arrow(LogicalKeyboardKey.arrowLeft, 'Lft');

      focusLabel('Rgt');
      await tester.pump();
      await arrow(LogicalKeyboardKey.arrowLeft, 'R');
      await arrow(LogicalKeyboardKey.arrowUp, 'U');
      await arrow(LogicalKeyboardKey.arrowUp, 'Top');

      // Tab order inside the group is declaration order.
      focusLabel('U');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focused(), 'R');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focused(), 'D');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focused(), 'L');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focused(), 'P');

      // Activating the focused member presses and releases it.
      focusLabel('R');
      await tester.pump();
      harness.events.clear();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(harness.controller.pressedBindings.value, hasLength(1));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(harness.log, ['down:R', 'tap:R', 'up:R']);
      expect(tester.takeException(), isNull);
    });
  });
}
