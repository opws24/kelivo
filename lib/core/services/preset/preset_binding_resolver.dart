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

  /// Resolves the preset that generation will actually use.
  ///
  /// A stale id (for example after re-importing a preset) must not make the
  /// panel disagree with the prompt pipeline: when the direct id is unknown,
  /// fall back to the assistant preset and then the app-wide preset. An empty
  /// conversation override still means "no preset", as in [resolvePresetId].
  static String? resolveEffectivePresetId({
    required Assistant? assistant,
    required Map<String, dynamic> conversationExtras,
    required String? globalPresetId,
    required String? Function(String? id) validId,
  }) {
    final direct = validId(
      resolvePresetId(
        assistant: assistant,
        conversationExtras: conversationExtras,
        globalPresetId: globalPresetId,
      ),
    );
    if (direct != null) return direct;
    if (hasExplicitOverride(conversationExtras)) {
      final raw = conversationExtras[idKey];
      if (raw is String && raw.trim().isEmpty) return null;
    }
    return validId(assistant?.presetId) ?? validId(globalPresetId);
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
