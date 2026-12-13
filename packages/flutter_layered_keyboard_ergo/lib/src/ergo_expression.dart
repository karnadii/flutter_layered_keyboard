import 'dart:math' as math;

import 'ergo_exceptions.dart';

/// Evaluates [value] as a number in [units]: a number is itself, a
/// string is an arithmetic expression over the units.
///
/// Expressions support `+`, `-`, `*`, `/`, `^`, parentheses, unary
/// minus, implicit multiplication (`2u` is `2 * u`), the functions
/// `sin`, `cos`, `tan`, `asin`, `acos`, `atan`, `sqrt`, `abs`, `min`
/// and `max` (trigonometry in radians), the `deg` suffix, `pi`, and
/// `triangle_sss` / `triangle_asa`.
double ergoEvalValue(Object? value, Map<String, double> units, String field) {
  if (value is num) {
    final result = value.toDouble();
    if (!result.isFinite) {
      throw ErgoFormatException('expected a finite number', field: field);
    }
    return result;
  }
  if (value is String) return ergoEvalExpression(value, units, field: field);
  throw ErgoFormatException(
    'expected a number or an expression string',
    field: field,
  );
}

/// Evaluates the expression [source] over [units].
///
/// Throws an [ErgoFormatException] on a syntax error, an unknown
/// name (a unit may only refer to units defined before it) or a
/// non-finite result.
double ergoEvalExpression(
  String source,
  Map<String, double> units, {
  String? field,
}) {
  final result = _Parser(source, units, field).parse();
  if (!result.isFinite) {
    throw ErgoFormatException(
      'expression "$source" is not finite',
      field: field,
    );
  }
  return result;
}

/// Evaluates [source], or returns null when it is not a numeric
/// expression — for example a point name used as an anchor.
double? ergoTryEvalExpression(String source, Map<String, double> units) {
  try {
    return ergoEvalExpression(source, units);
  } on ErgoFormatException {
    return null;
  }
}

enum _Kind { number, ident, op, lparen, rparen, comma, end }

class _Tok {
  const _Tok(this.kind, this.text, [this.value = 0]);
  final _Kind kind;
  final String text;
  final double value;
}

class _Parser {
  _Parser(String source, this._units, this._field)
    : _toks = _tokenize(source, _field, source),
      _source = source;

  final List<_Tok> _toks;
  final String _source;
  final Map<String, double> _units;
  final String? _field;
  int _pos = 0;

  _Tok get _peek => _toks[_pos];
  _Tok _next() => _toks[_pos++];

  ErgoFormatException _bad(String reason) =>
      ErgoFormatException('$reason in expression "$_source"', field: _field);

  double parse() {
    final value = _add();
    if (_peek.kind != _Kind.end) {
      throw _bad('unexpected "${_peek.text}"');
    }
    return value;
  }

  double _add() {
    var left = _mul();
    while (_peek.kind == _Kind.op && (_peek.text == '+' || _peek.text == '-')) {
      final op = _next().text;
      final right = _mul();
      left = op == '+' ? left + right : left - right;
    }
    return left;
  }

  bool _startsPrimary() =>
      _peek.kind == _Kind.number ||
      _peek.kind == _Kind.ident ||
      _peek.kind == _Kind.lparen;

  double _mul() {
    var left = _unary();
    while (true) {
      if (_peek.kind == _Kind.op &&
          (_peek.text == '*' || _peek.text == '/' || _peek.text == '%')) {
        final op = _next().text;
        final right = _unary();
        left = switch (op) {
          '*' => left * right,
          '/' => left / right,
          _ => left % right,
        };
      } else if (_startsPrimary()) {
        left *= _unary();
      } else {
        return left;
      }
    }
  }

  double _unary() {
    if (_peek.kind == _Kind.op && _peek.text == '-') {
      _next();
      return -_unary();
    }
    if (_peek.kind == _Kind.op && _peek.text == '+') {
      _next();
      return _unary();
    }
    return _power();
  }

  double _power() {
    final base = _postfix();
    if (_peek.kind == _Kind.op && _peek.text == '^') {
      _next();
      final exponent = _unary();
      return math.pow(base, exponent).toDouble();
    }
    return base;
  }

  double _postfix() {
    final value = _primary();
    while (_peek.kind == _Kind.ident && _peek.text == 'deg') {
      _next();
    }
    return value;
  }

  double _primary() {
    final tok = _peek;
    if (tok.kind == _Kind.number) {
      _next();
      return tok.value;
    }
    if (tok.kind == _Kind.lparen) {
      _next();
      final value = _add();
      if (_peek.kind != _Kind.rparen) throw _bad('expected ")"');
      _next();
      return value;
    }
    if (tok.kind == _Kind.ident) {
      _next();
      if (_peek.kind == _Kind.lparen) {
        _next();
        final args = <double>[];
        if (_peek.kind != _Kind.rparen) {
          while (true) {
            args.add(_add());
            if (_peek.kind != _Kind.comma) break;
            _next();
          }
        }
        if (_peek.kind != _Kind.rparen) throw _bad('expected ")"');
        _next();
        return _call(tok.text, args);
      }
      final known = _units[tok.text];
      if (known != null) return known;
      switch (tok.text) {
        case 'pi':
          return math.pi;
        case 'e':
          return math.e;
        case 'tau':
          return 2 * math.pi;
      }
      throw _bad('unknown name "${tok.text}"');
    }
    throw _bad('expected a number, a name or "("');
  }

