import 'dart:convert';

import 'package:math_expressions/math_expressions.dart';
import 'package:yaml/yaml.dart';

import 'tavern_variable_path.dart';

class MvuCommand {
  const MvuCommand({
    required this.method,
    required this.args,
    required this.fullMatch,
  });

  final String method;
  final List<String> args;
  final String fullMatch;
}

class MvuParseResult {
  const MvuParseResult({
    required this.variables,
    this.commands = const <MvuCommand>[],
    this.warnings = const <String>[],
    this.changed = false,
  });

  final Map<String, dynamic> variables;
  final List<MvuCommand> commands;
  final List<String> warnings;
  final bool changed;
}

class TavernMvuParser {
  const TavernMvuParser._();

  static final RegExp _updateBlock = RegExp(
    r'<UpdateVariable>([\s\S]*?)</UpdateVariable>',
    caseSensitive: false,
  );

  static final RegExp _legacyCommand = RegExp(
    r'^\s*(?:set|insert|delete|add|move)\|',
    multiLine: true,
  );

  static final RegExp _mvuCall = RegExp(
    r'\b_\s*\.\s*(?:set|insert|delete|add|move)\s*\(',
  );

  /// Cheap pre-check so a 100-floor backfill does not query and parse every
  /// message that never carried an update.
  static bool mayContainUpdates(String message) {
    if (_updateBlock.hasMatch(message)) return true;
    if (RegExp(
      r'```(?:html|htm|rawhtml|raw_html)[\s\S]*?<body',
      caseSensitive: false,
    ).hasMatch(message)) {
      return false;
    }
    return _mvuCall.hasMatch(message) || _legacyCommand.hasMatch(message);
  }

  /// Applies MVU commands found in [message] to a copy of [base].
  ///
  /// `base` is the whole MvuData map (`stat_data`, optional `display_data`).
  static MvuParseResult apply(String message, Map<String, dynamic> base) {
    final variables = _deepCopy(base);
    if (variables['stat_data'] is! Map) {
      variables['stat_data'] = <String, dynamic>{};
    }
    final statData = (variables['stat_data'] as Map).cast<String, dynamic>();
    final commands = <MvuCommand>[];
    final warnings = <String>[];

    final blocks = _updateBlock
        .allMatches(message)
        .map((match) => match.group(1)!)
        .toList(growable: false);
    // A frontend card is HTML/JS, not a command list. Scanning its body would
    // mistake card code such as `_.set(...)` for MVU commands.
    final containsCard = RegExp(
      r'```(?:html|htm|rawhtml|raw_html)[\s\S]*?<body',
      caseSensitive: false,
    ).hasMatch(message);
    final sources = blocks.isEmpty
        ? (containsCard ? const <String>[] : <String>[message])
        : blocks;

    for (final source in sources) {
      for (final method in const <String>[
        'set',
        'insert',
        'delete',
        'add',
        'move',
      ]) {
        for (final command in _findCalls(source, method)) {
          commands.add(command);
          final applied = _applyCommand(statData, command);
          if (applied != null) warnings.add(applied);
        }
      }
      for (final match in RegExp(
        r'^\s*set\|(.+?)=(.+?)→(.+?)\|',
        multiLine: true,
      ).allMatches(source)) {
        final path = _unquote(match.group(1)!.trim());
        final value = _parseValue(match.group(3)!.trim());
        final command = MvuCommand(
          method: 'set',
          args: [path, match.group(3)!.trim()],
          fullMatch: match.group(0)!,
        );
        commands.add(command);
        final applied = _setPath(statData, path, value);
        if (applied != null) warnings.add(applied);
      }
    }

    if (commands.isNotEmpty && !variables.containsKey('display_data')) {
      variables['display_data'] = _deepCopy(statData);
    }
    return MvuParseResult(
      variables: variables,
      commands: commands,
      warnings: warnings,
      changed: commands.isNotEmpty,
    );
  }

