import '../../models/assistant.dart';
import '../../models/generation_sampling.dart';
import '../../models/preset/chat_preset.dart';

class PresetGenerationResolver {
  const PresetGenerationResolver._();

  /// Resolves a forced thinking budget from the preset (or a per-conversation
  /// override), or null when the assistant/global setting should decide.
  ///
  /// SillyTavern's `show_thoughts` is a UI switch, but a preset that turns it
  /// off clearly expects no native reasoning to run. A preset that asks for
  /// `reasoning_effort: "none"` / `"off"` means the same thing.
  static int? thinkingBudgetOverride({
    required Assistant? assistant,
    required ChatPreset? preset,
    required Map<String, dynamic> conversationExtras,
  }) {
    final extra = _asInt(conversationExtras['generation.thinkingBudget']);
    if (extra != null) return extra;
    // An explicit per-assistant budget is the user's latest word.
    if (assistant?.thinkingBudget != null) return null;

    final raw = preset?.raw;
    if (raw == null) return null;
    if (raw['show_thoughts'] == false) return 0;
    final effort = raw['reasoning_effort'];
    if (effort is String) {
      final value = effort.trim().toLowerCase();
      if (value == 'none' || value == 'off') return 0;
    }
    return null;
  }

  static GenerationSampling resolve({
    required Assistant? assistant,
    required ChatPreset? preset,
    required Map<String, dynamic> conversationExtras,
  }) {
    double? extraDouble(String key) =>
        _asDouble(conversationExtras['generation.$key']);
    int? extraInt(String key) => _asInt(conversationExtras['generation.$key']);
    List<String>? extraStrings(String key) =>
        _asStringList(conversationExtras['generation.$key']);

    final samplers = preset?.samplers;
    return GenerationSampling(
      temperature:
          extraDouble('temperature') ??
          samplers?.temperature ??
          assistant?.temperature,
      topP: extraDouble('topP') ?? samplers?.topP ?? assistant?.topP,
      topK: extraInt('topK') ?? samplers?.topK,
      maxTokens:
          extraInt('maxTokens') ?? samplers?.maxTokens ?? assistant?.maxTokens,
      frequencyPenalty:
          extraDouble('frequencyPenalty') ?? samplers?.frequencyPenalty,
      presencePenalty:
          extraDouble('presencePenalty') ?? samplers?.presencePenalty,
      seed: extraInt('seed') ?? samplers?.seed,
      stop: extraStrings('stop') ?? samplers?.stop ?? const <String>[],
    );
  }

  static double? _asDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static int? _asInt(Object? value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static List<String>? _asStringList(Object? value) {
    if (value is List) {
      return [
        for (final item in value)
          if (item.toString().isNotEmpty) item.toString(),
      ];
    }
    if (value is String && value.isNotEmpty) return [value];
    return null;
  }
}
