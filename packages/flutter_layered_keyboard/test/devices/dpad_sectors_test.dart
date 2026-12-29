import 'dart:math' as math;

import 'package:flutter_layered_keyboard/src/devices/engines/hat_switch_composer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DPadSectors', () {
    test('the origin holds nothing', () {
      expect(const DPadSectors(directions: 8).resolve(0, 0), isEmpty);
      expect(const DPadSectors().resolve(0, 0), isEmpty);
    });

    test('non-finite coordinates hold nothing', () {
      const sectors4 = DPadSectors();
      const sectors8 = DPadSectors(directions: 8);
      for (final pair in const [
        (double.nan, 0.0),
        (0.0, double.nan),
        (double.infinity, 0.0),
        (0.0, double.negativeInfinity),
      ]) {
        expect(sectors4.resolve(pair.$1, pair.$2), isEmpty);
        expect(sectors8.resolve(pair.$1, pair.$2), isEmpty);
      }
    });

    test('four directions hold one cardinal', () {
      const sectors = DPadSectors();
      expect(sectors.resolve(0, -1), {DPadDirection.up});
      expect(sectors.resolve(1, 0), {DPadDirection.right});
      expect(sectors.resolve(0, 1), {DPadDirection.down});
      expect(sectors.resolve(-1, 0), {DPadDirection.left});
    });

    test('four directions send a diagonal to the dominant axis', () {
      const sectors = DPadSectors();
      expect(sectors.resolve(1, 0.2), {DPadDirection.right});
      expect(sectors.resolve(0.2, 1), {DPadDirection.down});
    });

    test('eight directions hold two cardinals on a diagonal', () {
      const sectors = DPadSectors(directions: 8);
      expect(sectors.resolve(1, -1), {DPadDirection.up, DPadDirection.right});
      expect(sectors.resolve(-1, -1), {DPadDirection.up, DPadDirection.left});
      expect(sectors.resolve(1, 1), {DPadDirection.down, DPadDirection.right});
      expect(sectors.resolve(-1, 1), {DPadDirection.down, DPadDirection.left});
    });

    test('eight directions hold one cardinal away from the diagonal', () {
      const sectors = DPadSectors(directions: 8);
      expect(sectors.resolve(0, -1), {DPadDirection.up});
      expect(sectors.resolve(1, 0), {DPadDirection.right});
    });

    test('the diagonal angle sets how wide the diagonal sectors are', () {
      // A vector 25 degrees clockwise from up is 20 degrees from the up-right
      // diagonal.
      final angle = math.pi * 25 / 180;
      final x = math.sin(angle);
      final y = -math.cos(angle);
      expect(
        const DPadSectors(directions: 8, diagonalAngle: 30).resolve(x, y),
        {DPadDirection.up},
      );
      expect(
        const DPadSectors(directions: 8, diagonalAngle: 45).resolve(x, y),
        {DPadDirection.up, DPadDirection.right},
      );
    });

    test('validate rejects out-of-range options', () {
      expect(const DPadSectors().validate, returnsNormally);
      expect(const DPadSectors(directions: 8).validate, returnsNormally);
      expect(const DPadSectors(directions: 6).validate, throwsArgumentError);
      expect(const DPadSectors(diagonalAngle: 0).validate, throwsArgumentError);
      // An angle in radians, as it was before, is far too small.
      expect(
        const DPadSectors(diagonalAngle: math.pi / 6).validate,
        throwsArgumentError,
      );
      expect(
        const DPadSectors(diagonalAngle: 90).validate,
        throwsArgumentError,
      );
    });
  });
}
