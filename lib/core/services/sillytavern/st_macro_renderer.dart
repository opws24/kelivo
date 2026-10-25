import 'dart:math';

import '../../tavern/models/tavern_variable_scope.dart';
import '../../tavern/services/tavern_variable_snapshot.dart';

class StMacroContext {
  const StMacroContext({
    required this.characterName,
    required this.userName,
    this.description = '',
    this.personality = '',
    this.scenario = '',
    this.mesExamples = '',
    this.personaDescription = '',
    this.system = '',
    this.modelId = '',
  });

  final String characterName;
  final String userName;
  final String description;
  final String personality;
  final String scenario;
  final String mesExamples;
  final String personaDescription;
  final String system;
  final String modelId;
}

/// Renders the static subset of SillyTavern macros, and — when [dynamic] is
/// enabled — the chat-scoped variable, random and last-message macros.
///
/// Dynamic rendering is opt-in per preset: those macros change between turns,
/// which defeats provider prefix caching unless the preset is placed at the
/// end of the request.
class StMacroRenderer {
  const StMacroRenderer._();

  static final RegExp _macro = RegExp(r'\{\{([\s\S]*?)\}\}');

  static String render(
    String input,
    StMacroContext context, {
    Map<String, String>? variables,
    String lastUserMessage = '',
    String lastCharMessage = '',
    bool dynamic = false,
    Random? random,
    TavernVariableSnapshot? variableSnapshot,
  }) {
    if (input.isEmpty) return input;
    final vars = variables ?? <String, String>{};
    final rng = random ?? Random();
    var out = _renderMacros(
      input,
      context,
      vars,
      lastUserMessage,
      lastCharMessage,
      dynamic,
      rng,
      0,
      variableSnapshot,
    );
    out = out.replaceAll('<BOT>', context.characterName);
    out = out.replaceAll('<USER>', context.userName);
    // Unknown or malformed macros must not leak template syntax to the model.
    out = out.replaceAll(_macro, '');
    return out;
  }

  static String _renderMacros(
    String input,
    StMacroContext context,
    Map<String, String> variables,
    String lastUserMessage,
    String lastCharMessage,
    bool dynamic,
    Random random,
    int depth,
    TavernVariableSnapshot? variableSnapshot,
  ) {
    if (depth > 4) return input;
    String nested(String value) => _renderMacros(
      value,
      context,
      variables,
      lastUserMessage,
      lastCharMessage,
      dynamic,
      random,
      depth + 1,
      variableSnapshot,
    );

    return input.replaceAllMapped(_macro, (match) {
      final body = match.group(1)!;
      final trimmed = body.trim();
      if (trimmed.startsWith('//')) return '';

      var command = trimmed;
      var args = '';
      final doubleColon = trimmed.indexOf('::');
      if (doubleColon >= 0) {
        command = trimmed.substring(0, doubleColon).trim();
        args = trimmed.substring(doubleColon + 2);
      } else {
        // Tolerate the single-colon random form, e.g. {{random:a,b}}.
        final colon = trimmed.indexOf(':');
        if (colon >= 0) {
          command = trimmed.substring(0, colon).trim();
          args = trimmed.substring(colon + 1);
        }
      }

      final variableValue = _renderVariableMacro(
        command,
        args,
        variableSnapshot,
      );
      if (variableValue != null) return variableValue;

      switch (command.toLowerCase()) {
        case 'char':
          return context.characterName;
        case 'user':
          return context.userName;
        case 'description':
          return context.description;
        case 'personality':
          return context.personality;
        case 'scenario':
          return context.scenario;
        case 'mesexamples':
          return context.mesExamples;
        case 'personadescription':
        case 'persona':
          return context.personaDescription;
        case 'system':
          return context.system;
        case 'model':
          return context.modelId;
        case 'setvar':
          if (!dynamic) return '';
          final split = args.indexOf('::');
          if (split < 0) return '';
          final name = args.substring(0, split).trim();
          if (name.isEmpty) return '';
          variables[name] = nested(args.substring(split + 2));
          return '';
        case 'getvar':
          if (!dynamic) return '';
          return nested(variables[args.trim()] ?? '');
        case 'addvar':
          if (!dynamic) return '';
          final split = args.indexOf('::');
          if (split < 0) return '';
          final name = args.substring(0, split).trim();
          if (name.isEmpty) return '';
          final delta = nested(args.substring(split + 2));
          final current = variables[name] ?? '';
          final currentNumber = num.tryParse(current);
          final deltaNumber = num.tryParse(delta);
          variables[name] = currentNumber != null && deltaNumber != null
              ? '${currentNumber + deltaNumber}'
              : '$current$delta';
          return '';
        case 'incvar':
        case 'decvar':
          if (!dynamic) return '';
          final name = args.trim();
          if (name.isEmpty) return '';
          final current = int.tryParse(variables[name] ?? '') ?? 0;
          final next = command.toLowerCase() == 'incvar'
              ? current + 1
              : current - 1;
          variables[name] = '$next';
          return '$next';
        case 'random':
        case 'pick':
          if (!dynamic) return '';
          var options = args.split('::');
          if (options.length <= 1 && args.contains(',')) {
            options = args.split(',');
          }
          options = options.where((option) => option.isNotEmpty).toList();
          if (options.isEmpty) return '';
          return nested(options[random.nextInt(options.length)]);
        case 'lastusermessage':
        case 'input':
          return dynamic ? lastUserMessage : '';
        case 'lastcharmessage':
          return dynamic ? lastCharMessage : '';
        case 'newline':
          return '\n';
        case 'trim':
        case 'noop':
          return '';
        case 'time':
        case 'date':
        case 'weekday':
        case 'isotime':
        case 'isodate':
          // Deliberately empty: clock macros would change the prefix every
          // turn, which is what this renderer is designed to avoid.
          return '';
        default:
          return '';
      }
    });
  }

  static String? _renderVariableMacro(
    String command,
    String path,
    TavernVariableSnapshot? snapshot,
  ) {
    if (snapshot == null) return null;
    var name = command.trim().toLowerCase();
    if (name.isEmpty) return null;

    var quoted = false;
    if (name.endsWith('_quoted')) {
      quoted = true;
      name = name.substring(0, name.length - '_quoted'.length);
    }
    final isFormat = name.startsWith('format_');
    final isGet = name.startsWith('get_');
    if (!isFormat && !isGet) return null;

    final prefix = isFormat ? 'format_' : 'get_';
    final rest = name.substring(prefix.length);
    const suffix = '_variable';
    if (!rest.endsWith(suffix)) return null;
    final scopeName = rest.substring(0, rest.length - suffix.length);
    final scope = switch (scopeName) {
      'global' => TavernVariableScope.global,
      'character' => TavernVariableScope.character,
      'chat' => TavernVariableScope.chat,
      'preset' => TavernVariableScope.preset,
      'message' => TavernVariableScope.message,
      _ => null,
    };
    if (scope == null) return null;

    final trimmedPath = path.trim();
    if (isFormat) {
      return snapshot.renderFormat(scope, trimmedPath, quoted: quoted);
    }
    return snapshot.renderGet(scope, trimmedPath);
  }
}
