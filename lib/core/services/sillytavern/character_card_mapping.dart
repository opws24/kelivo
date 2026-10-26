import 'package:uuid/uuid.dart';

import '../../models/assistant_regex.dart';
import '../../models/character_card.dart';
import '../../models/preset/chat_preset.dart';
import 'st_macro_renderer.dart';

String composeCharacterCardSystemPrompt(
  CharacterCard card, {
  required String userName,
}) {
  final parts = <String>[];
  if (card.systemPrompt.trim().isNotEmpty) {
    parts.add(card.systemPrompt.trim());
  }
  if (card.description.trim().isNotEmpty) {
    parts.add(card.description.trim());
  }
  if (card.personality.trim().isNotEmpty) {
    parts.add('Personality: ${card.personality.trim()}');
  }
  if (card.scenario.trim().isNotEmpty) {
    parts.add('Scenario: ${card.scenario.trim()}');
  }
  if (card.mesExample.trim().isNotEmpty) {
    parts.add('Example dialogue:\n${card.mesExample.trim()}');
  }
  if (card.postHistoryInstructions.trim().isNotEmpty) {
    parts.add(card.postHistoryInstructions.trim());
  }
  return StMacroRenderer.render(
    parts.join('\n\n'),
    StMacroContext(characterName: card.name, userName: userName),
  );
}

List<AssistantRegex> mapCharacterCardRegexScripts(CharacterCard card) =>
    mapSillyTavernRegexScripts(card.regexScripts);

/// Reads the regex extension SillyTavern stores on imported presets.
///
/// Preset exports keep them under `extensions.regex_scripts`; losing this map
/// makes cards that turn text into HTML (status bars, option panels) never
/// reach the renderer.
List<AssistantRegex> mapPresetRegexScripts(ChatPreset? preset) {
  final extensions = preset?.raw?['extensions'];
  if (extensions is! Map) return const <AssistantRegex>[];
  final scripts = extensions['regex_scripts'];
  if (scripts is! List) return const <AssistantRegex>[];
  return mapSillyTavernRegexScripts([
    for (final item in scripts)
      if (item is Map) item.cast<String, dynamic>(),
  ]);
}

List<AssistantRegex> mapSillyTavernRegexScripts(
  Iterable<Map<String, dynamic>> scripts,
) {
  final rules = <AssistantRegex>[];
  for (final raw in scripts) {
    final literal = parseRegexLiteral((raw['findRegex'] ?? '').toString());
    if (literal.pattern.trim().isEmpty) continue;

    final placements = raw['placement'];
    final scopes = <AssistantRegexScope>{};
    if (placements is List) {
      for (final item in placements) {
        final value = item is num ? item.toInt() : int.tryParse('$item');
        if (value == 1) scopes.add(AssistantRegexScope.user);
        if (value == 2) scopes.add(AssistantRegexScope.assistant);
      }
    }
    if (scopes.isEmpty) {
      scopes.addAll(const [
        AssistantRegexScope.user,
        AssistantRegexScope.assistant,
      ]);
    }

    final promptOnly = raw['promptOnly'] == true;
    final markdownOnly = raw['markdownOnly'] == true;
    rules.add(
      AssistantRegex(
        id: (raw['id'] as String?) ?? const Uuid().v4(),
        name: (raw['scriptName'] as String?) ?? '',
        pattern: literal.pattern,
        flags: literal.flags,
        replacement:
            (raw['replaceString'] as String?)?.replaceAll('{{match}}', r'$0') ??
            '',
        scopes: scopes.toList(growable: false),
        visualOnly: !promptOnly && markdownOnly,
        replaceOnly: promptOnly,
        enabled: raw['disabled'] != true,
        minDepth: _intOrNull(raw['minDepth']),
        maxDepth: _intOrNull(raw['maxDepth']),
      ),
    );
  }
  return rules;
}

int? _intOrNull(Object? value) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

({String pattern, String flags}) parseRegexLiteral(String raw) {
  final trimmed = raw.trim();
  if (trimmed.startsWith('/')) {
    final lastSlash = trimmed.lastIndexOf('/');
    if (lastSlash > 0) {
      return (
        pattern: trimmed.substring(1, lastSlash),
        flags: trimmed.substring(lastSlash + 1),
      );
    }
  }
  return (pattern: trimmed, flags: '');
}
