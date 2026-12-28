import 'package:flutter/widgets.dart';

/// Whether the focused widget handled [intent].
bool invokeOnFocus<T extends Intent>(T intent) {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return false;
  final action = Actions.maybeFind<T>(context, intent: intent);
  if (action == null) return false;
  final enabled = action is ContextAction<T>
      ? action.isEnabled(intent, context)
      : action.isEnabled(intent);
  if (!enabled) return false;
  Actions.maybeInvoke<T>(context, intent);
  return true;
}
