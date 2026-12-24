import 'kle_format_exception.dart';

/// A reader for standard JSON plus KLE's lenient habits: unquoted
/// object keys, single-quoted strings, trailing commas and comments.
///
/// Values come back as lists, maps with string keys, strings,
/// numbers, booleans or null. Syntax problems throw a
/// `KleFormatException` with row -1 and the offset in the reason.
class KleJsonParser {
  /// Creates a parser for `source`.
  KleJsonParser(this._source);

  final String _source;
  int _pos = 0;

  /// Parses the whole source as one value.
  Object? parse() {
    final value = _parseValue();
    _skipSpace();
    if (_pos != _source.length) {
      throw _error('unexpected trailing characters');
    }
    return value;
  }

  KleFormatException _error(String reason) =>
      KleFormatException(row: -1, key: null, reason: '$reason at offset $_pos');

  bool get _atEnd => _pos >= _source.length;

  String get _peek => _atEnd ? '' : _source[_pos];

  void _skipSpace() {
    while (!_atEnd) {
      final char = _source[_pos];
      if (char == ' ' ||
          char == '\t' ||
          char == '\n' ||
          char == '\r' ||
          char == '\f' ||
          char == '\v') {
        _pos++;
      } else if (char == '/' && _pos + 1 < _source.length) {
        final next = _source[_pos + 1];
        if (next == '/') {
          while (!_atEnd && _source[_pos] != '\n') {
            _pos++;
          }
        } else if (next == '*') {
          final end = _source.indexOf('*/', _pos + 2);
          if (end < 0) throw _error('unterminated comment');
          _pos = end + 2;
        } else {
          return;
        }
      } else {
        return;
      }
    }
  }

  Object? _parseValue() {
    _skipSpace();
    if (_atEnd) throw _error('unexpected end of input');
    final char = _peek;
    return switch (char) {
      '[' => _parseArray(),
      '{' => _parseObject(),
      '"' || "'" => _parseString(),
      _ => _parseLiteralOrNumber(),
    };
  }

  List<Object?> _parseArray() {
    _pos++; // [
    final items = <Object?>[];
    _skipSpace();
    if (_peek == ']') {
      _pos++;
      return items;
    }
    while (true) {
      items.add(_parseValue());
      _skipSpace();
      if (_atEnd) throw _error('unterminated array');
      if (_peek == ']') {
        _pos++;
        return items;
      }
      if (_peek != ',') throw _error('expected "," or "]" in array');
      _pos++;
      _skipSpace();
      if (_peek == ']') {
        _pos++;
        return items;
      }
    }
  }

  Map<String, Object?> _parseObject() {
    _pos++; // {
    final entries = <String, Object?>{};
    _skipSpace();
    if (_peek == '}') {
      _pos++;
      return entries;
    }
    while (true) {
      _skipSpace();
      final key = _parseKey();
      _skipSpace();
      if (_peek != ':') throw _error('expected ":" after object key "$key"');
      _pos++;
      entries[key] = _parseValue();
      _skipSpace();
      if (_atEnd) throw _error('unterminated object');
      if (_peek == '}') {
        _pos++;
        return entries;
      }
      if (_peek != ',') throw _error('expected "," or "}" in object');
      _pos++;
      _skipSpace();
      if (_peek == '}') {
        _pos++;
        return entries;
      }
    }
  }

  String _parseKey() {
    if (_atEnd) throw _error('unexpected end of input in object');
    final char = _peek;
    if (char == '"' || char == "'") return _parseString();
    final start = _pos;
    while (!_atEnd && _isIdentifierChar(_source[_pos])) {
      _pos++;
    }
    if (_pos == start) throw _error('expected an object key');
    return _source.substring(start, _pos);
  }

  bool _isIdentifierChar(String char) {
    final code = char.codeUnitAt(0);
    return (code >= 0x30 && code <= 0x39) || // 0-9
        (code >= 0x41 && code <= 0x5A) || // A-Z
        (code >= 0x61 && code <= 0x7A) || // a-z
        char == '_' ||
        char == r'$';
  }

