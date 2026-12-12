import 'dart:typed_data' show Endian;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:layerboy/breakout_engine.dart';
import 'package:layerboy/breakout_painter.dart';
import 'package:layerboy/play_frame.dart';
import 'package:layerboy/snake_engine.dart';
import 'package:layerboy/snake_painter.dart';
import 'package:layerboy/tetris_engine.dart';
import 'package:layerboy/tetris_painter.dart';
import 'package:material_ui/material_ui.dart';

const _ink = Color(0xFF000000);
const _size = Size(340, 500);

Future<ui.Image> _render(CustomPainter painter) async {
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), _size);
  return recorder.endRecording().toImage(
    _size.width.toInt(),
    _size.height.toInt(),
  );
}

Future<int> _pixelAt(ui.Image image, int x, int y) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  return data!.getUint32((y * image.width + x) * 4, Endian.little);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every game borders the same play frame', () async {
    final painters = <String, CustomPainter>{
      'snake': SnakePainter(
        SnakeEngine(),
        tickCount: 0,
        dark: const Color(0xFF55554C),
        darker: _ink,
      ),
      'breakout': BreakoutPainter(
        BreakoutEngine(),
        frame: 0,
        dark: const Color(0xFF55554C),
        darker: _ink,
        mid: const Color(0xFFB9B9AE),
      ),
      'tetris': TetrisPainter(
        TetrisEngine(cols: 15, rows: 20),
        version: 0,
        dark: const Color(0xFF55554C),
        darker: _ink,
        mid: const Color(0xFFB9B9AE),
      ),
    };

    final inset = playFrameInset.round();
    for (final entry in painters.entries) {
      final image = await _render(entry.value);
      // Top, bottom, left and right border strokes, mid-span each side.
      final spots = [
        (170, inset - 1),
        (170, _size.height.toInt() - inset),
        (inset - 1, 250),
        (_size.width.toInt() - inset, 250),
      ];
      for (final (x, y) in spots) {
        final pixel = await _pixelAt(image, x, y);
        expect(
          pixel,
          0xFF000000,
          reason: '${entry.key} border missing at ($x, $y)',
        );
      }
      image.dispose();
    }
  });
}
