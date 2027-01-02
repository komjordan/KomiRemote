/// Redacts secrets in process arguments before they are written to a log.
/// Callers must keep using the original list to parse the command line.
const String kRedactedArg = '<redacted>';

const Set<String> _exactSecretFlags = <String>{
  '--password',
  '-p',
  '--token',
  '--key',
  '--config',
  '--set-password',
};

/// Returns a copy of [args] safe to print. Secret flag values are replaced.
List<String> redactLaunchArgs(List<String> args) {
  final out = <String>[];
  var maskNext = false;
  for (final arg in args) {
    if (maskNext) {
      out.add(kRedactedArg);
      maskNext = false;
      continue;
    }
    final assigned = _splitFlagAssignment(arg);
    if (assigned != null && isSecretLaunchFlag(assigned.$1)) {
      out.add('${assigned.$1}=$kRedactedArg');
      continue;
    }
    out.add(redactEmbeddedSecrets(arg));
    if (isSecretLaunchFlag(arg)) {
      maskNext = true;
    }
  }
  return out;
}

/// True for `--password`, `-p`, `--token`, `--key`, `--config`,
/// `--set-password`, and any flag whose name contains `password`, `passwd`,
/// `secret`, or `token`. `--connect` and `--port-forward` are not secret.
bool isSecretLaunchFlag(String arg) {
  if (!arg.startsWith('-')) {
    return false;
  }
  var name = arg;
  final eq = arg.indexOf('=');
  if (eq > 0) {
    name = arg.substring(0, eq);
  }
  final lower = name.toLowerCase();
  if (_exactSecretFlags.contains(lower)) {
    return true;
  }
  return lower.contains('password') ||
      lower.contains('passwd') ||
      lower.contains('secret') ||
      lower.contains('token');
}

(String, String)? _splitFlagAssignment(String arg) {
  if (!arg.startsWith('-')) {
    return null;
  }
  final eq = arg.indexOf('=');
  if (eq <= 0) {
    return null;
  }
  return (arg.substring(0, eq), arg.substring(eq + 1));
}

/// Redacts secret values inside one already-parsed argument or a log line
/// (URI query, `--flag=value`, or a JSON object carried as one argument).
String redactEmbeddedSecrets(String input) {
  return _redactAssignments(_redactJsonSecrets(input));
}

/// Redacts a value about to be printed: a command line, a URI, a JSON string,
/// or a map/list of window-call arguments. Not used for parsing.
String redactLoggedArguments(Object? value) {
  if (value == null) {
    return 'null';
  }
  if (value is List<String>) {
    return redactLaunchArgs(value).toString();
  }
  if (value is List && value.every((item) => item is String)) {
    return redactLaunchArgs(List<String>.from(value)).toString();
  }
  if (value is Map) {
    return _redactMap(value).toString();
  }
  if (value is List) {
    return value.map(redactLoggedArguments).toList().toString();
  }
  if (value is String) {
    return redactEmbeddedSecrets(value);
  }
  return redactEmbeddedSecrets(value.toString());
}

Map<String, Object?> _redactMap(Map<dynamic, dynamic> value) {
  final out = <String, Object?>{};
  value.forEach((key, item) {
    final name = key.toString();
    if (_isSensitiveName(name)) {
      out[name] = kRedactedArg;
    } else if (item is Map) {
      out[name] = _redactMap(item);
    } else if (item is String) {
      out[name] = redactEmbeddedSecrets(item);
    } else if (item is List) {
      out[name] = item.map(redactLoggedArguments).toList();
    } else {
      out[name] = item;
    }
  });
  return out;
}

bool _isSensitiveName(String name) {
  final stripped = name.toLowerCase().replaceFirst(RegExp(r'^-+'), '');
  if (stripped.isEmpty) {
    return false;
  }
  if (stripped == 'key' || stripped == 'config') {
    return true;
  }
  return stripped.contains('password') ||
      stripped.contains('passwd') ||
      stripped.contains('secret') ||
      stripped.contains('token');
}

String _redactAssignments(String input) {
  final out = StringBuffer();
  var i = 0;
  while (i < input.length) {
    final rel = input.indexOf('=', i);
    if (rel < 0) {
      out.write(input.substring(i));
      break;
    }
    var nameStart = rel;
    while (nameStart > i && _isNameChar(input.codeUnitAt(nameStart - 1))) {
      nameStart--;
    }
    final boundaryOk =
        nameStart == i || _isParamBoundary(input.codeUnitAt(nameStart - 1));
    final name = input.substring(nameStart, rel);
    if (boundaryOk && _isSensitiveName(name)) {
      out.write(input.substring(i, rel + 1));
      out.write(kRedactedArg);
      var value = rel + 1;
      while (value < input.length && !_isValueEnd(input.codeUnitAt(value))) {
        value++;
      }
      i = value;
      continue;
    }
    out.write(input.substring(i, rel + 1));
    i = rel + 1;
  }
  return out.toString();
}

