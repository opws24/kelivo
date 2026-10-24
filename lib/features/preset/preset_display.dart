import '../../core/models/preset/chat_preset.dart';
import '../../core/models/preset/preset_generation_settings.dart';

String presetFormatLabel(PresetImportFormat format) => switch (format) {
  PresetImportFormat.openAiPreset => 'SillyTavern · Chat Completion',
  PresetImportFormat.textGenSampler => 'SillyTavern · TextGen',
  PresetImportFormat.koboldSampler => 'SillyTavern · Kobold',
  PresetImportFormat.novelAiSampler => 'SillyTavern · NovelAI',
  PresetImportFormat.masterBundle => 'SillyTavern · Bundle',
  PresetImportFormat.contextTemplate => 'SillyTavern · Context',
  PresetImportFormat.instructTemplate => 'SillyTavern · Instruct',
  PresetImportFormat.sysprompt => 'SillyTavern · System prompt',
  PresetImportFormat.reasoning => 'SillyTavern · Reasoning',
  PresetImportFormat.unknown => 'SillyTavern',
};

String presetSamplerSummary(PresetGenerationSettings samplers) {
  final parts = <String>[];
  if (samplers.temperature != null) {
    parts.add('T ${_number(samplers.temperature!)}');
  }
  if (samplers.topP != null) parts.add('top_p ${_number(samplers.topP!)}');
  if (samplers.topK != null) parts.add('top_k ${samplers.topK}');
  if (samplers.maxTokens != null) parts.add('max ${samplers.maxTokens}');
  return parts.join(' · ');
}

String presetPromptsSummary(ChatPreset preset) {
  final total = preset.prompts.length;
  final enabled = preset.enabledPrompts.length;
  return '$enabled/$total prompts';
}

String _number(double value) =>
    value == value.roundToDouble() ? value.toStringAsFixed(1) : '$value';
