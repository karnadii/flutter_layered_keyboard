import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/layout/key_cutout.dart';

/// A rounded rectangle, the outline a plain key paints.
Path _rounded(Rect rect, [double radius = 6]) =>
    Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));

/// The outline of [shape] inside [cell], spaced like a polygon key.
Path _outlineOf(KeyShape shape, Rect cell, {double inset = 4}) =>
    shape.outlinePathFor(cell, inset, 6);

void main() {
  group('KeycapStyle defaults', () {
    test('a theme without a keycap is flat, with a lip at elevation 1', () {
      const theme = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
        keyColor: Color(0xFFEEEEEE),
        keyPressedColor: Color(0xFFCCCCCC),
        textColor: Color(0xFF000000),
      );
      expect(theme.keycap, const FlatKeycap());
      expect(
        theme.keycap,
        const FlatKeycap(shadow: KeyShadowStyle.keycapLip, elevation: 1),
      );
    });

    test('KeyShadowStyle keeps its name and values', () {
      expect(KeyShadowStyle.values, [
        KeyShadowStyle.keycapLip,
        KeyShadowStyle.soft,
        KeyShadowStyle.none,
      ]);
    });

    test('the factories build the same styles as the classes', () {
      expect(const KeycapStyle.flat(), const FlatKeycap());
      expect(const KeycapStyle.sculpted(), const SculptedKeycap());
      expect(
        const KeycapStyle.flat(shadow: KeyShadowStyle.none, elevation: 2),
        const FlatKeycap(shadow: KeyShadowStyle.none, elevation: 2),
      );
      expect(
        const KeycapStyle.sculpted(rimWidth: 0.2, isDished: false),
        const SculptedKeycap(rimWidth: 0.2, isDished: false),
      );
    });
  });

  group('FlatKeycap', () {
    const flat = FlatKeycap();

    test('compares by value', () {
      expect(flat, const FlatKeycap());
      expect(flat.hashCode, const FlatKeycap().hashCode);
      expect(flat, isNot(const FlatKeycap(elevation: 2)));
      expect(flat, isNot(const FlatKeycap(shadow: KeyShadowStyle.soft)));
      expect(flat, isNot(const FlatKeycap(shadowColor: Color(0xFF112233))));
    });

    test('copies with fields replaced', () {
      const tint = Color(0xFF112233);
      final styled = flat.copyWith(
        shadow: KeyShadowStyle.soft,
        elevation: 3,
        shadowColor: tint,
      );
      expect(
        styled,
        const FlatKeycap(
          shadow: KeyShadowStyle.soft,
          elevation: 3,
          shadowColor: tint,
        ),
      );
      expect(styled.copyWith(), styled);
    });

    test('lerps its elevation, colour and steps its shadow', () {
      final halfway = KeycapStyle.lerp(
        const FlatKeycap(elevation: 0),
        const FlatKeycap(elevation: 4),
        0.25,
      );
      expect(halfway, isA<FlatKeycap>());
      expect((halfway as FlatKeycap).elevation, 1);
      final shadowStep = KeycapStyle.lerp(
        const FlatKeycap(shadow: KeyShadowStyle.soft),
        const FlatKeycap(shadow: KeyShadowStyle.none),
        0.75,
      );
      expect((shadowStep as FlatKeycap).shadow, KeyShadowStyle.none);
    });

    test('scales its elevation only', () {
      final scaled = const FlatKeycap().scaled(2);
      expect((scaled as FlatKeycap).elevation, 2);
      expect(scaled.shadow, KeyShadowStyle.keycapLip);
    });

    test('keeps legends in the whole key, even on a polygon', () {
      const bounds = Rect.fromLTWH(0, 0, 100, 60);
      final outline = _outlineOf(
        const KeyShape.polygon([Offset(0, 0), Offset(1, 0), Offset(0.5, 1)]),
        bounds,
      );
      final geometry = flat.geometry(outline, bounds);
      expect(geometry.outline, same(outline));
      expect(geometry.face, same(outline));
      expect(geometry.legendBounds, bounds);
      expect(geometry.frontLegendBounds, bounds);
    });
  });

  group('SculptedKeycap', () {
    const sculpted = SculptedKeycap();

    test('has the documented defaults', () {
      expect(sculpted.lightAngle, -25);
      expect(sculpted.rimWidth, 0.13);
      expect(sculpted.faceOffset, 0.05);
      expect(sculpted.isDished, isTrue);
      expect(sculpted.pressDepth, 0.5);
    });

    test('rejects impossible proportions', () {
      expect(() => SculptedKeycap(rimWidth: 0), throwsAssertionError);
      expect(() => SculptedKeycap(rimWidth: 0.6), throwsAssertionError);
      expect(() => SculptedKeycap(faceOffset: 0.2), throwsAssertionError);
      expect(() => SculptedKeycap(pressDepth: 2), throwsAssertionError);
    });

    test('compares by value', () {
      expect(sculpted, const SculptedKeycap());
      expect(sculpted.hashCode, const SculptedKeycap().hashCode);
      expect(sculpted, isNot(const SculptedKeycap(rimWidth: 0.2)));
      expect(sculpted, isNot(const SculptedKeycap(isDished: false)));
      expect(sculpted, isNot(const FlatKeycap()));
    });

    test('copies with fields replaced', () {
      final styled = sculpted.copyWith(
        lightAngle: 30,
        rimWidth: 0.2,
        faceOffset: 0.05,
        isDished: false,
        pressDepth: 1,
      );
      expect(
        styled,
        const SculptedKeycap(
          lightAngle: 30,
          rimWidth: 0.2,
          faceOffset: 0.05,
          isDished: false,
          pressDepth: 1,
        ),
      );
      expect(styled.copyWith(), styled);
    });

    test('lerps every field', () {
      final halfway = KeycapStyle.lerp(
        const SculptedKeycap(),
        const SculptedKeycap(
          lightAngle: 60,
          rimWidth: 0.2,
          faceOffset: 0.06,
          isDished: false,
          pressDepth: 1,
        ),
        0.5,
      );
      expect(halfway, isA<SculptedKeycap>());
      final cap = halfway as SculptedKeycap;
      expect(cap.lightAngle, closeTo(17.5, 1e-9));
      expect(cap.rimWidth, closeTo(0.165, 1e-9));
      expect(cap.faceOffset, closeTo(0.055, 1e-9));
      expect(cap.isDished, isFalse);
      expect(cap.pressDepth, closeTo(0.75, 1e-9));
      // Booleans step at the halfway point.
      final early =
          KeycapStyle.lerp(
                const SculptedKeycap(),
                const SculptedKeycap(isDished: false),
                0.4,
              )
              as SculptedKeycap;
      expect(early.isDished, isTrue);
    });

    test('does not scale: its lengths are fractions of the key', () {
      expect(sculpted.scaled(3), same(sculpted));
    });

    test('sinks its face with the press', () {
      const size = Size(100, 50);
      expect(sculpted.pressOffset(size, 0), Offset.zero);
      // Half the rim of 0.13 × 50 at a full press.
      expect(sculpted.pressOffset(size, 0.5).dy, closeTo(1.625, 1e-9));
      expect(sculpted.pressOffset(size, 1).dy, closeTo(3.25, 1e-9));
      // Beyond the ends is clamped.
      expect(sculpted.pressOffset(size, 2).dy, closeTo(3.25, 1e-9));
      expect(sculpted.pressOffset(size, -1), Offset.zero);
    });
  });

  group('KeycapStyle.lerp', () {
    test('switches between kinds at the halfway point', () {
      expect(
        KeycapStyle.lerp(const FlatKeycap(), const SculptedKeycap(), 0.4),
        const FlatKeycap(),
      );
      expect(
        KeycapStyle.lerp(const FlatKeycap(), const SculptedKeycap(), 0.6),
        const SculptedKeycap(),
      );
    });

    test('null sides fall back to flat', () {
      expect(KeycapStyle.lerp(null, null, 0.5), const FlatKeycap());
      expect(
        KeycapStyle.lerp(null, const SculptedKeycap(), 0.5),
        const SculptedKeycap(),
      );
      expect(
        KeycapStyle.lerp(const SculptedKeycap(), null, 0.4),
        const SculptedKeycap(),
      );
      expect(
        KeycapStyle.lerp(const SculptedKeycap(), null, 0.5),
        const FlatKeycap(),
      );
      expect(
        KeycapStyle.lerp(const SculptedKeycap(), null, 1.0),
        const FlatKeycap(),
      );
    });
  });

  group('KeycapGeometry', () {
    test('a plain key insets its face by the rim, towards the back', () {
      const bounds = Rect.fromLTWH(0, 0, 100, 60);
      final geometry = const SculptedKeycap().geometry(
        _rounded(bounds),
        bounds,
      );
      final face = geometry.face.getBounds();
      const rim = 0.13 * 60;
      const shift = 0.05 * 60;
      expect(face.left, closeTo(rim, 0.5));
      expect(face.right, closeTo(100 - rim, 0.5));
      expect(face.top, closeTo(rim - shift, 0.5));
      expect(face.bottom, closeTo(60 - rim - shift, 0.5));
      // The face sits towards the back, so the front rim is the wider one.
      final backRim = face.top - bounds.top;
      final frontRim = bounds.bottom - face.bottom;
      expect(backRim, lessThan(frontRim));
      // Legends stay on the face.
      expect(geometry.legendBounds.left, greaterThanOrEqualTo(face.left));
      expect(geometry.legendBounds.right, lessThanOrEqualTo(face.right));
      expect(geometry.legendBounds.top, greaterThanOrEqualTo(face.top));
      expect(geometry.legendBounds.bottom, lessThanOrEqualTo(face.bottom));
      // Front legends start below the face.
      expect(geometry.frontLegendBounds.top, geometry.face.getBounds().bottom);
      expect(geometry.frontLegendBounds.bottom, bounds.bottom);
    });

    test('an ISO Enter insets its stepped outline', () {
      const bounds = Rect.fromLTWH(0, 0, 150, 100);
      final outline = _outlineOf(
        const KeyShape.polygon([
          Offset(0.33, 0),
          Offset(1, 0),
          Offset(1, 1),
          Offset(0, 1),
          Offset(0, 0.5),
          Offset(0.33, 0.5),
        ]),
        bounds,
      );
      final geometry = const SculptedKeycap().geometry(outline, bounds);
      final face = geometry.face.getBounds();
      expect(face.isEmpty, isFalse);
      expect(face.width, lessThan(outline.getBounds().width));
      expect(geometry.legendBounds.isEmpty, isFalse);
      expect(
        outline.getBounds().contains(geometry.legendBounds.topLeft),
        isTrue,
      );
    });

    test('an ellipse insets evenly', () {
      const bounds = Rect.fromLTWH(0, 0, 100, 60);
      final outline = Path()..addOval(bounds);
      final geometry = const SculptedKeycap().geometry(outline, bounds);
      final face = geometry.face.getBounds();
      const rim = 0.12 * 60;
      const shift = 0.04 * 60;
      // A circle-ish inset of an ellipse keeps its middle.
      expect(face.center.dx, closeTo(bounds.center.dx, 1));
      expect(face.center.dy, closeTo(bounds.center.dy - shift, 1));
      expect(face.width, closeTo(100 - 2 * rim, 2));
      expect(face.height, closeTo(60 - 2 * rim, 2));
    });

    test('a narrow key still gets a face', () {
      const bounds = Rect.fromLTWH(0, 0, 24, 96);
      final geometry = const SculptedKeycap().geometry(
        _rounded(bounds, 4),
        bounds,
      );
      final face = geometry.face.getBounds();
      expect(face.isEmpty, isFalse);
      expect(face.width, lessThan(bounds.width));
      expect(face.height, lessThan(bounds.height));
      expect(geometry.legendBounds.isEmpty, isFalse);
    });

    test('a deeply concave outline falls back to its bounding rectangle', () {
      // A slot narrower than twice the rim cannot be inset.
      const bounds = Rect.fromLTWH(0, 0, 200, 100);
      final points = [
        const Offset(0, 0),
        const Offset(200, 0),
        const Offset(200, 100),
        const Offset(102, 100),
        const Offset(102, 30),
        const Offset(98, 30),
        const Offset(98, 100),
        const Offset(0, 100),
      ];
      final outline = Path()..addPolygon(points, true);
      final geometry = const SculptedKeycap().geometry(outline, bounds);
      const rim = 0.13 * 100;
      const shift = 0.05 * 100;
      final face = geometry.face.getBounds();
      // The documented fallback: the outline's bounds less the rim, moved up.
      expect(face.left, closeTo(rim, 0.5));
      expect(face.top, closeTo(rim - shift, 0.5));
      expect(face.right, closeTo(200 - rim, 0.5));
      expect(face.bottom, closeTo(100 - rim - shift, 0.5));
    });

    test('a key cut out around a floating sensor keeps a face', () {
      const bounds = Rect.fromLTWH(0, 0, 100, 60);
      final outline = cutKeycap(_rounded(bounds), bounds, const [
        KeyCutout(center: Offset(10, 30), radius: 9),
      ]);
      final geometry = const SculptedKeycap().geometry(outline, bounds);
      final face = geometry.face.getBounds();
      expect(face.isEmpty, isFalse);
      expect(geometry.legendBounds.isEmpty, isFalse);
      // The face stays inside the cap.
      expect(bounds.contains(face.center), isTrue);
    });

    test('a custom cap defaults to its face bounds', () {
      const bounds = Rect.fromLTWH(0, 0, 100, 60);
      const cap = _HalfFaceKeycap();
      final geometry = cap.geometry(_rounded(bounds), bounds);
      expect(geometry.face.getBounds(), const Rect.fromLTWH(25, 15, 50, 30));
      expect(geometry.legendBounds, const Rect.fromLTWH(25, 15, 50, 30));
      expect(geometry.frontLegendBounds.top, 45);
      expect(geometry.frontLegendBounds.bottom, 60);
    });
  });

  group('KeyboardTheme keycaps', () {
    test('copyWith, equality and lerp carry it', () {
      final sculpted = KeyboardTheme.materialLight.copyWith(
        keycap: const SculptedKeycap(),
      );
      expect(sculpted.keycap, const SculptedKeycap());
      expect(sculpted, isNot(KeyboardTheme.materialLight));
      expect(
        KeyboardTheme.lerp(KeyboardTheme.materialLight, sculpted, 0.75).keycap,
        const SculptedKeycap(),
      );
    });

    test('scaled multiplies a flat elevation but not a sculpted rim', () {
      final flat = KeyboardTheme.materialLight.scaled(2);
      expect((flat.keycap as FlatKeycap).elevation, 2);
      final sculpted = KeyboardTheme.materialLight
          .copyWith(keycap: const SculptedKeycap())
          .scaled(2);
      expect(sculpted.keycap, const SculptedKeycap());
    });

    test('the presets keep their shadows as flat caps', () {
      expect(
        (KeyboardTheme.materialDark.keycap as FlatKeycap).shadow,
        KeyShadowStyle.none,
      );
      expect(
        (KeyboardTheme.materialLight.keycap as FlatKeycap).shadow,
        KeyShadowStyle.keycapLip,
      );
      expect((KeyboardTheme.windowsLight.keycap as FlatKeycap).elevation, 0.5);
    });
  });

  group('KeyStyle keycaps', () {
    const base = KeyStyle(keycap: SculptedKeycap(), isHoming: true);

    test('over merges them like every other field', () {
      expect(const KeyStyle().over(base).keycap, const SculptedKeycap());
      expect(const KeyStyle().over(base).isHoming, isTrue);
      expect(
        const KeyStyle(keycap: FlatKeycap(), isHoming: false).over(base).keycap,
        const FlatKeycap(),
      );
    });

    test('copyWith, equality and lerp carry them', () {
      expect(base.copyWith(isHoming: false).isHoming, isFalse);
      expect(
        base.copyWith(keycap: const FlatKeycap()).keycap,
        const FlatKeycap(),
      );
      expect(base, const KeyStyle(keycap: SculptedKeycap(), isHoming: true));
      expect(
        base.hashCode,
        const KeyStyle(keycap: SculptedKeycap(), isHoming: true).hashCode,
      );
      expect(KeyStyle.lerp(base, const KeyStyle(), 0.25).isHoming, isTrue);
      expect(KeyStyle.lerp(base, const KeyStyle(), 0.75).isHoming, isNull);
      expect(
        (KeyStyle.lerp(base, const KeyStyle(), 0.25).keycap as SculptedKeycap)
            .rimWidth,
        closeTo(0.13, 1e-9),
      );
    });

    test('lerp keeps a null keycap null', () {
      expect(
        KeyStyle.lerp(const KeyStyle(), const KeyStyle(), 0.5).keycap,
        isNull,
      );
      expect(
        KeyStyle.lerp(null, const KeyStyle(isHoming: true), 0.5).keycap,
        isNull,
      );
    });
  });
}

/// A custom cap that paints only its top half, through the public API.
final class _HalfFaceKeycap extends CustomKeycap {
  const _HalfFaceKeycap();

  @override
  Path face(Path outline, KeycapState state) {
    final bounds = outline.getBounds();
    return Path()..addRect(
      Rect.fromLTRB(
        bounds.left + bounds.width / 4,
        bounds.top + bounds.height / 4,
        bounds.right - bounds.width / 4,
        bounds.top + bounds.height * 3 / 4,
      ),
    );
  }

  @override
  void paint(
    Canvas canvas,
    Path outline,
    KeycapState state,
    KeycapColors colors,
  ) {
    canvas.drawPath(outline, Paint()..color = colors.key);
  }

  @override
  bool operator ==(Object other) => other is _HalfFaceKeycap;

  @override
  int get hashCode => (_HalfFaceKeycap).hashCode;
}
