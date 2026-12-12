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

  test('the pixel grid decides 160 columns and snaps boundaries', () {
    final grid = PixelGrid(_size);

    expect(grid.columns, 160);
    expect(grid.pixel * grid.columns, closeTo(_size.width, 0.001));
    expect(grid.rows, 235);
    expect(grid.boundaryX(0, 17), grid.innerX0);
    expect(grid.boundaryX(17, 17), grid.innerX1);
    expect(grid.boundaryY(0, 25), grid.innerY0);
    expect(grid.boundaryY(25, 25), grid.innerY1);
    // Cell boundaries are whole pixels, strictly increasing.
    final boundaries = [for (var i = 0; i <= 17; i++) grid.boundaryX(i, 17)];
    for (var i = 1; i < boundaries.length; i++) {
      expect(boundaries[i], greaterThan(boundaries[i - 1]));
    }
    // One virtual pixel is exactly `pixel` logical pixels wide.
    expect(grid.rect(4, 4, 5, 5).width, grid.pixel);
  });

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

  test('tetris blocks rest on the bottom border', () async {
    // Seed 7's first piece hard-drops over the center columns and
    // settles on the floor: its bottom shadow strip (the darkest
    // shade) sits just above the border at the well's center. With
    // a float margin under the well this pixel would be empty.
    final engine = TetrisEngine(cols: 15, rows: 20, seed: 7)..hardDrop();
    addTearDown(engine.dispose);
    final image = await _render(
      TetrisPainter(
        engine,
        version: engine.version,
        dark: const Color(0xFF55554C),
        darker: _ink,
        mid: const Color(0xFFB9B9AE),
        light: const Color(0xFFF4F3EC),
      ),
    );
    final pixel = await _pixelAt(image, 170, 491);
    expect(
      pixel,
      0xFF000000,
      reason: 'settled block does not touch the bottom border',
    );
    image.dispose();
  });
}
