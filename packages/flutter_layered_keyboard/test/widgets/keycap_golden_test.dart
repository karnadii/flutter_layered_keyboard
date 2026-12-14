import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'tolerant_golden_comparator.dart';

/// A full board, one key of each kind, for the keycap goldens.
Keymap _boardKeymap() => Keymap(
  name: 'keycaps',
  defaultLayerName: 'base',
  layers: [
    KeyboardLayer.rows('base', [
      [
        const KeyBinding(
          action: KeyboardAction.dismissKeyboard(),
          label: 'Esc',
        ),
        for (var i = 0; i < 10; i++)
          KeyBinding.character(
            '1234567890'.split('')[i],
            shifted: r'!@#$%^&*()'.split('')[i],
          ),
        KeyBinding.character('-', shifted: '_'),
        KeyBinding.character('=', shifted: '+'),
        const RowSpan(KeyBinding.backspace(), 2),
      ],
      [
        const RowSpan(
          KeyBinding(action: KeyboardAction.tab(), label: 'Tab'),
          1.5,
        ),
        for (final letter in 'qwertyuiop'.split(''))
          KeyBinding.character(letter),
        KeyBinding.character('[', shifted: '{'),
        KeyBinding.character(']', shifted: '}'),
        RowSpan(KeyBinding.character(r'\', shifted: '|'), 1.5),
      ],
      [
        const RowSpan(
          KeyBinding(action: KeyboardAction.capsLock(), label: 'Caps'),
          1.75,
        ),
        for (final letter in 'asdfghjkl'.split(''))
          KeyBinding.character(letter),
        KeyBinding.character(';', shifted: ':'),
        KeyBinding.character("'", shifted: '"'),
        const RowSpan(KeyBinding.enter(), 2.25),
      ],
      [
        const RowSpan(KeyBinding.shift(), 2.25),
        for (final letter in 'zxcvbnm'.split('')) KeyBinding.character(letter),
        KeyBinding.character(',', shifted: '<'),
        KeyBinding.character('.', shifted: '>'),
        KeyBinding.character('/', shifted: '?'),
        const RowSpan(KeyBinding.shift(), 2.75),
      ],
      [
        RowSpan(KeyBinding.modifier(ModifierType.ctrl, label: 'Ctrl'), 1.25),
        RowSpan(KeyBinding.modifier(ModifierType.meta, label: 'Win'), 1.25),
        RowSpan(KeyBinding.modifier(ModifierType.alt, label: 'Alt'), 1.25),
        const RowSpan(KeyBinding.space(), 6.25),
        RowSpan(KeyBinding.modifier(ModifierType.alt, label: 'Alt'), 1.25),
        RowSpan(KeyBinding.modifier(ModifierType.meta, label: 'Win'), 1.25),
        const RowSpan(KeyBinding.enter(), 1.25),
        RowSpan(KeyBinding.modifier(ModifierType.ctrl, label: 'Ctrl'), 1.25),
      ],
    ]),
  ],
);

const _sculpted = SculptedKeycap();

KeyboardTheme _theme(bool dark, KeycapStyle keycap) {
  final base = dark ? KeyboardTheme.materialDark : KeyboardTheme.materialLight;
  return base.copyWith(
    keycap: keycap,
    legendLayout: const KeyLegendLayout.stacked(),
  );
}

/// Pumps the board at the golden surface size.
Future<LayeredKeyboardController> _pumpBoard(
  WidgetTester tester, {
  required KeyboardTheme theme,
  bool pressed = false,
  bool disableAnimations = false,
}) async {
  tester.view.physicalSize = const Size(900, 400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = LayeredKeyboardController(keymap: _boardKeymap());
  addTearDown(controller.dispose);
  if (pressed) controller.showPressed('auto:2:4', isPressed: true);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: disableAnimations),
            child: Center(
              child: LayeredKeyboard(
                controller: controller,
                theme: theme,
                sizing: const KeyboardSizing.units(unitSize: 56),
                interaction: pressed
                    ? KeyboardInteraction.select
                    : KeyboardInteraction.display,
                onKeySelected: pressed ? (_) {} : null,
                feedback: KeyboardFeedback.none,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

Future<void> _expectBoard(
  WidgetTester tester, {
  required bool dark,
  required KeycapStyle keycap,
  required String name,
  bool pressed = false,
  bool disableAnimations = false,
}) async {
  await _pumpBoard(
    tester,
    theme: _theme(dark, keycap),
    pressed: pressed,
    disableAnimations: disableAnimations,
  );
  await expectLater(
    find.byType(LayeredKeyboard),
    matchesGoldenFile('../goldens/keycap_$name.png'),
  );
}

/// Pumps [keymap] as a units board, so shapes keep their true proportions.
Future<void> _pumpUnits(WidgetTester tester, Keymap keymap) async {
  tester.view.physicalSize = const Size(900, 500);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = LayeredKeyboardController(keymap: keymap);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: KeymapView(
        keymap: keymap,
        controller: controller,
        theme: _theme(false, _sculpted),
        sizing: const KeyboardSizing.units(unitSize: 80),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// [count] named keys, one per tile of [canvas], by its slot id.
Keymap _tessellationKeymap(CanvasNode canvas, int count) => Keymap(
  name: 'tessellation',
  defaultLayerName: 'default',
  layouts: [KeyboardLayout('tessellation', canvas)],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'tessellation',
      bindings: {
        for (var i = 0; i < count; i++)
          (canvas.children[i].node as KeySlot).id: KeyBinding.character(
            String.fromCharCode(97 + i),
          ),
      },
    ),
  ],
);

/// Four keys turned 25 degrees about their shared centre.
CanvasNode _rotatedCluster() => CanvasNode.fitted([
  for (final (id, x, y) in [
    ('a', 1.0, 1.0),
    ('b', 2.0, 1.0),
    ('c', 1.0, 2.0),
    ('d', 2.0, 2.0),
  ])
    CanvasChild(
      KeySlot(id),
      x: x,
      y: y,
      width: 1,
      height: 1,
      rotation: 25,
      pivot: const Offset(2, 2),
    ),
], padding: 0.5);

Keymap _rotatedKeymap() => Keymap(
  name: 'rotated',
  defaultLayerName: 'default',
  layouts: [KeyboardLayout('rotated', _rotatedCluster())],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'rotated',
      bindings: {
        for (final id in ['a', 'b', 'c', 'd'])
          id: KeyBinding.character(id, label: id.toUpperCase()),
      },
    ),
  ],
);

void main() {
  late GoldenFileComparator previousComparator;

  setUpAll(() {
    previousComparator = goldenFileComparator;
    goldenFileComparator = TolerantGoldenComparator(
      Uri.file('test/widgets/keycap_golden_test.dart'),
      threshold: 0.015,
    );
  });

  tearDownAll(() {
    goldenFileComparator = previousComparator;
  });

  testWidgets('flat keycap golden, light', (tester) async {
    await _expectBoard(
      tester,
      dark: false,
      keycap: const FlatKeycap(),
      name: 'flat_light',
    );
  });

  testWidgets('flat keycap golden, dark', (tester) async {
    await _expectBoard(
      tester,
      dark: true,
      keycap: const FlatKeycap(),
      name: 'flat_dark',
    );
  });

  testWidgets('sculpted keycap golden, light', (tester) async {
    await _expectBoard(
      tester,
      dark: false,
      keycap: _sculpted,
      name: 'sculpted_light',
    );
  });

  testWidgets('sculpted keycap golden, dark', (tester) async {
    await _expectBoard(
      tester,
      dark: true,
      keycap: _sculpted,
      name: 'sculpted_dark',
    );
  });

  testWidgets('sculpted press golden', (tester) async {
    await _expectBoard(
      tester,
      dark: false,
      keycap: _sculpted,
      name: 'sculpted_pressed',
      pressed: true,
    );
  });

  testWidgets('sculpted press golden with reduced motion', (tester) async {
    await _expectBoard(
      tester,
      dark: false,
      keycap: _sculpted,
      name: 'sculpted_pressed_reduced_motion',
      pressed: true,
      disableAnimations: true,
    );
  });

  testWidgets('sculpted polygon caps golden', (tester) async {
    await _pumpUnits(
      tester,
      _tessellationKeymap(Tessellations.hexagons(rows: 4, columns: 8), 32),
    );
    await expectLater(
      find.byType(KeymapView),
      matchesGoldenFile('../goldens/keycap_sculpted_hexagons.png'),
    );
  });

  testWidgets('sculpted rotated caps golden', (tester) async {
    await _pumpUnits(tester, _rotatedKeymap());
    await expectLater(
      find.byType(KeymapView),
      matchesGoldenFile('../goldens/keycap_sculpted_rotated.png'),
    );
  });

  testWidgets('homing bump golden', (tester) async {
    final controller = LayeredKeyboardController(
      keymap: Keymap(
        name: 'homing',
        defaultLayerName: 'base',
        layers: [
          KeyboardLayer.rows('base', [
            [
              const KeyBinding(
                action: KeyboardAction.character('f'),
                style: KeyStyle(isHoming: true),
              ),
              const KeyBinding(
                action: KeyboardAction.character('j'),
                style: KeyStyle(isHoming: true),
              ),
            ],
          ]),
        ],
      ),
    );
    addTearDown(controller.dispose);
    tester.view.physicalSize = const Size(700, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(
            child: LayeredKeyboard(
              controller: controller,
              theme: _theme(false, _sculpted),
              sizing: const KeyboardSizing.units(unitSize: 90),
              feedback: KeyboardFeedback.none,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/keycap_homing.png'),
    );
  });
}
