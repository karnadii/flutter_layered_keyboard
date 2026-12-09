import 'package:flutter_layered_keyboard/src/devices/engines/knob_turn.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('around the knob', () {
    KnobTurn knob() => KnobTurn(radius: 50, isDragged: false);

    test('clockwise is positive', () {
      final turn = knob()..start(0, -40);
      expect(turn.move(40, 0), closeTo(90, 1e-9));
      expect(turn.move(0, -40), closeTo(-90, 1e-9));
    });

    test('passes the left side without a jump', () {
      final turn = knob()..start(-40, 4);
      expect(turn.move(-40, -4), inInclusiveRange(0, 20));
    });

    test('does not follow a finger across the middle', () {
      final turn = knob()..start(40, 0);
      expect(turn.move(2, 0), 0);
      expect(turn.move(-40, 0), 0);
      expect(turn.move(0, -40), closeTo(90, 1e-9));
    });
  });

  test('a drag up or right turns clockwise', () {
    final turn = KnobTurn(radius: 20, isDragged: true)..start(0, 0);
    expect(turn.move(0, -12), 15);
    expect(turn.move(12, -12), 15);
    expect(turn.move(0, 0), -30);
  });
}
