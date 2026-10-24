/// Marks messages produced by a prompt preset. The key never reaches a
/// provider; [MessageBuilderService.stripInternalRevisionIds] removes it
/// before sending.
const String presetPromptMarkerKey = '_kelivo_preset_prompt';

bool isPresetPromptMessage(Map<String, dynamic> message) =>
    message[presetPromptMarkerKey] == true;
