import 'dart:convert';

import '../models/tavern_variable_scope.dart';
import 'tavern_variable_path.dart';

/// Synchronous view of every variable scope for one generation request.
///
/// TavernHelper resolves variable macros synchronously, while Kelivo's stores
/// are async; this snapshot is loaded once before prompt rendering and then
/// queried without I/O.
class TavernVariableSnapshot {
  const TavernVariableSnapshot({
    this.global = const <String, dynamic>{},
    this.chat = const <String, dynamic>{},
    this.character = const <String, dynamic>{},
    this.preset = const <String, dynamic>{},
    this.message = const <String, dynamic>{},
  });

  final Map<String, dynamic> global;
  final Map<String, dynamic> chat;
  final Map<String, dynamic> character;
  final Map<String, dynamic> preset;
  final Map<String, dynamic> message;

  Map<String, dynamic> variablesFor(TavernVariableScope value) =>
      switch (value) {
        TavernVariableScope.global => global,
        TavernVariableScope.character => character,
        TavernVariableScope.chat => chat,
        TavernVariableScope.preset => preset,
        TavernVariableScope.message => message,
      };

  Object? valueAt(TavernVariableScope scope, String path) =>
      getVariableAtPath(variablesFor(scope), path);

  /// `{{get_xxx_variable::path}}`: strings pass through, containers become
  /// one-line JSON. `$`-prefixed keys are omitted.
  String renderGet(TavernVariableScope scope, String path) {
    final value = stripDollarKeys(valueAt(scope, path));
    if (value == null) return '';
    if (value is String) return value;
    return jsonEncode(value);
  }

  /// `{{format_xxx_variable::path}}`: strings pass through, containers become
  /// a YAML block.
  String renderFormat(
    TavernVariableScope scope,
    String path, {
    bool quoted = false,
  }) {
    final value = stripDollarKeys(valueAt(scope, path));
    if (value == null) return '';
    if (value is String) return quoted ? jsonEncode(value) : value;
    return _yaml(value, quoteStrings: quoted);
  }

  Map<String, dynamic> toBridgeJson() => <String, dynamic>{
    'global': global,
    'chat': chat,
    'character': character,
    'preset': preset,
    'message': message,
  };
}

String _yaml(Object? value, {bool quoteStrings = false}) {
  final buffer = StringBuffer();
  _writeYaml(value, buffer, 0, quoteStrings);
  return buffer.toString().trimRight();
}

void _writeYaml(
  Object? value,
  StringBuffer out,
  int indent,
  bool quoteStrings,
) {
  final pad = ' ' * indent;
  if (value is Map) {
    if (value.isEmpty) {
      out.writeln('$pad{}');
      return;
    }
    for (final entry in value.entries) {
      final key = _yamlKey(entry.key.toString());
      final child = entry.value;
      if (child is Map || child is List) {
        out.writeln('$pad$key:');
        _writeYaml(child, out, indent + 2, quoteStrings);
      } else {
        out.writeln('$pad$key: ${_yamlScalar(child, quoteStrings)}');
      }
    }
    return;
  }
  if (value is List) {
    if (value.isEmpty) {
      out.writeln('$pad[]');
      return;
    }
    for (final item in value) {
      if (item is Map || item is List) {
        out.writeln('$pad-');
        _writeYaml(item, out, indent + 2, quoteStrings);
      } else {
        out.writeln('$pad- ${_yamlScalar(item, quoteStrings)}');
      }
    }
    return;
  }
  out.writeln('$pad${_yamlScalar(value, quoteStrings)}');
}

String _yamlKey(String key) {
  if (key.isEmpty ||
      key.contains(RegExp(r'[:#\[\]{}\n\r\t]')) ||
      key.startsWith(RegExp(r'[-?&*!|>%@`]'))) {
    return jsonEncode(key);
  }
  return key;
}

String _yamlScalar(Object? value, bool quoteStrings) {
  if (value == null) return 'null';
  if (value is num || value is bool) return value.toString();
  final text = value.toString();
  if (quoteStrings ||
      text.isEmpty ||
      text.contains('\n') ||
      text.contains(RegExp(r'[:#\[\]{},&*!|>%@`]')) ||
      text.trim() != text ||
      text.startsWith(RegExp(r'[-?]'))) {
    return jsonEncode(text);
  }
  return text;
}