  static String? _applyCommand(
    Map<String, dynamic> statData,
    MvuCommand command,
  ) {
    final args = command.args;
    if (args.isEmpty) return '${command.method}: empty path';
    final rawPath = _unquote(args[0].trim());
    final path = rawPath.startsWith('stat_data.')
        ? rawPath.substring('stat_data.'.length)
        : rawPath;

    switch (command.method) {
      case 'set':
        if (args.length < 2) return 'set: missing value';
        final valueRaw = args.length >= 3 ? args[2] : args[1];
        final value = _parseValue(valueRaw.trim());
        return _setPath(statData, path, value);
      case 'add':
        if (args.length < 2) return 'add: missing delta';
        final delta = _parseValue(args[1].trim());
        final current = getVariableAtPath(statData, path);
        final a = current is num ? current : num.tryParse('$current');
        final b = delta is num ? delta : num.tryParse('$delta');
        if (a == null || b == null) return 'add: non-numeric $path';
        return _setPath(statData, path, a + b);
      case 'insert':
        if (args.length < 2) return 'insert: missing value';
        final container = getVariableAtPath(statData, path);
        if (container is! List) return 'insert: $path is not a list';
        final value = _parseValue(args[1].trim());
        int index = container.length;
        if (args.length >= 3) {
          index = int.tryParse(args[2].trim()) ?? container.length;
        }
        if (index < 0) index = 0;
        if (index > container.length) index = container.length;
        container.insert(index, value);
        return null;
      case 'delete':
        final container = getVariableAtPath(statData, path);
        if (args.length >= 2 && container is List) {
          final index = int.tryParse(args[1].trim());
          if (index == null || index < 0 || index >= container.length) {
            return 'delete: index out of range $path';
          }
          container.removeAt(index);
          return null;
        }
        final removed = deleteVariableAtPath(statData, path);
        if (!removed) return 'delete: path not found $path';
        return null;
      case 'move':
        if (args.length < 2) return 'move: missing target';
        final target = _unquote(args[1].trim());
        final value = getVariableAtPath(statData, path);
        if (value == null) return 'move: path not found $path';
        deleteVariableAtPath(statData, path);
        final targetPath = target.startsWith('stat_data.')
            ? target.substring('stat_data.'.length)
            : target;
        return _setPath(statData, targetPath, value);
    }
    return '${command.method}: unsupported';
  }

  static String? _setPath(
    Map<String, dynamic> statData,
    String path,
    Object? value,
  ) {
    final problem = setVariableAtPath(statData, path, value);
    if (problem != null) return 'set: failed at $path';
    return null;
  }

  static List<MvuCommand> _findCalls(String source, String method) {
    final pattern = RegExp('_\\s*\\.\\s*$method\\s*\\(');
    final commands = <MvuCommand>[];
    for (final match in pattern.allMatches(source)) {
      final open = match.end - 1;
      final close = _matchingParen(source, open);
      if (close < 0) continue;
      final argsRaw = source.substring(open + 1, close);
      commands.add(
        MvuCommand(
          method: method,
          args: _splitArgs(argsRaw),
          fullMatch: source.substring(match.start, close + 1),
        ),
      );
    }
    return commands;
  }

  static int _matchingParen(String source, int open) {
    var depth = 0;
    String? quote;
    var escaped = false;
    for (var index = open; index < source.length; index++) {
      final char = source[index];
      if (quote != null) {
        if (escaped) {
          escaped = false;
        } else if (char == r'\') {
          escaped = true;
        } else if (char == quote) {
          quote = null;
        }
        continue;
      }
      if (char == "'" || char == '"' || char == '`') {
        quote = char;
        continue;
      }
      if (char == '(') {
        depth++;
      } else if (char == ')') {
        depth--;
        if (depth == 0) return index;
      }
    }
    return -1;
  }

  static List<String> _splitArgs(String source) {
    final args = <String>[];
    final buffer = StringBuffer();
    var depth = 0;
    String? quote;
    var escaped = false;
    for (var index = 0; index < source.length; index++) {
      final char = source[index];
      if (quote != null) {
        buffer.write(char);
        if (escaped) {
          escaped = false;
        } else if (char == r'\') {
          escaped = true;
        } else if (char == quote) {
          quote = null;
        }
        continue;
      }
      if (char == "'" || char == '"' || char == '`') {
        quote = char;
        buffer.write(char);
        continue;
      }
      if (char == '(' || char == '[' || char == '{') {
        depth++;
        buffer.write(char);
        continue;
      }
      if (char == ')' || char == ']' || char == '}') {
        depth--;
        buffer.write(char);
        continue;
      }
      if (char == ',' && depth == 0) {
        args.add(buffer.toString().trim());
        buffer.clear();
        continue;
      }
      buffer.write(char);
    }
    if (buffer.toString().trim().isNotEmpty) args.add(buffer.toString().trim());
    return args;
  }

