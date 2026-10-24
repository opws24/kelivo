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

/// Renders the static subset of SillyTavern macros.
///
/// Time, random, variable and history macros are deliberately left empty:
/// they change between turns, which would prevent the prompt prefix from
/// staying stable after the user settles on a preset.
class StMacroRenderer {
  const StMacroRenderer._();

  static final RegExp _dynamicMacro = RegExp(
    r'\{\{(?:time|date|weekday|isotime|isodate|input|random|pick|roll|'
    r'getvar|setvar|addvar|incvar|decvar|lastMessage|lastUserMessage|'
    r'lastCharMessage|newline|noop)\b[^}]*\}\}',
    caseSensitive: false,
  );

  static String render(String input, StMacroContext context) {
    if (input.isEmpty) return input;
    var out = input;
    out = _replace(out, 'char', context.characterName);
    out = _replace(out, 'user', context.userName);
    out = _replace(out, 'description', context.description);
    out = _replace(out, 'personality', context.personality);
    out = _replace(out, 'scenario', context.scenario);
    out = _replace(out, 'mesExamples', context.mesExamples);
    out = _replace(out, 'personaDescription', context.personaDescription);
    out = _replace(out, 'persona', context.personaDescription);
    out = _replace(out, 'system', context.system);
    out = _replace(out, 'model', context.modelId);
    out = out.replaceAll('<BOT>', context.characterName);
    out = out.replaceAll('<USER>', context.userName);
    out = out.replaceAll(RegExp(r'\{\{trim\}\}', caseSensitive: false), '');
    out = out.replaceAll(_dynamicMacro, '');
    // Unknown macros have no runtime value here; leaving the literal braces in
    // the prompt would confuse the model.
    out = out.replaceAll(RegExp(r'\{\{[^{}]*\}\}'), '');
    return out;
  }

  static String _replace(String input, String macro, String value) => input
      .replaceAll(RegExp('\\{\\{$macro\\}\\}', caseSensitive: false), value);
}
