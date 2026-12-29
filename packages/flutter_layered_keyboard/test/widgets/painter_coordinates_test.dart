import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/layout/key_cutout.dart';
import 'package:flutter_layered_keyboard/src/widgets/keycap_painter.dart';
import 'package:flutter_layered_keyboard/src/widgets/sensor_painters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SectoredPlatePainter with cutouts', () {
    test('does not clip away a plate positioned far from the origin', () async {
      const origin = Offset(200, 200);
      final plateRect = Rect.fromLTWH(origin.dx, origin.dy, 80, 80);
      final path = Path()..addRect(plateRect);
      final painter = SectoredPlatePainter(
        path: path,
        color: const Color(0xFFFF0000),
        scaleFactor: 1,
        cutouts: [KeyCutout(center: origin + const Offset(10, 10), radius: 5)],
        origin: origin,
      );

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      painter.paint(canvas, const Size(80, 80));
      final picture = recorder.endRecording();
      final image = await picture.toImage(80, 80);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      picture.dispose();
      image.dispose();

      // Center of the plate (40, 40) is away from the cutout at (10, 10), so
      // it must be painted opaque red instead of clipped out.
      final offset = (40 * 80 + 40) * 4;
      expect(bytes!.getUint8(offset), 0xFF);
      expect(bytes.getUint8(offset + 3), 0xFF);
    });
  });

  group('HomingPainter', () {
    test('deflates the box by inset rather than inflating outside it', () async {
      // With a 20px inset on a 60x60 box, the deflated face is (20,20)-(40,40).
      // The homing bar must lie inside y in [20, 40], leaving y >= 45 empty.
      const painter = HomingPainter(
        color: Color(0xFF000000),
        inset: EdgeInsets.all(20),
      );
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      painter.paint(canvas, const Size(60, 60));
      final picture = recorder.endRecording();
      final image = await picture.toImage(60, 60);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      picture.dispose();
      image.dispose();

      bool hasPixelInRowRange(int yStart, int yEnd) {
        for (var y = yStart; y < yEnd; y++) {
          for (var x = 0; x < 60; x++) {
            if (bytes!.getUint8((y * 60 + x) * 4 + 3) > 0) return true;
          }
        }
        return false;
      }

      expect(hasPixelInRowRange(20, 40), isTrue);
      expect(hasPixelInRowRange(41, 60), isFalse);
    });

    testWidgets(
      'sculpted homing key passes unshifted legendBounds to HomingPainter',
      (tester) async {
        final keymap = Keymap(
          name: 'sculpted-homing',
          defaultLayerName: 'base',
          layers: [
            KeyboardLayer.rows('base', const [
              [
                KeyBinding(
                  action: KeyboardAction.character('f'),
                  label: 'f',
                  style: KeyStyle(isHoming: true),
                ),
              ],
            ]),
          ],
        );
        final controller = LayeredKeyboardController(keymap: keymap);
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: MediaQuery(
              data: const MediaQueryData(size: Size(400, 800)),
              child: Center(
                child: SizedBox(
                  width: 200,
                  child: LayeredKeyboard(
                    controller: controller,
                    theme: KeyboardTheme.materialLight.copyWith(
                      keycap: const SculptedKeycap(),
                      keyPadding: const EdgeInsets.all(10),
                    ),
                    feedback: KeyboardFeedback.none,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final paintWidget = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .firstWhere((w) => w.painter is HomingPainter);
        final homing = paintWidget.painter! as HomingPainter;
        final boxSize = tester.getSize(find.byWidget(paintWidget));
        expect(homing.bounds, isNotNull);
        // The face is centered horizontally inside the full keycap box.
        expect(homing.bounds!.center.dx, closeTo(boxSize.width / 2, 1.0));
      },
    );
  });
}