  static Object? _parseValue(String raw) {
    var text = _stripTrailingComment(raw).trim();
    if (text.endsWith(';')) text = text.substring(0, text.length - 1).trim();
    if (text.isEmpty) return null;
    if (text == 'true') return true;
    if (text == 'false') return false;
    if (text == 'null' || text == 'undefined') return null;

    if (_isQuoted(text)) return _unquote(text);

    final number = num.tryParse(text);
    if (number != null) return number;

    if (text.startsWith('[') || text.startsWith('{')) {
      try {
        final decoded = loadYaml(text);
        return _fromYaml(decoded);
      } catch (_) {
        try {
          return jsonDecode(text);
        } catch (_) {}
      }
    }

    if (RegExp(r'^[0-9+\-*/().\s]+$').hasMatch(text)) {
      try {
        final expression = ShuntingYardParser().parse(text);
        final value = expression.evaluate(EvaluationType.REAL, ContextModel());
        if (value.isFinite) return value;
      } catch (_) {}
    }

    return _unquote(text);
  }

  static String _stripTrailingComment(String raw) {
    String? quote;
    var escaped = false;
    for (var index = 0; index + 1 < raw.length; index++) {
      final char = raw[index];
      if (quote != null) {
        if (escaped) {
          escaped = false;
        } else if (char == r'\') {
          escaped = true;
        } else if (char == quote) {
          quote = null;
        }
        continue;
      }
      if (char == "'" || char == '"' || char == '`') {
        quote = char;
        continue;
      }
      if (char == '/' && raw[index + 1] == '/') {
        return raw.substring(0, index);
      }
    }
    return raw;
  }

  static bool _isQuoted(String value) {
    if (value.length < 2) return false;
    final first = value[0];
    return (first == "'" || first == '"' || first == '`') &&
        value[value.length - 1] == first;
  }

  static String _unquote(String value) {
    if (!_isQuoted(value)) return value;
    final body = value.substring(1, value.length - 1);
    return body
        .replaceAll(r"\'", "'")
        .replaceAll(r'\"', '"')
        .replaceAll(r'\n', '\n')
        .replaceAll(r'\t', '\t')
        .replaceAll(r'\\', r'\');
  }

  static Object? _fromYaml(Object? value) {
    if (value is YamlMap) {
      return <String, dynamic>{
        for (final entry in value.entries)
          entry.key.toString(): _fromYaml(entry.value),
      };
    }
    if (value is YamlList) {
      return [for (final item in value) _fromYaml(item)];
    }
    if (value is Map) {
      return <String, dynamic>{
        for (final entry in value.entries)
          entry.key.toString(): _fromYaml(entry.value),
      };
    }
    if (value is List) {
      return [for (final item in value) _fromYaml(item)];
    }
    return value;
  }

  static Map<String, dynamic> _deepCopy(Map<String, dynamic> value) {
    final decoded = jsonDecode(jsonEncode(value));
    if (decoded is Map) return decoded.cast<String, dynamic>();
    return <String, dynamic>{};
  }

  /// Parses a `[InitVar]` worldbook entry: JSON, JSON5-ish, or YAML.
  static Map<String, dynamic> parseInitVar(String content) {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return const <String, dynamic>{};
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map) return decoded.cast<String, dynamic>();
    } catch (_) {}
    try {
      final decoded = loadYaml(_stripComments(trimmed));
      final converted = _fromYaml(decoded);
      if (converted is Map) return converted.cast<String, dynamic>();
    } catch (_) {}
    return const <String, dynamic>{};
  }

  static String _stripComments(String raw) {
    final buffer = StringBuffer();
    String? quote;
    var escaped = false;
    for (var index = 0; index < raw.length; index++) {
      final char = raw[index];
      if (quote != null) {
        buffer.write(char);
        if (escaped) {
          escaped = false;
        } else if (char == r'\') {
          escaped = true;
        } else if (char == quote) {
          quote = null;
        }
        continue;
      }
      if (char == "'" || char == '"' || char == '`') {
        quote = char;
        buffer.write(char);
        continue;
      }
      if (char == '/' && index + 1 < raw.length) {
        final next = raw[index + 1];
        if (next == '/') {
          while (index < raw.length && raw[index] != '\n') {
            index++;
          }
          buffer.write('\n');
          continue;
        }
        if (next == '*') {
          index += 2;
          while (index + 1 < raw.length &&
              !(raw[index] == '*' && raw[index + 1] == '/')) {
            index++;
          }
          index++;
          continue;
        }
      }
      buffer.write(char);
    }
    return buffer.toString();
  }
}
