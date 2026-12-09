import '../../models/keyboard_region.dart';
import '../../models/keyboard_region_event.dart';
import 'region_contact.dart';
import 'region_engine.dart';

/// Movement, taps and two-finger scrolling of a trackpad.
final class TrackpadEngine extends RegionEngine {
  /// Creates a trackpad engine for [region].
  TrackpadEngine({
    required super.regionId,
    required super.controller,
    required TrackpadRegion super.region,
  });

  @override
  void onPointerMove(RegionContact contact, RegionContact previous) {
    final count = pointerCount;
    if (count >= 2) {
      // Resting fingers jitter by a pixel or two, so only movement past the
      // touch slop turns a two-finger tap into a scroll.
      controller.emitRegionEvent(
        TrackpadScrollEvent(
          regionId: regionId,
          delta: contact.delta / count.toDouble(),
        ),
      );
    } else {
      controller.emitRegionEvent(
        TrackpadMoveEvent(regionId: regionId, delta: contact.delta),
      );
    }
  }

  @override
  void onPointerUp(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    if (hasMoved || hasDetached) return;
    if (maxPointers == 1) {
      controller.emitRegionEvent(TrackpadTapEvent(regionId: regionId));
    } else if (maxPointers == 2) {
      controller.emitRegionEvent(TrackpadTwoFingerTapEvent(regionId: regionId));
    }
  }
}
