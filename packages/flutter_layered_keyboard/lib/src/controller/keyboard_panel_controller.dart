import 'package:flutter/foundation.dart';

/// The open panels of one keyboard, bottom to top.
///
/// Panels are not layers: they stack beside the layer stack and never change
/// it. Reach it as `LayeredKeyboardController.panels`; the keyboard widget
/// shows the panel of [topPanelId] from its `LayeredKeyboard.panels` map.
///
/// Listening to it hears every panel opening and closing, and the keyboard
/// controller hears them too, so a keyboard that only listens to its
/// controller rebuilds just the same.
///
/// Panels open and close; the keyboard itself shows and hides (see
/// `LayeredKeyboardInputHandle`), and suggestions are dismissed.
final class KeyboardPanelController extends ChangeNotifier {
  /// Creates a panel controller.
  ///
  /// Only a `LayeredKeyboardController` creates one, for its `panels`
  /// getter; [onChanged] is the keyboard hearing about a stack change.
  @internal
  factory KeyboardPanelController.internal({void Function()? onChanged}) =>
      KeyboardPanelController._(onChanged: onChanged);

  KeyboardPanelController._({this._onChanged});

  final void Function()? _onChanged;

  /// Called after the stack changes through the public methods, so the
  /// keyboard can drop a text redirect of the panel that was on top.
  @internal
  void Function()? onStackChanged;

  final List<String> _stack = [];
  String? _backPanelId;
  bool Function()? _backHandler;
  bool _disposed = false;

  /// The ids of the open panels, from the bottom of the stack to the top.
  ///
  /// The list is a read-only copy.
  List<String> get stack => List.unmodifiable(_stack);

  /// The id of the panel on top, or null when no panel is open.
  String? get topPanelId => _stack.isEmpty ? null : _stack.last;

  /// Whether at least one panel is open.
  bool get hasOpenPanel => _stack.isNotEmpty;

  /// The panel whose back handler is registered, if any.
  @internal
  String? get backHandlerPanelId => _backPanelId;

  /// The back handler registered by [backHandlerPanelId], if any.
  @internal
  bool Function()? get backHandler => _backHandler;

  /// Opens the panel [panelId] on top of the stack.
  ///
  /// Opening the panel that is already on top does nothing. Opening another
  /// panel keeps the one below it in the stack. Opening a panel that is
  /// already in the stack returns to it, dropping the panels above it, so
  /// reopening it never nests a second copy — the emoji key while its search
  /// panel is open lands back on the picker.
  void open(String panelId) {
    if (_disposed) return;
    if (_push(panelId)) _changed();
  }

  /// Closes the panel on top, if any.
  ///
  /// Back on the keyboard closes a panel before it hides the keyboard.
  void close() {
    if (_disposed) return;
    if (_pop()) _changed();
  }

  /// Closes every panel.
  void closeAll() {
    if (_disposed) return;
    if (_clear()) _changed();
  }

  /// Replaces the panel on top with [panelId], keeping any panel below it.
  ///
  /// The menu opens its panels this way: the panel takes the menu's place,
  /// so closing it returns to what was below the menu instead of reopening
  /// the menu. A panel opened over another in the usual way still stacks,
  /// so closing it returns to the panel below. With no panel open this is
  /// [open]; replacing the panel on top with itself does nothing.
  void replaceTop(String panelId) {
    if (_disposed) return;
    if (_replaceTop(panelId)) _changed();
  }

  /// Registers [handler] as what back does first for the panel [panelId],
  /// or clears it when [handler] is null.
  ///
  /// A panel in a mode of its own, such as selecting several items, takes
  /// back for itself before the panel as a whole closes. It does nothing
  /// when [panelId] is not the top panel, so a panel that is gone or
  /// covered cannot keep taking back from the one above it. Clearing only
  /// clears this panel's own handler.
  void setBackHandler(String panelId, bool Function()? handler) {
    if (_disposed) return;
    if (handler == null) {
      if (_backPanelId == panelId) {
        _backPanelId = null;
        _backHandler = null;
      }
      return;
    }
    if (panelId != topPanelId) return;
    _backPanelId = panelId;
    _backHandler = handler;
  }

  void _changed() {
    onStackChanged?.call();
    notifyListeners();
    _onChanged?.call();
  }

  bool _push(String panelId) {
    if (_stack.isNotEmpty && _stack.last == panelId) return false;
    final existing = _stack.indexOf(panelId);
    if (existing >= 0) {
      _stack.removeRange(existing + 1, _stack.length);
    } else {
      _stack.add(panelId);
    }
    _backPanelId = null;
    _backHandler = null;
    return true;
  }

  bool _pop() {
    if (_stack.isEmpty) return false;
    _stack.removeLast();
    _backPanelId = null;
    _backHandler = null;
    return true;
  }

  bool _replaceTop(String panelId) {
    if (_stack.isEmpty) {
      _stack.add(panelId);
    } else if (_stack.last == panelId) {
      return false;
    } else {
      _stack[_stack.length - 1] = panelId;
    }
    _backPanelId = null;
    _backHandler = null;
    return true;
  }

  bool _clear() {
    if (_stack.isEmpty) return false;
    _stack.clear();
    _backPanelId = null;
    _backHandler = null;
    return true;
  }

  /// Pushes [panelId] without telling listeners, for the keyboard's own
  /// taps, which report the whole press once at their end.
  @internal
  bool pushSilent(String panelId) => _push(panelId);

  /// Pops the top panel without telling listeners.
  @internal
  bool popSilent() => _pop();

  /// Replaces the top panel without telling listeners.
  @internal
  bool replaceTopSilent(String panelId) => _replaceTop(panelId);

  /// Clears the stack without telling listeners.
  @internal
  bool clearSilent() => _clear();

  /// Tells this controller's listeners the stack changed through the silent
  /// methods, without telling the keyboard controller, which reports the
  /// change itself.
  @internal
  void emitChange() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _stack.clear();
    _backPanelId = null;
    _backHandler = null;
    super.dispose();
  }
}
