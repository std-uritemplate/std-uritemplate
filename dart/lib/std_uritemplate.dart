/// A URI Template implementation based on the [RFC 6570](https://datatracker.ietf.org/doc/html/rfc6570).
///
/// The main method to use is [StdUriTemplate.expand].
library;

// ignore_for_file: constant_identifier_names

import 'dart:convert';
import 'dart:math';

enum _SubstitutionType { EMPTY, STRING, LIST, MAP }

enum _Operator { PLUS, HASH, DOT, SLASH, SEMICOLON, QUESTION_MARK, AMP, NO_OP }

/// A URI Template implementation based on the [RFC 6570](https://datatracker.ietf.org/doc/html/rfc6570).
///
/// This class CAN NOT be instantiated, instead call the static [expand] method.
class StdUriTemplate {
  const StdUriTemplate._();

  /// A URI Template implementation based on the [RFC 6570](https://datatracker.ietf.org/doc/html/rfc6570).
  ///
  /// * [template] - The URI Template to expand.
  /// * [substitutions] - A map of substitutions to apply to the template, the
  /// values can only be of type.
  static String expand(String template, Map<String, Object?> substitutions) {
    return _expandImpl(template, substitutions);
  }

  static void _validateLiteral(String c, int col) {
    switch (c) {
      case '+':
      case '#':
      case '/':
      case ';':
      case '?':
      case '&':
      case ' ':
      case '!':
      case '=':
      case r'$':
      case '|':
      case '*':
      case ':':
      case '~':
      case '-':
        throw ArgumentError(
          'Illegal character identified in the token at col: $col ($c)',
        );
      default:
        break;
    }
  }

  static int _getMaxChar(StringBuffer buffer, int col) {
    if (buffer.isEmpty) {
      return -1;
    } else {
      final str = buffer.toString();
      final parsed = int.tryParse(str) ??
          (throw ArgumentError('Cannot parse max chars at col: $col'));
      if (str.startsWith('0')) {
        throw ArgumentError('Cannot parse max chars at col: $col');
      }
      if (parsed < 1 || parsed > 9999) {
        throw ArgumentError('Cannot parse max chars at col: $col');
      }
      return parsed;
    }
  }

  static _Operator _getOperator(String c, StringBuffer token, int col) {
    switch (c) {
      case '+':
        return _Operator.PLUS;
      case '#':
        return _Operator.HASH;
      case '.':
        return _Operator.DOT;
      case '/':
        return _Operator.SLASH;
      case ';':
        return _Operator.SEMICOLON;
      case '?':
        return _Operator.QUESTION_MARK;
      case '&':
        return _Operator.AMP;
      default:
        _validateLiteral(c, col);
        token.write(c);
        return _Operator.NO_OP;
    }
  }

