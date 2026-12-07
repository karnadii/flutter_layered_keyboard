import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Reports the size of its child after each layout that changes it.
class SizeObserver extends SingleChildRenderObjectWidget {
  /// Creates an observer that calls [onSize].
  const SizeObserver({super.key, required this.onSize, required super.child});

  /// Called after the frame in which the child got a new size.
  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSizeObserver(onSize);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderSizeObserver).onSize = onSize;
  }
}

class _RenderSizeObserver extends RenderProxyBox {
  _RenderSizeObserver(this.onSize);

  ValueChanged<Size> onSize;
  Size? _reported;

  @override
  void performLayout() {
    super.performLayout();
    if (size == _reported) return;
    _reported = size;
    final reported = size;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (attached) onSize(reported);
      })
      ..ensureVisualUpdate();
  }
}
