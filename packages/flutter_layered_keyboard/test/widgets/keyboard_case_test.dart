import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/keyboard_body.dart';
import 'package:flutter_test/flutter_test.dart';

import 'tolerant_golden_comparator.dart';

const _surface = Size(600, 300);
const _caseKey = ValueKey('layered-keyboard-case');

Keymap _threeRows() => Keymap(
  name: 'case',
  defaultLayerName: 'base',
  layers: [
    KeyboardLayer.rows('base', [
      [for (final c in 'qwert'.split('')) KeyBinding.character(c)],
      [for (final c in 'asdfg'.split('')) KeyBinding.character(c)],
      [for (final c in 'zxcvb'.split('')) KeyBinding.character(c)],
    ]),
  ],
);

Keymap _tenUnitKeymap() => Keymap(
  name: 'ten',
  defaultLayerName: 'base',
  layers: [
    KeyboardLayer.rows('base', [
      [for (final c in 'qwertasdfg'.split('')) KeyBinding.character(c)],
    ]),
  ],
);

/// Two layers whose layouts differ in width and height.
Keymap _sizedLayersKeymap() => Keymap(
  name: 'sized',
  defaultLayerName: 'small',
  layers: [
    KeyboardLayer.rows('small', [
      [for (final c in 'abc'.split('')) KeyBinding.character(c)],
    ]),
    KeyboardLayer.rows('large', [
      [for (final c in 'qwert'.split('')) KeyBinding.character(c)],
      [for (final c in 'asdfg'.split('')) KeyBinding.character(c)],
    ]),
  ],
);

