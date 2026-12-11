import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/region_harness.dart';

const _pad = 'pad';

const _layout = KeyboardLayout(
  'regions',
  RowNode([LayoutChild.flex(RegionSlot(_pad), 1)]),
);

const _keymap = KeyboardKeymap(
  name: 'regions',
  defaultLayerName: 'default',
  layouts: {'regions': _layout},
  layers: {
    'default': KeyboardLayer(
      name: 'default',
      layoutId: 'regions',
      bindings: {},
      sensorBindings: {_pad: DirectionBinding.arrows()},
    ),
  },
  sensors: {_pad: PointingStickSensor()},
);

void main() {
  testWidgets('a pointing stick arrow moves the cursor of a real field', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(keymap: _keymap);
    addTearDown(controller.dispose);
    final text = TextEditingController(text: 'abc')
      ..selection = const TextSelection.collapsed(offset: 0);
    addTearDown(text.dispose);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => LayeredKeyboardInput(
          controller: controller,
          resolveKeymap: (_) => _keymap,
          feedback: KeyboardFeedback.none,
          child: child!,
        ),
        home: Scaffold(body: TextField(controller: text)),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    text.selection = const TextSelection.collapsed(offset: 0);
    await tester.pump();
    final focusBefore = FocusManager.instance.primaryFocus;

    final gesture = await tester.startGesture(
      tester.getCenter(regionBox(_pad)),
    );
    await tester.pump();
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(text.selection.baseOffset, 1);
    expect(
      FocusManager.instance.primaryFocus,
      focusBefore,
      reason: 'the region never takes focus from the field',
    );
  });
}
