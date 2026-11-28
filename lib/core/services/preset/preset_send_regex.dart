import '../../models/assistant_regex.dart';
import '../../models/preset/chat_preset.dart';
import '../../../utils/assistant_regex.dart';
import '../sillytavern/character_card_mapping.dart';

/// Applies SillyTavern `promptOnly` regex scripts to the outgoing history.
///
/// The chat renderer already honours preset rules for display, but display
/// rules never reach the model. Without this pass the preset's
/// "hide the thought chain from the AI" / "compress old summaries" rules are
/// dead weight and every turn re-sends the full reasoning text.
class PresetSendRegex {
  const PresetSendRegex._();

  static void applyToMessages(
    List<Map<String, dynamic>> messages, {
    required ChatPreset? preset,
    List<AssistantRegex> assistantRules = const <AssistantRegex>[],
    List<AssistantRegex> extensionRules = const <AssistantRegex>[],
  }) {
    if (messages.isEmpty) return;
    final presetRules = mapPresetRegexScripts(
      preset,
    ).where((rule) => rule.enabled).toList(growable: false);
    if (presetRules.isEmpty &&
        assistantRules.isEmpty &&
        extensionRules.isEmpty) {
      return;
    }

    // SillyTavern depth is the distance from the newest chat message. System
    // and tool rows do not consume a depth slot; the empty assistant
    // placeholder never reaches this list (buildApiMessages drops it).
    var depth = 0;
    for (var i = messages.length - 1; i >= 0; i--) {
      final role = (messages[i]['role'] ?? '').toString();
      final AssistantRegexScope? scope = switch (role) {
        'assistant' => AssistantRegexScope.assistant,
        'user' => AssistantRegexScope.user,
        _ => null,
      };
      if (scope == null) continue;

      final content = messages[i]['content'];
      if (content is String && content.isNotEmpty) {
        final rules = <AssistantRegex>[
          // The assistant's own rules keep their historical behaviour: they
          // only ever applied to assistant turns.
          if (scope == AssistantRegexScope.assistant) ...assistantRules,
          ...presetRules,
          ...extensionRules,
        ];
        if (rules.isNotEmpty) {
          messages[i]['content'] = applyRegexRules(
            content,
            rules: rules,
            scope: scope,
            target: AssistantRegexTransformTarget.send,
            depth: depth,
          );
        }
      }
      depth++;
    }
  }
}
