import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/models/assistant.dart';
import 'package:Kelivo/core/services/preset/preset_binding_resolver.dart';

void main() {
  const assistantWithPreset = Assistant(
    id: 'assistant',
    name: 'Assistant',
    presetId: 'assistant-preset',
  );
  const assistantWithoutPreset = Assistant(
    id: 'assistant-2',
    name: 'Assistant 2',
  );

  test('conversation override wins over assistant and global presets', () {
    expect(
      PresetBinding.resolvePresetId(
        assistant: assistantWithPreset,
        conversationExtras: const {PresetBinding.idKey: 'conversation-preset'},
        globalPresetId: 'global-preset',
      ),
      'conversation-preset',
    );
  });

  test('assistant binding wins over the global preset', () {
    expect(
      PresetBinding.resolvePresetId(
        assistant: assistantWithPreset,
        conversationExtras: const <String, dynamic>{},
        globalPresetId: 'global-preset',
      ),
      'assistant-preset',
    );
  });

  test('global preset is inherited when nothing else is bound', () {
    expect(
      PresetBinding.resolvePresetId(
        assistant: assistantWithoutPreset,
        conversationExtras: const <String, dynamic>{},
        globalPresetId: 'global-preset',
      ),
      'global-preset',
    );
  });

  test('an empty conversation override disables every preset', () {
    expect(
      PresetBinding.resolvePresetId(
        assistant: assistantWithPreset,
        conversationExtras: const {PresetBinding.idKey: ''},
        globalPresetId: 'global-preset',
      ),
      isNull,
    );
  });
}