  String _parseString() {
    final quote = _peek;
    _pos++;
    final buffer = StringBuffer();
    while (true) {
      if (_atEnd) throw _error('unterminated string');
      final char = _source[_pos++];
      if (char == quote) return buffer.toString();
      if (char != r'\') {
        buffer.write(char);
        continue;
      }
      if (_atEnd) throw _error('unterminated escape in string');
      final escaped = _source[_pos++];
      switch (escaped) {
        case 'n':
          buffer.write('\n');
        case 'r':
          buffer.write('\r');
        case 't':
          buffer.write('\t');
        case 'b':
          buffer.write('\b');
        case 'f':
          buffer.write('\f');
        case 'v':
          buffer.write('\v');
        case '0':
          buffer.writeCharCode(0);
        case '\n':
          break; // A line continuation adds nothing.
        case 'u':
          buffer.writeCharCode(_parseHex(4));
        case 'x':
          buffer.writeCharCode(_parseHex(2));
        default:
          buffer.write(escaped);
      }
    }
  }

  int _parseHex(int digits) {
    if (_pos + digits > _source.length) throw _error('short hex escape');
    final text = _source.substring(_pos, _pos + digits);
    // Escapes require exactly the specified number of unsigned hex digits;
    // int.tryParse alone also accepts a leading sign.
    if (!text.split('').every(_isHexDigit)) {
      throw _error('bad hex escape "\\$text"');
    }
    final value = int.tryParse(text, radix: 16);
    if (value == null) throw _error('bad hex escape "\\$text"');
    _pos += digits;
    return value;
  }

  Object? _parseLiteralOrNumber() {
    final char = _peek;
    if (_isDigit(char) || char == '-' || char == '+' || char == '.') {
      // Signed Infinity and NaN ride along as words after the sign.
      final sign = char == '-' ? -1 : 1;
      final rest = _source.substring(
        _pos + (char == '+' || char == '-' ? 1 : 0),
      );
      if (rest.startsWith('Infinity')) {
        _pos += (char == '+' || char == '-' ? 1 : 0) + 'Infinity'.length;
        return sign * double.infinity;
      }
      if ((char == '+' || char == '-') && rest.startsWith('NaN')) {
        _pos += 1 + 3;
        return double.nan;
      }
      return _parseNumber();
    }
    final start = _pos;
    while (!_atEnd && _isIdentifierChar(_source[_pos])) {
      _pos++;
    }
    final word = _source.substring(start, _pos);
    return switch (word) {
      'true' => true,
      'false' => false,
      'null' => null,
      'Infinity' => double.infinity,
      'NaN' => double.nan,
      '' => throw _error('expected a value'),
      _ => throw _error('unexpected "$word"'),
    };
  }

  bool _isDigit(String char) {
    final code = char.codeUnitAt(0);
    return code >= 0x30 && code <= 0x39;
  }

  num _parseNumber() {
    final start = _pos;
    if (_peek == '-' || _peek == '+') _pos++;
    // Hex integers are the one JSON5 number shape num.parse rejects.
    if (_source.startsWith('0x', _pos) || _source.startsWith('0X', _pos)) {
      _pos += 2;
      final hexStart = _pos;
      while (!_atEnd && _isHexDigit(_source[_pos])) {
        _pos++;
      }
      if (_pos == hexStart) throw _error('bad hexadecimal number');
      final value = int.tryParse(_source.substring(hexStart, _pos), radix: 16);
      if (value == null) throw _error('hexadecimal number out of range');
      return _source[start] == '-' ? -value : value;
    }
    var sawDigit = false;
    var sawDot = false;
    while (!_atEnd) {
      final char = _source[_pos];
      if (_isDigit(char)) {
        sawDigit = true;
        _pos++;
      } else if (char == '.' && !sawDot) {
        sawDot = true;
        _pos++;
      } else if (char == 'e' || char == 'E') {
        _pos++;
        if (!_atEnd && (_peek == '-' || _peek == '+')) _pos++;
        var exponentDigit = false;
        while (!_atEnd && _isDigit(_source[_pos])) {
          exponentDigit = true;
          _pos++;
        }
        if (!exponentDigit) throw _error('bad exponent in number');
        break;
      } else {
        break;
      }
    }
    if (!sawDigit) throw _error('expected a number');
    final text = _source.substring(start, _pos);
    final value = num.tryParse(text);
    if (value == null) throw _error('bad number "$text"');
    return value;
  }

  bool _isHexDigit(String char) {
    final code = char.codeUnitAt(0);
    return (code >= 0x30 && code <= 0x39) ||
        (code >= 0x41 && code <= 0x46) ||
        (code >= 0x61 && code <= 0x66);
  }
}
