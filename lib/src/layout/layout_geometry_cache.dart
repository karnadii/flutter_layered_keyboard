import 'package:flutter/foundation.dart';

import 'keyboard_layout.dart';
import 'layout_resolver.dart';

/// Remembers the last resolved layout, so it is resolved once per change.
///
/// A keyboard rebuilds for many reasons that leave its geometry alone: a
/// pressed key, a shift, a popup. Resolving only when the layout or its metrics
/// differ keeps one resolution per (layout, size, theme) instead of one per key
/// or per frame.
@internal
class LayoutGeometryCache {
  KeyboardLayout? _layout;
  LayoutMetrics? _metrics;
  LayoutResolution? _resolution;

  /// The keys and body size of [layout] for [metrics].
  ///
  /// Repeated calls with an equal layout and metrics return the same
  /// [LayoutResolution].
  LayoutResolution resolve(KeyboardLayout layout, LayoutMetrics metrics) {
    final cached = _resolution;
    if (cached != null && _layout == layout && _metrics == metrics) {
      return cached;
    }
    final resolution = resolveLayoutFully(layout, metrics);
    _layout = layout;
    _metrics = metrics;
    _resolution = resolution;
    return resolution;
  }
}
