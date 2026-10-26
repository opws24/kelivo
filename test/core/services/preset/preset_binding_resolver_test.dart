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

  group('resolveEffectivePresetId', () {
    const known = <String>{
      'conversation-preset',
      'assistant-preset',
      'global-preset',
    };
    String? valid(String? id) => known.contains(id) ? id : null;

    test('keeps a resolvable direct binding', () {
      expect(
        PresetBinding.resolveEffectivePresetId(
          assistant: assistantWithPreset,
          conversationExtras: const {
            PresetBinding.idKey: 'conversation-preset',
          },
          globalPresetId: 'global-preset',
          validId: valid,
        ),
        'conversation-preset',
      );
    });

    test('stale conversation id falls back like generation', () {
      expect(
        PresetBinding.resolveEffectivePresetId(
          assistant: assistantWithPreset,
          conversationExtras: const {PresetBinding.idKey: 'deleted-preset'},
          globalPresetId: 'global-preset',
          validId: valid,
        ),
        'assistant-preset',
      );
      expect(
        PresetBinding.resolveEffectivePresetId(
          assistant: assistantWithoutPreset,
          conversationExtras: const {PresetBinding.idKey: 'deleted-preset'},
          globalPresetId: 'global-preset',
          validId: valid,
        ),
        'global-preset',
      );
    });

    test('stale assistant id falls back to the global preset', () {
      expect(
        PresetBinding.resolveEffectivePresetId(
          assistant: const Assistant(
            id: 'assistant-3',
            name: 'Assistant 3',
            presetId: 'deleted-preset',
          ),
          conversationExtras: const <String, dynamic>{},
          globalPresetId: 'global-preset',
          validId: valid,
        ),
        'global-preset',
      );
    });

    test('an empty override still disables fallback', () {
      expect(
        PresetBinding.resolveEffectivePresetId(
          assistant: assistantWithPreset,
          conversationExtras: const {PresetBinding.idKey: ''},
          globalPresetId: 'global-preset',
          validId: valid,
        ),
        isNull,
      );
    });

    test('a non-string override falls back to assistant then global', () {
      expect(
        PresetBinding.resolveEffectivePresetId(
          assistant: assistantWithPreset,
          conversationExtras: const {PresetBinding.idKey: 42},
          globalPresetId: 'global-preset',
          validId: valid,
        ),
        'assistant-preset',
      );
    });
  });
}
