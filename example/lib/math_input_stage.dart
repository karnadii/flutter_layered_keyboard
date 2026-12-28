import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Function names a typed word converts to when a delimiter follows:
/// the word is replaced by the name and an open parenthesis, so the
/// cursor sits inside the argument the typist is about to write.
const _functionNames = <String, String>{
  'sin': 'sin',
  'cos': 'cos',
  'tan': 'tan',
  'csc': 'csc',
  'sec': 'sec',
  'cot': 'cot',
  'asin': 'asin',
  'acos': 'acos',
  'atan': 'atan',
  'acsc': 'acsc',
  'asec': 'asec',
  'acot': 'acot',
  'sinh': 'sinh',
  'cosh': 'cosh',
  'tanh': 'tanh',
  'csch': 'csch',
  'sech': 'sech',
  'coth': 'coth',
  'ln': 'ln',
  'log': 'log',
  'log2': 'log2',
  'log10': 'log10',
  'exp': 'exp',
  'sqrt': 'sqrt',
  'cbrt': 'cbrt',
  'abs': 'abs',
  'norm': 'norm',
  'floor': 'floor',
  'ceil': 'ceil',
  'min': 'min',
  'max': 'max',
  'mod': 'mod',
  'gcd': 'gcd',
  'lcm': 'lcm',
  'round': 'round',
  'lim': 'lim',
  'sum': 'sum',
  'prod': 'prod',
  'int': 'int',
  'iint': 'iint',
  'diff': 'diff',
  'partial': 'partial',
  'nthroot': 'root',
  'root': 'root',
};

/// Words a typed delimiter converts to a single symbol, the delimiter
/// then typing after it as usual.
const _constants = <String, String>{
  'pi': 'π',
  'tau': 'τ',
  'theta': 'θ',
  'phi': 'φ',
  'infty': '∞',
  'infinity': '∞',
  'degrees': '°',
};

/// Converts typed function names and constants as you type, after
/// Desmos: `sin` followed by `(` becomes `sin(` with the cursor inside,
/// `pi` followed by `+` becomes `π+`.
///
/// A known name followed by any non-word character (a parenthesis, an
/// operator, a space) converts. Function names swallow the trigger —
/// the cursor is inside their argument, where an operator would be
/// wrong — and gain an open parenthesis. Constants convert and let the
/// trigger type after them. Anything else is left to the pipeline.
final class MathInputStage extends InputStage {
  /// Creates the stage.
  const MathInputStage();

  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) {
    final trigger = _triggerOf(event);
    if (trigger == null) return false;
    final range = SuggestionQuery.wordRange(target.value);
    if (range.isCollapsed || range.start < 0) return false;
    final text = target.value.text;
    if (range.end > text.length) return false;
    final word = text.substring(range.start, range.end).toLowerCase();
    final function = _functionNames[word];
    if (function != null) {
      target.replaceRange(range, '$function(');
      return true;
    }
    if (word == 'frac') {
      target.replaceRange(range, '(');
      return true;
    }
    final constant = _constants[word];
    if (constant == null) return false;
    target.replaceRange(range, constant);
    return false;
  }

  @override
  void reset() {}

  @override
  void dispose() {}

  /// The single non-word character [event] types, or null when it types
  /// a word character or edits something else entirely.
  static String? _triggerOf(LayeredKeyboardEvent event) {
    final action = event.effectiveAction;
    final String? typed = switch (action) {
      CharacterAction(character: final value) => event.character ?? value,
      SpaceAction() => ' ',
      MacroAction(:final value) => value.length == 1 ? value : null,
      _ => null,
    };
    if (typed == null || typed.length != 1) return null;
    if (RegExp(r"[\p{L}\p{N}\p{M}']", unicode: true).hasMatch(typed)) {
      return null;
    }
    return typed;
  }
}
