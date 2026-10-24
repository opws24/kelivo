import '../../models/preset/chat_preset.dart';

enum StImportFormat {
  presetOpenAi,
  presetTextGen,
  presetKobold,
  presetNovelAi,
  presetMasterBundle,
  contextTemplate,
  instructTemplate,
  sysprompt,
  reasoning,
  characterCardJson,
  characterCardPng,
  charx,
  lorebook,
  persona,
  unknown,
}

sealed class StImportPayload {
  const StImportPayload();
}

final class StPresetImport extends StImportPayload {
  const StPresetImport(this.preset);

  final ChatPreset preset;
}

class StImportResult {
  const StImportResult({
    required this.format,
    this.payload,
    this.warnings = const <String>[],
    this.unsupportedFields = const <String>[],
  });

  final StImportFormat format;
  final StImportPayload? payload;
  final List<String> warnings;
  final List<String> unsupportedFields;

  ChatPreset? get preset =>
      payload is StPresetImport ? (payload! as StPresetImport).preset : null;
}
