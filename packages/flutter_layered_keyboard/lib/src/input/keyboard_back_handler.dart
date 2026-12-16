import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Lets the system back button and gesture close the keyboard before they
/// leave a page.
///
/// It must sit between the [WidgetsApp] and its [Navigator], as a widget
/// built by `MaterialApp.builder` does.
class KeyboardBackHandler extends StatefulWidget {
  /// Creates a handler that calls [onBack] while [isVisible] is true.
  const KeyboardBackHandler({
    super.key,
    required this.isVisible,
    required this.onBack,
    required this.child,
  });

  /// Whether the keyboard is shown.
  final ValueListenable<bool> isVisible;

  /// Hides the keyboard.
  final VoidCallback onBack;

  /// The app below.
  final Widget child;

  @override
  State<KeyboardBackHandler> createState() => _KeyboardBackHandlerState();
}

class _KeyboardBackHandlerState extends State<KeyboardBackHandler>
    with WidgetsBindingObserver {
  // What the Navigator last said, restored when the keyboard closes.
  bool _childCanHandlePop = false;
  final _GestureBlocker _blocker = _GestureBlocker();
  ModalRoute<Object?>? _blockedRoute;
  bool _handlingBackGesture = false;

  @override
  void initState() {
    super.initState();
    // Observers are asked in the order they were added, and the first to
    // handle back wins. The app's observer pops pages, so it must come after
    // this one.
    final binding = WidgetsBinding.instance;
    final app = context.findAncestorStateOfType<State<WidgetsApp>>();
    if (app case final WidgetsBindingObserver appObserver) {
      binding
        ..removeObserver(appObserver)
        ..addObserver(this)
        ..addObserver(appObserver);
    } else {
      binding.addObserver(this);
    }
    widget.isVisible.addListener(_announce);
  }

  @override
  void didUpdateWidget(KeyboardBackHandler oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isVisible == widget.isVisible) return;
    oldWidget.isVisible.removeListener(_announce);
    widget.isVisible.addListener(_announce);
  }

  @override
  void dispose() {
    widget.isVisible.removeListener(_announce);
    WidgetsBinding.instance.removeObserver(this);
    _handlingBackGesture = false;
    _unblock();
    _blocker.dispose();
    super.dispose();
  }

  /// Tells the platform whether back must be sent to the app.
  void _announce() {
    void send() {
      if (!mounted) return;
      NavigationNotification(
        canHandlePop: widget.isVisible.value || _childCanHandlePop,
      ).dispatch(context);
    }

    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => send());
    } else {
      send();
    }
  }

  @override
  Future<bool> didPopRoute() async {
    if (!widget.isVisible.value) return false;
    widget.onBack();
    return true;
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    _unblock();
    if (!widget.isVisible.value) {
      _handlingBackGesture = false;
      return false;
    }
    _handlingBackGesture = true;
    // The page's own gesture handler is asked next. A pop entry that refuses
    // makes it decline, for the length of this gesture only.
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused != null) {
      _blockedRoute = ModalRoute.of(focused)?..registerPopEntry(_blocker);
    }
    return true;
  }

  @override
  void handleCommitBackGesture() {
    final wasHandling = _handlingBackGesture;
    _handlingBackGesture = false;
    _unblock();
    if (wasHandling && widget.isVisible.value) {
      widget.onBack();
    }
  }

  @override
  void handleCancelBackGesture() {
    _handlingBackGesture = false;
    _unblock();
  }

  void _unblock() {
    _blockedRoute?.unregisterPopEntry(_blocker);
    _blockedRoute = null;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<NavigationNotification>(
      onNotification: (notification) {
        _childCanHandlePop = notification.canHandlePop;
        return widget.isVisible.value && !notification.canHandlePop;
      },
      child: widget.child,
    );
  }
}

class _GestureBlocker extends PopEntry<Object?> {
  final ValueNotifier<bool> _canPop = ValueNotifier<bool>(false);

  @override
  ValueListenable<bool> get canPopNotifier => _canPop;

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {}

  void dispose() => _canPop.dispose();
}