  double _call(String name, List<double> args) {
    double one(double Function(double) fn) {
      if (args.length != 1) {
        throw _bad('function "$name" expects 1 argument, got ${args.length}');
      }
      return fn(args.single);
    }

    double three(String fnName, double Function(double, double, double) fn) {
      if (args.length != 3) {
        throw _bad(
          'function "$fnName" expects 3 arguments, got ${args.length}',
        );
      }
      return fn(args[0], args[1], args[2]);
    }

    void positive(String fnName, List<String> names) {
      for (var i = 0; i < args.length; i++) {
        if (!(args[i] > 0) || !args[i].isFinite) {
          throw _bad(
            'argument "${names[i]}" of "$fnName" must be a positive '
            'finite number',
          );
        }
      }
    }

    return switch (name) {
      'sin' => one(math.sin),
      'cos' => one(math.cos),
      'tan' => one(math.tan),
      'asin' => one(math.asin),
      'acos' => one(math.acos),
      'atan' => one(math.atan),
      'sqrt' => one(math.sqrt),
      'abs' => one((v) => v.abs()),
      'atan2' =>
        args.length == 2
            ? math.atan2(args[0], args[1])
            : throw _bad('function "atan2" expects 2 arguments'),
      'min' => _extreme(args, name, math.min),
      'max' => _extreme(args, name, math.max),
      'triangle_sss' => three(name, (a, b, c) {
        positive(name, const ['opposite_side', 'side', 'other_side']);
        final longest = math.max(a, math.max(b, c));
        final x = a / longest;
        final y = b / longest;
        final z = c / longest;
        if (!(x < y + z && y < x + z && z < x + y)) {
          throw _bad(
            'sides in "triangle_sss" must form a non-degenerate triangle',
          );
        }
        final angle =
            math.acos(((y * y + z * z - x * x) / (2 * y * z)).clamp(-1, 1)) *
            180 /
            math.pi;
        if (!(angle > 0 && angle < 180)) {
          throw _bad(
            'sides in "triangle_sss" must form a non-degenerate triangle',
          );
        }
        return angle;
      }),
      'triangle_asa' => three(name, (a, side, b) {
        positive(name, const ['opposite_angle', 'side', 'other_angle']);
        final third = 180 - a - b;
        if (!(third > 0 && third < 180)) {
          throw _bad(
            'angles in "triangle_asa" must form a triangle with a sum '
            'below 180 degrees',
          );
        }
        final length =
            side *
            math.sin(a * math.pi / 180) /
            math.sin(third * math.pi / 180);
        if (!(length > 0) || !length.isFinite) {
          throw _bad('result of "triangle_asa" must be a positive number');
        }
        return length;
      }),
      _ => throw _bad('unknown function "$name"'),
    };
  }

  double _extreme(
    List<double> args,
    String name,
    double Function(double, double) fn,
  ) {
    if (args.isEmpty) {
      throw _bad('function "$name" expects at least 1 argument');
    }
    var result = args.first;
    for (final arg in args.skip(1)) {
      result = fn(result, arg);
    }
    return result;
  }
}

List<_Tok> _tokenize(String source, String? field, String whole) {
  ErgoFormatException bad(String reason) =>
      ErgoFormatException('$reason in expression "$whole"', field: field);
  bool isDigit(int c) => c >= 0x30 && c <= 0x39;
  bool isIdentStart(int c) =>
      (c >= 0x41 && c <= 0x5A) ||
      (c >= 0x61 && c <= 0x7A) ||
      c == 0x5F ||
      c == 0x24;
  bool isIdentPart(int c) => isIdentStart(c) || isDigit(c);

  final toks = <_Tok>[];
  var i = 0;
  while (i < source.length) {
    final c = source.codeUnitAt(i);
    if (c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D) {
      i++;
      continue;
    }
    if (isDigit(c) ||
        (c == 0x2E &&
            i + 1 < source.length &&
            isDigit(source.codeUnitAt(i + 1)))) {
      final start = i;
      var seenDot = false;
      while (i < source.length) {
        final d = source.codeUnitAt(i);
        if (isDigit(d)) {
          i++;
        } else if (d == 0x2E && !seenDot) {
          seenDot = true;
          i++;
        } else {
          break;
        }
      }
      if (i < source.length &&
          (source.codeUnitAt(i) == 0x65 || source.codeUnitAt(i) == 0x45)) {
        var j = i + 1;
        if (j < source.length &&
            (source.codeUnitAt(j) == 0x2B || source.codeUnitAt(j) == 0x2D)) {
          j++;
        }
        if (j < source.length && isDigit(source.codeUnitAt(j))) {
          i = j;
          while (i < source.length && isDigit(source.codeUnitAt(i))) {
            i++;
          }
        }
      }
      final text = source.substring(start, i);
      final value = double.tryParse(text);
      if (value == null) throw bad('bad number "$text"');
      toks.add(_Tok(_Kind.number, text, value));
      continue;
    }
    if (isIdentStart(c)) {
      final start = i;
      while (i < source.length && isIdentPart(source.codeUnitAt(i))) {
        i++;
      }
      toks.add(_Tok(_Kind.ident, source.substring(start, i)));
      continue;
    }
    final ch = source[i];
    switch (ch) {
      case '(':
        toks.add(_Tok(_Kind.lparen, ch));
      case ')':
        toks.add(_Tok(_Kind.rparen, ch));
      case ',':
        toks.add(_Tok(_Kind.comma, ch));
      case '+' || '-' || '*' || '/' || '^' || '%':
        toks.add(_Tok(_Kind.op, ch));
      default:
        throw bad('unexpected character "$ch"');
    }
    i++;
  }
  toks.add(const _Tok(_Kind.end, ''));
  return toks;
}
