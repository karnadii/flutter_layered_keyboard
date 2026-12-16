import 'package:flutter_layered_keyboard/src/devices/engines/stick_response.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('StickResponse', () {
    test('the default response passes a vector through', () {
      const response = StickResponse();
      expect(response.apply(0.5, -0.25), (x: 0.5, y: -0.25));
    });

    test('the dead zone is removed before rescaling', () {
      const response = StickResponse(deadZone: 0.2);
      final atEdge = response.apply(0.2, 0);
      expect(atEdge.x, 0);
      expect(atEdge.y, 0);

      final justPast = response.apply(0.2001, 0);
      expect(justPast.x, greaterThan(0));
      expect(justPast.x, lessThan(0.01));

      // Halfway from the dead zone to the outer edge is halfway in output.
      final middle = response.apply(0.6, 0);
      expect(middle.x, closeTo(0.5, 1e-9));
    });

    test('the outer dead zone is where the output reaches one', () {
      const response = StickResponse(deadZone: 0.1, outerDeadZone: 0.8);
      expect(response.apply(0.8, 0).x, closeTo(1, 1e-9));
      expect(response.apply(1, 0).x, closeTo(1, 1e-9));
      expect(response.apply(0.45, 0).x, closeTo(0.5, 1e-9));
    });

    test('the output is clamped to the unit circle', () {
      const response = StickResponse();
      final out = response.apply(3, 4);
      expect(out.x, closeTo(0.6, 1e-9));
      expect(out.y, closeTo(0.8, 1e-9));
      expect(out.x * out.x + out.y * out.y, closeTo(1, 1e-9));
    });

    test('the anti dead zone lifts the output at the dead zone edge', () {
      const response = StickResponse(deadZone: 0.5, antiDeadZone: 0.25);
      final justPast = response.apply(0.5001, 0);
      expect(justPast.x, closeTo(0.25, 1e-3));
      expect(response.apply(0.75, 0).x, closeTo(0.625, 1e-9));
    });

    test('the exponent bends the curve between the zones', () {
      const linear = StickResponse(outerDeadZone: 1);
      const squared = StickResponse(exponent: 2);
      expect(linear.apply(0.5, 0).x, closeTo(0.5, 1e-9));
      expect(squared.apply(0.5, 0).x, closeTo(0.25, 1e-9));
      expect(squared.apply(0.25, 0).x, closeTo(0.0625, 1e-9));
    });

    test('the radial dead zone keeps the direction of a diagonal', () {
      const response = StickResponse(deadZone: 0.25);
      final out = response.apply(0.3, 0.3);
      expect(out.x, closeTo(out.y, 1e-12));
      expect(out.x, greaterThan(0));
    });

    test('the axial dead zone applies per axis', () {
      const response = StickResponse(
        deadZone: 0.5,
        deadZoneShape: DeadZoneShape.axial,
      );
      // Inside the radial dead zone but outside it on neither axis.
      expect(response.apply(0.4, 0.4), (x: 0.0, y: 0.0));
      // One axis past its dead zone, the other still resting.
      final out = response.apply(0.75, 0.1);
      expect(out.x, closeTo(0.5, 1e-9));
      expect(out.y, 0);
    });

    test('the axial output is clamped to the unit circle too', () {
      const response = StickResponse(deadZoneShape: DeadZoneShape.axial);
      final out = response.apply(1, 1);
      expect(out.x, closeTo(mathSqrtHalf, 1e-9));
      expect(out.y, closeTo(mathSqrtHalf, 1e-9));
    });

    test('handles non-finite and overflow-large inputs safely', () {
      const radial = StickResponse(deadZone: 0.1);
      expect(radial.apply(double.nan, 0), (x: 0.0, y: 0.0));
      expect(radial.apply(double.infinity, 0), (x: 0.0, y: 0.0));
      expect(radial.apply(0, double.negativeInfinity), (x: 0.0, y: 0.0));

      final large = radial.apply(1e200, 1e200);
      expect(large.x, closeTo(mathSqrtHalf, 1e-9));
      expect(large.y, closeTo(mathSqrtHalf, 1e-9));

      const axial = StickResponse(
        deadZone: 0.1,
        deadZoneShape: DeadZoneShape.axial,
      );
      expect(axial.apply(double.nan, double.infinity), (x: 0.0, y: 0.0));
    });

    test('validate rejects out-of-range options', () {
      expect(const StickResponse(deadZone: 0.5).validate, returnsNormally);
      expect(const StickResponse(deadZone: 1).validate, throwsArgumentError);
      expect(
        const StickResponse(deadZone: 0.6, outerDeadZone: 0.5).validate,
        throwsArgumentError,
      );
      expect(
        const StickResponse(outerDeadZone: 1.5).validate,
        throwsArgumentError,
      );
      expect(
        const StickResponse(antiDeadZone: 1).validate,
        throwsArgumentError,
      );
      expect(const StickResponse(exponent: 0).validate, throwsArgumentError);
    });

    test('responses compare by value', () {
      expect(const StickResponse(), const StickResponse());
      expect(const StickResponse(deadZone: 0.2), isNot(const StickResponse()));
      expect(
        const StickResponse(deadZone: 0.2).hashCode,
        const StickResponse(deadZone: 0.2).hashCode,
      );
    });
  });
}

const double mathSqrtHalf = 0.7071067811865476;
