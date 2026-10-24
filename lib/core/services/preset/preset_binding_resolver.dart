import '../../models/assistant.dart';

/// Reads the preset binding for a conversation.
///
/// A missing `preset.id` inherits the assistant preset and then the app-wide
/// active preset, an empty string explicitly disables presets for the
/// conversation, and any other value is a preset id override.
class PresetBinding {
  const PresetBinding._();

  static const String idKey = 'preset.id';

  static String? resolvePresetId({
    required Assistant? assistant,
    required Map<String, dynamic> conversationExtras,
    String? globalPresetId,
  }) {
    if (conversationExtras.containsKey(idKey)) {
      final raw = conversationExtras[idKey];
      if (raw is String) return raw.trim().isEmpty ? null : raw;
      return null;
    }
    final assistantPreset = assistant?.presetId?.trim();
    if (assistantPreset != null && assistantPreset.isNotEmpty) {
      return assistantPreset;
    }
    final global = globalPresetId?.trim();
    return global == null || global.isEmpty ? null : global;
  }

  static bool hasExplicitOverride(Map<String, dynamic> conversationExtras) =>
      conversationExtras.containsKey(idKey);

  static Map<String, dynamic> applyTo(
    Map<String, dynamic> extras,
    String? presetId,
  ) {
    final next = Map<String, dynamic>.from(extras);
    if (presetId == null) {
      next.remove(idKey);
    } else {
      next[idKey] = presetId;
    }
    return next;
  }
}