KeyboardTheme _caseTheme(Brightness brightness, KeyboardCaseFit fit) {
  final isDark = brightness == Brightness.dark;
  final base = isDark
      ? KeyboardTheme.materialDark
      : KeyboardTheme.materialLight;
  return base.copyWith(
    board: base.board.copyWith(
      backgroundColor: isDark
          ? const Color(0xFF0B0D10)
          : const Color(0xFFF2F3F6),
      caseTheme: KeyboardCaseTheme.physical(brightness: brightness, fit: fit),
    ),
  );
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Size size = _surface,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      debugShowCheckedModeBanner: false,
      builder: (context, _) => Align(
        alignment: Alignment.topCenter,
        child: SizedBox.fromSize(size: size, child: child),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// The board on a page of [brightness], centred with room for the case's
/// shadow, for goldens.
Widget _onPage(Brightness brightness, Widget child) => RepaintBoundary(
  key: _pageKey,
  child: ColoredBox(
    color: brightness == Brightness.dark
        ? const Color(0xFF16181C)
        : const Color(0xFFF3F3F5),
    child: Center(
      child: Padding(padding: const EdgeInsets.all(24), child: child),
    ),
  ),
);

const _pageKey = ValueKey('page');

Finder _key(String label) => find.byWidgetPredicate(
  (widget) => widget is LayeredKeyboardKey && widget.binding.label == label,
);

void main() {
  late GoldenFileComparator previousComparator;

  setUpAll(() {
    previousComparator = goldenFileComparator;
    goldenFileComparator = TolerantGoldenComparator(
      Uri.file('test/widgets/keyboard_case_test.dart'),
      threshold: 0.015,
    );
  });

  tearDownAll(() {
    goldenFileComparator = previousComparator;
  });

  for (final brightness in Brightness.values) {
    for (final fit in KeyboardCaseFit.values) {
      testWidgets('case ${fit.name} ${brightness.name} golden', (tester) async {
        await _pump(
          tester,
          _onPage(
            brightness,
            KeymapView(
              keymap: _threeRows(),
              theme: _caseTheme(brightness, fit),
              sizing: const KeyboardSizing.units(unitSize: 48, spacing: 0.06),
            ),
          ),
        );
        await expectLater(
          find.byKey(_pageKey),
          matchesGoldenFile(
            '../goldens/keyboard_case_${fit.name}_${brightness.name}.png',
          ),
        );
      });
    }
  }

  testWidgets('units scale mode fits the case padding before the unit', (
    tester,
  ) async {
    await _pump(
      tester,
      KeymapView(
        keymap: _tenUnitKeymap(),
        theme: _caseTheme(Brightness.light, KeyboardCaseFit.keys),
        sizing: const KeyboardSizing.units(minUnitSize: 10, maxUnitSize: 100),
      ),
    );
    // 600 wide, 10 units, 14 on each side: (600 - 28) / 10 = 57.2 a unit.
    final body = tester.getRect(find.byType(KeyboardBody));
    expect(body.width, closeTo(572, 0.5));
    expect(body.left, closeTo(14, 0.5));
    expect(tester.getSize(find.byKey(_caseKey)).width, closeTo(600, 0.5));
  });

  testWidgets('without a case the unit takes the whole width', (tester) async {
    await _pump(
      tester,
      KeymapView(
        keymap: _tenUnitKeymap(),
        theme: KeyboardTheme.materialLight,
        sizing: const KeyboardSizing.units(minUnitSize: 10, maxUnitSize: 100),
      ),
    );
    final body = tester.getRect(find.byType(KeyboardBody));
    expect(body.width, closeTo(600, 0.5));
    expect(body.left, closeTo(0, 0.5));
  });

  testWidgets('units scroll mode keeps the unit and scrolls the case', (
    tester,
  ) async {
    await _pump(
      tester,
      KeymapView(
        keymap: _tenUnitKeymap(),
        theme: _caseTheme(Brightness.light, KeyboardCaseFit.width),
        sizing: const KeyboardSizing.units(
          unitSize: 64,
          overflow: KeyboardUnitOverflow.scroll,
        ),
      ),
    );
    // 10 units of 64 plus 14 on each side scroll in the 600 view.
    final scrollable = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.right,
    );
    expect(scrollable, findsOneWidget);
    final position = tester.state<ScrollableState>(scrollable).position;
    expect(position.maxScrollExtent, closeTo(668 - 600, 0.5));

    final caseBefore = tester.getRect(find.byKey(_caseKey));
    final bodyBefore = tester.getRect(find.byType(KeyboardBody));
    position.jumpTo(40);
    await tester.pump();
    expect(
      tester.getRect(find.byKey(_caseKey)).left,
      closeTo(caseBefore.left - 40, 0.5),
    );
    expect(
      tester.getRect(find.byType(KeyboardBody)).left,
      closeTo(bodyBefore.left - 40, 0.5),
    );
  });

  testWidgets('a tap at a key centre hits that key inside a padded case', (
    tester,
  ) async {
    KeySelection? selected;
    await _pump(
      tester,
      KeymapView(
        keymap: _threeRows(),
        theme: _caseTheme(Brightness.light, KeyboardCaseFit.keys),
        sizing: const KeyboardSizing.units(unitSize: 48),
        interaction: KeyboardInteraction.select,
        onKeySelected: (selection) => selected = selection,
      ),
    );
    final key = _key('s');
    expect(key, findsOneWidget);
    final slotId = tester.widget<LayeredKeyboardKey>(key).slotId;
    await tester.tapAt(tester.getCenter(key));
    await tester.pump();
    expect(selected?.slotId, slotId);
  });

  testWidgets('the case does not jump when a layer changes size', (
    tester,
  ) async {
    final keymap = _sizedLayersKeymap();
    final controller = LayeredKeyboardController(keymap: keymap);
    addTearDown(controller.dispose);
    await _pump(
      tester,
      KeymapView(
        keymap: keymap,
        controller: controller,
        theme: _caseTheme(Brightness.light, KeyboardCaseFit.keys),
        sizing: const KeyboardSizing.units(unitSize: 40),
      ),
    );
    final before = tester.getRect(find.byKey(_caseKey));
    controller.switchLayer('large');
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(_caseKey)), before);
  });

  testWidgets('the board padding is applied inside the case', (tester) async {
    final controller = LayeredKeyboardController(keymap: _threeRows());
    addTearDown(controller.dispose);
    final base = _caseTheme(Brightness.light, KeyboardCaseFit.keys);
    Future<Rect> caseRectWith(EdgeInsets padding) async {
      await _pump(
        tester,
        LayeredKeyboard(
          controller: controller,
          theme: base.copyWith(board: base.board.copyWith(padding: padding)),
          feedback: KeyboardFeedback.none,
        ),
      );
      return tester.getRect(find.byKey(_caseKey));
    }

    final without = await caseRectWith(EdgeInsets.zero);
    final padded = await caseRectWith(const EdgeInsets.all(10));
    // The case wraps the key area, so padding inside it makes the case taller.
    // Were the padding outside the case, its rect would not change.
    expect(padded.height, greaterThan(without.height + 10));
  });

  testWidgets('the case surrounds the key area, not the toolbar', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(keymap: _threeRows());
    addTearDown(controller.dispose);
    await _pump(
      tester,
      LayeredKeyboard(
        controller: controller,
        theme: _caseTheme(Brightness.light, KeyboardCaseFit.width),
        feedback: KeyboardFeedback.none,
        toolbar: const KeyboardToolbar(
          tabs: [KeyboardToolbarTab.layer('base', label: 'ABC')],
        ),
      ),
      size: const Size(600, 400),
    );
    final toolbar = tester.getRect(find.byType(KeyboardToolbar));
    final keyboardCase = tester.getRect(find.byKey(_caseKey));
    expect(keyboardCase.top, greaterThanOrEqualTo(toolbar.bottom));
    expect(keyboardCase.height, greaterThan(0));
  });
}
