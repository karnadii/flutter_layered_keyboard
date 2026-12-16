import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

/// A sculpted cap stays cheap enough to draw on a whole board.
void main() {
  testWidgets('a sculpted key draws no blurred path and clips nothing', (
    tester,
  ) async {
    // Tests drop shadow blur by default, which would hide what is measured.
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    await pumpRows(
      tester,
      [
        [KeyBinding.character('a')],
      ],
      theme: KeyboardTheme.materialLight.copyWith(
        keycap: const SculptedKeycap(),
      ),
    );

    final painter = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((widget) => widget.painter)
        .firstWhere((painter) => '${painter.runtimeType}' == 'KeycapPainter')!;
    final canvas = TestRecordingCanvas();
    painter.paint(canvas, const Size(40, 48));

    final calls = [for (final call in canvas.invocations) call.invocation];
    expect(
      calls.where(
        (call) =>
            call.memberName == #drawPath &&
            (call.positionalArguments.last as Paint).maskFilter != null,
      ),
      isEmpty,
    );
    expect(calls.where((call) => call.memberName == #clipPath), isEmpty);
    expect(calls.where((call) => call.memberName == #drawRRect), isNotEmpty);
    debugDisableShadows = true;
  });
}