  static String _expandImpl(String str, Map<String, Object?> substitutions) {
    final result = StringBuffer();

    var toToken = false;
    final token = StringBuffer();

    _Operator? operator;
    var composite = false;
    var toMaxCharBuffer = false;

    final maxCharBuffer = StringBuffer();
    var firstToken = true;

    for (var i = 0; i < str.length; i++) {
      final character = str[i];
      switch (character) {
        case '{':
          toToken = true;
          token.clear();
          firstToken = true;
        case '}':
          if (toToken) {
            if (operator == null) {
              throw ArgumentError('Operator cannot be null');
            }
            if (toMaxCharBuffer && maxCharBuffer.isEmpty) {
              throw ArgumentError('Found an empty prefix at col: $i');
            }
            final expanded = _expandToken(
              operator,
              token.toString(),
              composite,
              _getMaxChar(maxCharBuffer, i),
              firstToken,
              substitutions,
              result,
              i,
            );
            if (expanded && firstToken) {
              firstToken = false;
            }
            toToken = false;
            token.clear();
            operator = null;
            composite = false;
            toMaxCharBuffer = false;
            maxCharBuffer.clear();
          } else {
            throw ArgumentError('Failed to expand token, invalid at col: $i');
          }
        case ',':
          if (toToken) {
            if (operator == null) {
              throw ArgumentError('Operator cannot be null');
            }
            if (toMaxCharBuffer && maxCharBuffer.isEmpty) {
              throw ArgumentError('Found an empty prefix at col: $i');
            }

            final expanded = _expandToken(
              operator,
              token.toString(),
              composite,
              _getMaxChar(maxCharBuffer, i),
              firstToken,
              substitutions,
              result,
              i,
            );
            if (expanded && firstToken) {
              firstToken = false;
            }
            token.clear();
            composite = false;
            toMaxCharBuffer = false;
            maxCharBuffer.clear();
            break;
          }
          // Intentional fall-through for commas outside the {}
          continue literal;
        literal:
        default:
          if (toToken) {
            if (operator == null) {
              operator = _getOperator(character, token, i);
            } else if (toMaxCharBuffer) {
              if (int.tryParse(character) != null) {
                maxCharBuffer.write(character);
              } else {
                throw ArgumentError(
                  'Illegal character identified in the token at col: $i',
                );
              }
            } else {
              if (character == ':') {
                toMaxCharBuffer = true;
                maxCharBuffer.clear();
              } else if (character == '*') {
                composite = true;
              } else {
                _validateLiteral(character, i);
                token.write(character);
              }
            }
          } else {
            final cu = character.codeUnitAt(0);
            if (cu > 0x7F || (cu >= 0xD800 && cu <= 0xDFFF)) {
              String toEncode;
              if (cu >= 0xD800 && cu <= 0xDBFF && i + 1 < str.length) {
                toEncode = character + str[++i];
              } else {
                toEncode = character;
              }
              utf8.encode(toEncode).forEach((b) => result.write('%${b.toRadixString(16).toUpperCase().padLeft(2, '0')}'));
            } else {
              result.write(character);
            }
          }
          break;
      }
    }

    if (!toToken) {
      return result.toString();
    } else {
      throw ArgumentError('Unterminated token');
    }
  }

  static void _addPrefix(_Operator op, StringBuffer result) {
    switch (op) {
      case _Operator.HASH:
        result.write('#');
      case _Operator.DOT:
        result.write('.');
      case _Operator.SLASH:
        result.write('/');
      case _Operator.SEMICOLON:
        result.write(';');
      case _Operator.QUESTION_MARK:
        result.write('?');
      case _Operator.AMP:
        result.write('&');
      default:
        return;
    }
  }

  static void _addSeparator(_Operator op, StringBuffer result) {
    switch (op) {
      case _Operator.DOT:
        result.write('.');
      case _Operator.SLASH:
        result.write('/');
      case _Operator.SEMICOLON:
        result.write(';');
      case _Operator.QUESTION_MARK:
      case _Operator.AMP:
        result.write('&');
      default:
        result.write(',');
        return;
    }
  }

  static void _addValue(
    _Operator op,
    String token,
    Object? value,
    StringBuffer result,
    int maxChar,
  ) {
    switch (op) {
      case _Operator.PLUS:
      case _Operator.HASH:
        _addExpandedValue(null, value, result, maxChar, false);
      case _Operator.QUESTION_MARK:
      case _Operator.AMP:
        result.write('$token=');
        _addExpandedValue(null, value, result, maxChar, true);
      case _Operator.SEMICOLON:
        result.write(token);
        _addExpandedValue('=', value, result, maxChar, true);
      case _Operator.DOT:
      case _Operator.SLASH:
      case _Operator.NO_OP:
        _addExpandedValue(null, value, result, maxChar, true);
    }
  }

  static void _addValueElement(
    _Operator op,
    String token,
    Object? value,
    StringBuffer result,
    int maxChar,
  ) {
    switch (op) {
      case _Operator.PLUS:
      case _Operator.HASH:
        _addExpandedValue(null, value, result, maxChar, false);
      case _Operator.QUESTION_MARK:
      case _Operator.AMP:
      case _Operator.SEMICOLON:
      case _Operator.DOT:
      case _Operator.SLASH:
      case _Operator.NO_OP:
        _addExpandedValue(null, value, result, maxChar, true);
    }
  }

  // code point order: a surrogate (U+10000 and up) sorts after any other unit
  static int _compareCodePoints(String a, String b) {
    final n = min(a.length, b.length);
    for (var i = 0; i < n; i++) {
      final x = a.codeUnitAt(i);
      final y = b.codeUnitAt(i);
      if (x != y) {
        final xs = x >= 0xD800 && x <= 0xDFFF;
        final ys = y >= 0xD800 && y <= 0xDFFF;
        if (xs != ys) {
          return xs ? 1 : -1;
        }
        return x - y;
      }
    }
    return a.length - b.length;
  }

