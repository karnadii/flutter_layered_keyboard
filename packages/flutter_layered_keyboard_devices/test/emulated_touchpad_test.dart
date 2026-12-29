// ignore_for_file: experimental_member_use

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart'
    show TouchpadContactDetails;
import 'package:flutter_layered_keyboard_devices/flutter_layered_keyboard_devices.dart';
import 'package:flutter_layered_keyboard_devices/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import 'device_harness.dart';

void main() {
  late FakeEmulationScheduler clock;
  late EmulatedDevices devices;
  late EmulatedInputSource source;
  late List<EmulatedDeviceEvent> events;

  setUp(() {
    clock = FakeEmulationScheduler();
    devices = EmulatedDevices(
      touchpad: const EmulatedTouchpadConfig(
        widthMm: 100,
        heightMm: 65,
        maxContacts: 2,
      ),
      clock: clock,
      scheduler: clock,
    );
    source = devices.attach();
    events = recordEvents(devices);
  });

  tearDown(() => devices.dispose());

  List<TouchpadFrameEvent> frames() =>
      events.whereType<TouchpadFrameEvent>().toList();

  test('assigns the lowest free slot and recycles it', () {
    source.touchDown(
      const TouchpadContactDetails(pointerId: 10, x: 0.1, y: 0.2),
    );
    source.touchDown(
      const TouchpadContactDetails(pointerId: 20, x: 0.3, y: 0.4),
    );

    expect(frames().last.contacts.map((contact) => contact.id), [0, 1]);

    source.touchUp(10);
    final lift = frames().last;
    expect(lift.contacts.map((contact) => (contact.id, contact.isTouching)), [
      (0, false),
      (1, true),
    ]);

    source.touchDown(
      const TouchpadContactDetails(pointerId: 30, x: 0.5, y: 0.6),
    );
    final next = frames().last;
    expect(next.contacts.map((contact) => contact.id), [0, 1]);
    expect(next.contacts.first.x, 0.5);
  });

  test('ignores contacts beyond the maximum', () {
    source.touchDown(
      const TouchpadContactDetails(pointerId: 10, x: 0.1, y: 0.1),
    );
    source.touchDown(
      const TouchpadContactDetails(pointerId: 20, x: 0.2, y: 0.2),
    );
    final count = frames().length;

    source.touchDown(
      const TouchpadContactDetails(pointerId: 30, x: 0.3, y: 0.3),
    );

    expect(frames(), hasLength(count));
    expect(devices.touchpad!.state.value.contacts, hasLength(2));
  });

  test('a lift emits one frame with the contact not touching', () {
    source.touchDown(
      const TouchpadContactDetails(pointerId: 10, x: 0.5, y: 0.5),
    );
    source.touchUp(10);

    final frame = frames().last;
    expect(frame.contacts.single.isTouching, isFalse);
    expect(frame.contacts.single.isConfident, isTrue);
    expect(devices.touchpad!.state.value.contacts, isEmpty);

    source.touchUp(10);
    expect(frames().last, frame);
  });

  test('a cancel emits a frame that is not confident', () {
    source.touchDown(
      const TouchpadContactDetails(pointerId: 10, x: 0.5, y: 0.5),
    );
    source.touchCancel(10);

    final frame = frames().last;
    expect(frame.contacts.single.isTouching, isFalse);
    expect(frame.contacts.single.isConfident, isFalse);
  });

  test('the button is in frames and the snapshot', () {
    source.setTouchpadButton(true);
    source.setTouchpadButton(true);

    expect(frames(), hasLength(1));
    expect(frames().single.isButtonPressed, isTrue);
    expect(devices.touchpad!.state.value.isButtonPressed, isTrue);

    source.setTouchpadButton(false);
    expect(frames().last.isButtonPressed, isFalse);
  });

  test('clamps the position from 0 to 1', () {
    source.touchDown(const TouchpadContactDetails(pointerId: 10, x: -1, y: 2));

    final contact = devices.touchpad!.state.value.contacts.single;
    expect(contact.x, 0);
    expect(contact.y, 1);
  });

  test('keeps omitted pressure and radius on a move', () {
    source.touchDown(
      const TouchpadContactDetails(
        pointerId: 10,
        x: 0.1,
        y: 0.1,
        pressure: 0.5,
        radius: 0.2,
      ),
    );
    source.touchMove(
      const TouchpadContactDetails(pointerId: 10, x: 0.2, y: 0.2),
    );

    var contact = devices.touchpad!.state.value.contacts.single;
    expect(contact.pressure, 0.5);
    expect(contact.radius, 0.2);

    source.touchMove(
      const TouchpadContactDetails(
        pointerId: 10,
        x: 0.3,
        y: 0.3,
        pressure: 0.9,
      ),
    );
    contact = devices.touchpad!.state.value.contacts.single;
    expect(contact.pressure, 0.9);
    expect(contact.radius, 0.2);
  });

  test('stamps frames with the clock time', () {
    clock.advance(const Duration(milliseconds: 7));
    source.touchDown(
      const TouchpadContactDetails(pointerId: 10, x: 0.5, y: 0.5),
    );

    expect(frames().last.scanTime, const Duration(milliseconds: 7));
  });

  test('detach lifts only the contacts of that source', () {
    final other = devices.attach();
    source.touchDown(
      const TouchpadContactDetails(pointerId: 10, x: 0.1, y: 0.1),
    );
    other.touchDown(
      const TouchpadContactDetails(pointerId: 20, x: 0.2, y: 0.2),
    );

    source.detach();

    expect(
      frames().last.contacts.map((contact) => (contact.id, contact.isTouching)),
      [(0, false), (1, true)],
    );
    expect(devices.touchpad!.state.value.contacts.single.id, 1);
  });

  test('releaseAll lifts every contact', () {
    source.touchDown(
      const TouchpadContactDetails(pointerId: 10, x: 0.1, y: 0.1),
    );
    source.touchDown(
      const TouchpadContactDetails(pointerId: 20, x: 0.2, y: 0.2),
    );

    devices.releaseAll();

    expect(devices.touchpad!.state.value.contacts, isEmpty);
    expect(
      frames().map(
        (frame) => frame.contacts
            .where((contact) => !contact.isTouching)
            .map((contact) => contact.id)
            .toList(),
      ),
      [
        [],
        [],
        [0],
        [1],
      ],
    );
  });

  test('the button stays pressed while any source holds it', () {
    final other = devices.attach();
    source.setTouchpadButton(true);
    other.setTouchpadButton(true);
    source.setTouchpadButton(false);
    expect(devices.touchpad!.state.value.isButtonPressed, isTrue);
    other.setTouchpadButton(false);
    expect(devices.touchpad!.state.value.isButtonPressed, isFalse);
  });

  test('detach and releaseAll release the button', () {
    final other = devices.attach();
    other.setTouchpadButton(true);
    other.detach();
    expect(devices.touchpad!.state.value.isButtonPressed, isFalse);
    expect(frames().last.isButtonPressed, isFalse);

    source.setTouchpadButton(true);
    devices.releaseAll();
    expect(devices.touchpad!.state.value.isButtonPressed, isFalse);
    expect(frames().last.isButtonPressed, isFalse);
  });

  test('ignores non-finite contact coordinates', () {
    source.touchDown(
      const TouchpadContactDetails(pointerId: 10, x: 0.4, y: 0.6),
    );
    final count = frames().length;

    for (final bad in [double.nan, double.infinity, double.negativeInfinity]) {
      source.touchDown(TouchpadContactDetails(pointerId: 20, x: bad, y: 0.5));
      source.touchDown(TouchpadContactDetails(pointerId: 20, x: 0.5, y: bad));
      source.touchDown(TouchpadContactDetails(pointerId: 10, x: bad, y: 0.5));
      source.touchMove(TouchpadContactDetails(pointerId: 10, x: 0.5, y: bad));
    }

    expect(frames(), hasLength(count));
    final contacts = devices.touchpad!.state.value.contacts;
    expect(contacts, hasLength(1));
    expect(contacts.single.x, 0.4);
    expect(contacts.single.y, 0.6);
  });

  test('ignores non-finite pressure and radius', () {
    for (final bad in [double.nan, double.infinity, double.negativeInfinity]) {
      source.touchDown(
        TouchpadContactDetails(
          pointerId: 10,
          x: 0.2,
          y: 0.3,
          pressure: bad,
          radius: bad,
        ),
      );
      var contact = devices.touchpad!.state.value.contacts.single;
      expect(contact.pressure, isNull);
      expect(contact.radius, isNull);

      source.touchMove(
        const TouchpadContactDetails(
          pointerId: 10,
          x: 0.3,
          y: 0.4,
          pressure: 0.5,
          radius: 0.2,
        ),
      );
      source.touchMove(
        TouchpadContactDetails(
          pointerId: 10,
          x: 0.4,
          y: 0.5,
          pressure: bad,
          radius: bad,
        ),
      );
      contact = devices.touchpad!.state.value.contacts.single;
      expect(contact.pressure, 0.5);
      expect(contact.radius, 0.2);
      source.touchUp(10);
    }
  });

  test('rejects non-finite dimensions in EmulatedTouchpadConfig', () {
    for (final bad in [double.nan, double.infinity, double.negativeInfinity]) {
      expect(
        () => EmulatedTouchpadConfig(widthMm: bad, heightMm: 65),
        throwsAssertionError,
      );
      expect(
        () => EmulatedTouchpadConfig(widthMm: 100, heightMm: bad),
        throwsAssertionError,
      );
    }
  });
}