bool _isNameChar(int code) {
  return (code >= 0x30 && code <= 0x39) ||
      (code >= 0x41 && code <= 0x5a) ||
      (code >= 0x61 && code <= 0x7a) ||
      code == 0x5f ||
      code == 0x2e ||
      code == 0x2d;
}

bool _isParamBoundary(int code) {
  return code == 0x3f ||
      code == 0x26 ||
      code == 0x23 ||
      code == 0x20 ||
      code == 0x09 ||
      code == 0x0a ||
      code == 0x0d ||
      code == 0x7b ||
      code == 0x2c ||
      code == 0x3b ||
      code == 0x22 ||
      code == 0x27;
}

bool _isValueEnd(int code) {
  return code == 0x26 ||
      code == 0x23 ||
      code == 0x20 ||
      code == 0x09 ||
      code == 0x0a ||
      code == 0x0d ||
      code == 0x22 ||
      code == 0x27;
}

String _redactJsonSecrets(String input) {
  final out = StringBuffer();
  var i = 0;
  while (i < input.length) {
    if (input.codeUnitAt(i) == 0x22) {
      final read = _readJsonString(input, i);
      if (read != null) {
        final text = read.$1;
        final next = read.$2;
        var colon = next;
        while (colon < input.length && _isJsonSpace(input.codeUnitAt(colon))) {
          colon++;
        }
        if (colon < input.length && input.codeUnitAt(colon) == 0x3a) {
          var valueAt = colon + 1;
          while (
              valueAt < input.length && _isJsonSpace(input.codeUnitAt(valueAt))) {
            valueAt++;
          }
          if (_isSensitiveName(text) && valueAt < input.length) {
            out.write(input.substring(i, valueAt));
            final valueEnd = _skipJsonValue(input, valueAt);
            if (input.codeUnitAt(valueAt) == 0x22) {
              out.write('"$kRedactedArg"');
            } else {
              out.write(kRedactedArg);
            }
            i = valueEnd;
            continue;
          }
        }
        out.write(input.substring(i, next));
        i = next;
        continue;
      }
    }
    final char = input[i];
    out.write(char);
    i += char.length;
  }
  return out.toString();
}

bool _isJsonSpace(int code) {
  return code == 0x20 || code == 0x09 || code == 0x0a || code == 0x0d;
}

(String, int)? _readJsonString(String input, int start) {
  if (start >= input.length || input.codeUnitAt(start) != 0x22) {
    return null;
  }
  final out = StringBuffer();
  var i = start + 1;
  while (i < input.length) {
    final code = input.codeUnitAt(i);
    if (code == 0x5c) {
      if (i + 1 >= input.length) {
        return null;
      }
      switch (input.codeUnitAt(i + 1)) {
        case 0x22:
          out.write('"');
          break;
        case 0x5c:
          out.write(r'\');
          break;
        case 0x2f:
          out.write('/');
          break;
        case 0x62:
          out.write('\b');
          break;
        case 0x66:
          out.write('\f');
          break;
        case 0x6e:
          out.write('\n');
          break;
        case 0x72:
          out.write('\r');
          break;
        case 0x74:
          out.write('\t');
          break;
        case 0x75:
          if (i + 6 > input.length) {
            return null;
          }
          final hex = input.substring(i + 2, i + 6);
          final parsed = int.tryParse(hex, radix: 16);
          if (parsed == null) {
            return null;
          }
          out.writeCharCode(parsed);
          i += 6;
          continue;
        default:
          return null;
      }
      i += 2;
      continue;
    }
    if (code == 0x22) {
      return (out.toString(), i + 1);
    }
    final char = input[i];
    out.write(char);
    i += char.length;
  }
  return null;
}

int _skipJsonValue(String input, int start) {
  if (start >= input.length) {
    return start;
  }
  final code = input.codeUnitAt(start);
  if (code == 0x22) {
    return _readJsonString(input, start)?.$2 ?? input.length;
  }
  if (code == 0x7b || code == 0x5b) {
    final open = code;
    final close = open == 0x7b ? 0x7d : 0x5d;
    var depth = 0;
    var i = start;
    while (i < input.length) {
      final current = input.codeUnitAt(i);
      if (current == 0x22) {
        final read = _readJsonString(input, i);
        if (read != null) {
          i = read.$2;
          continue;
        }
      }
      if (current == open) {
        depth++;
      } else if (current == close) {
        depth--;
        if (depth == 0) {
          return i + 1;
        }
      }
      i += input[i].length;
    }
    return input.length;
  }
  var i = start;
  while (i < input.length) {
    final current = input.codeUnitAt(i);
    if (current == 0x2c ||
        current == 0x7d ||
        current == 0x5d ||
        _isJsonSpace(current)) {
      break;
    }
    i++;
  }
  return i;
}