  static bool _isReserved(String c) {
    switch (c) {
      case ':':
      case '/':
      case '?':
      case '#':
      case '[':
      case ']':
      case '@':
      case '!':
      case '\$':
      case '&':
      case "'":
      case '(':
      case ')':
      case '*':
      case '+':
      case ',':
      case ';':
      case '=':
        return true;
      default:
        return false;
    }
  }

  static void _addExpandedValue(
    String? prefix,
    Object? value,
    StringBuffer result,
    int maxChar,
    bool replaceReserved,
  ) {
    final stringValue = _convertNativeTypes(value);
    final runes = stringValue.runes;
    final max = (maxChar != -1) ? min(maxChar, runes.length) : runes.length;

    if (max > 0 && prefix != null) {
      result.write(prefix);
    }

    for (var i = 0; i < max; i++) {
      final character = String.fromCharCode(runes.elementAt(i));

      var toAppend = character;
      if (replaceReserved || !_isReserved(character)) {
        toAppend = Uri.encodeQueryComponent(toAppend);
      }

      if (character == '%' &&
          !replaceReserved &&
          i + 2 < max &&
          _isHexDigit(String.fromCharCode(runes.elementAt(i + 1))) &&
          _isHexDigit(String.fromCharCode(runes.elementAt(i + 2)))) {
        // the hex digits that follow are unreserved and get copied raw
        result.write('%');
      } else {
        if (character == ' ') {
          result.write('%20');
        } else if (character == '%') {
          result.write('%25');
        } else {
          result.write(toAppend);
        }
      }
    }
  }

  static bool _isList(Object value) {
    return value is Iterable;
  }

  static bool _isMap(Object value) {
    return value is Map;
  }

  static _SubstitutionType _getSubstitutionType(Object? value, int col) {
    if (value == null) {
      return _SubstitutionType.EMPTY;
    } else if (_isNativeType(value)) {
      return _SubstitutionType.STRING;
    } else if (_isMap(value)) {
      return _SubstitutionType.MAP;
    } else if (_isList(value)) {
      return _SubstitutionType.LIST;
    } else {
      throw ArgumentError(
        'Illegal class passed as substitution, found ${value.runtimeType}'
        ' at col: $col',
      );
    }
  }

  static bool _isEmpty(_SubstitutionType substType, Object? value) {
    if (value == null) {
      return true;
    } else {
      return switch (substType) {
        _SubstitutionType.STRING => false,
        _SubstitutionType.LIST => (value as Iterable).every((v) => v == null),
        _SubstitutionType.MAP => (value as Map).values.every((v) => v == null),
        _SubstitutionType.EMPTY => true,
      };
    }
  }

  static bool _isNativeType(Object? value) {
    return value is String ||
        value is bool ||
        value is num;
  }

  static String _convertNativeTypes(Object? value) {
    if (value is double) {
      return _formatDouble(value);
    } else if (value is bool || value is String || value is num) {
      return value.toString();
    } else {
      throw ArgumentError('Illegal class passed as substitution: ${value.runtimeType.toString()}', 'value');
    }
  }

  // Shortest round-trip digits, written without an exponent; -0.0 is written 0.
  static String _formatDouble(double value) {
    if (!value.isFinite) {
      return value.toString();
    }
    if (value == 0) {
      return '0';
    }
    final negative = value.isNegative;
    final text = value.toString();
    final unsigned = negative ? text.substring(1) : text;
    final exponentIndex = unsigned.toLowerCase().indexOf('e');
    final mantissa = exponentIndex >= 0 ? unsigned.substring(0, exponentIndex) : unsigned;
    final exponent = exponentIndex >= 0 ? int.parse(unsigned.substring(exponentIndex + 1).replaceFirst('+', '')) : 0;
    final dot = mantissa.indexOf('.');
    var digits = dot >= 0 ? mantissa.substring(0, dot) + mantissa.substring(dot + 1) : mantissa;
    var point = (dot >= 0 ? dot : mantissa.length) + exponent;
    var start = 0;
    while (start < digits.length && digits[start] == '0') {
      start++;
    }
    var end = digits.length;
    while (end > start && digits[end - 1] == '0') {
      end--;
    }
    digits = digits.substring(start, end);
    point -= start;
    String plain;
    if (point <= 0) {
      plain = '0.${'0' * -point}$digits';
    } else if (point >= digits.length) {
      plain = digits + '0' * (point - digits.length);
    } else {
      plain = '${digits.substring(0, point)}.${digits.substring(point)}';
    }
    return negative ? '-$plain' : plain;
  }

  static bool _isHexDigit(String c) {
    final cu = c.codeUnitAt(0);
    return (cu >= 0x30 && cu <= 0x39) ||
        (cu >= 0x41 && cu <= 0x46) ||
        (cu >= 0x61 && cu <= 0x66);
  }

  static void _checkVarname(String token, int col) {
    if (token.startsWith('.') || token.endsWith('.')) {
      throw ArgumentError(
        'Invalid variable name at col: $col',
      );
    }
    if (token.contains('..')) {
      throw ArgumentError(
        'Invalid variable name at col: $col',
      );
    }
    for (var i = 0; i < token.length; i++) {
      if (token[i] == '%') {
        if (i + 2 >= token.length ||
            !_isHexDigit(token[i + 1]) ||
            !_isHexDigit(token[i + 2])) {
          throw ArgumentError(
            'Invalid variable name at col: $col',
          );
        }
      }
    }
  }

  static bool _expandToken(
    _Operator operator,
    String token,
    bool composite,
    int maxChar,
    bool firstToken,
    Map<String, Object?> substitutions,
    StringBuffer result,
    int col,
  ) {
    if (token.isEmpty) {
      throw ArgumentError('Found an empty token at col: $col');
    }

    _checkVarname(token, col);

    final value = substitutions[token];
    final substType = _getSubstitutionType(value, col);
    if (substType == _SubstitutionType.EMPTY || _isEmpty(substType, value)) {
      return false;
    }

    if (firstToken) {
      _addPrefix(operator, result);
    } else {
      _addSeparator(operator, result);
    }

    switch (substType) {
      case _SubstitutionType.STRING:
        _addStringValue(operator, token, value, result, maxChar);
      case _SubstitutionType.LIST:
        _addListValue(
          operator,
          token,
          value! as Iterable,
          result,
          maxChar,
          composite,
        );
      case _SubstitutionType.MAP:
        _addMapValue(
          operator,
          token,
          (value! as Map).cast<String, Object?>(),
          result,
          maxChar,
          composite,
        );
      case _SubstitutionType.EMPTY:
        // do nothing
        break;
    }

    return true;
  }

  static void _addStringValue(
    _Operator operator,
    String token,
    Object? value,
    StringBuffer result,
    int maxChar,
  ) {
    _addValue(operator, token, value, result, maxChar);
  }

  static bool _addListValue(
    _Operator operator,
    String token,
    Iterable<Object?> value,
    StringBuffer result,
    int maxChar,
    bool composite,
  ) {
    var first = true;
    for (final v in value) {
      if (v == null) {
        continue;
      }
      if (first) {
        _addValue(operator, token, v, result, maxChar);
        first = false;
      } else {
        if (composite) {
          _addSeparator(operator, result);
          _addValue(operator, token, v, result, maxChar);
        } else {
          result.write(',');
          _addValueElement(operator, token, v, result, maxChar);
        }
      }
    }
    return !first;
  }

  static bool _addMapValue(
    _Operator operator,
    String token,
    Map<String, Object?> value,
    StringBuffer result,
    int maxChar,
    bool composite,
  ) {
    var first = true;
    if (maxChar != -1) {
      throw ArgumentError('Value trimming is not allowed on Maps');
    }
    final entries = value.entries.toList()
      ..sort((a, b) => _compareCodePoints(a.key, b.key));
    for (final MapEntry(key: k, value: v) in entries) {
      if (v == null) {
        continue;
      }
      if (composite) {
        if (!first) {
          _addSeparator(operator, result);
        }
        _addValueElement(operator, token, k, result, maxChar);
        if (operator != _Operator.SEMICOLON ||
            _convertNativeTypes(v).isNotEmpty) {
          result.write('=');
        }
      } else {
        if (first) {
          _addValue(operator, token, k, result, maxChar);
        } else {
          result.write(',');
          _addValueElement(operator, token, k, result, maxChar);
        }
        result.write(',');
      }
      _addValueElement(operator, token, v, result, maxChar);
      first = false;
    }
    return !first;
  }
}
