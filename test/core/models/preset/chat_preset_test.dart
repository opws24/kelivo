import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/models/preset/chat_preset.dart';
import 'package:Kelivo/core/models/preset/preset_generation_settings.dart';
import 'package:Kelivo/core/models/preset/preset_prompt_block.dart';
import 'package:Kelivo/core/models/preset/preset_templates.dart';

void main() {
  test('round-trips every preset section', () {
    final preset = ChatPreset(
      id: 'preset-1',
      name: 'Tavern',
      description: 'imported',
      origin: PresetOrigin.sillyTavern,
      importFormat: PresetImportFormat.openAiPreset,
      sourceFileName: 'Default.json',
      samplers: const PresetGenerationSettings(
        temperature: 0.9,
        topP: 0.95,
        topK: 40,
        maxTokens: 2048,
        frequencyPenalty: 0.1,
        presencePenalty: 0.2,
        seed: 7,
        stop: ['</s>'],
        samplerKind: PresetSamplerKind.openAi,
      ),
      prompts: [
        PresetPromptBlock(
          id: 'p1',
          identifier: 'main',
          name: 'Main Prompt',
          content: 'Write {{char}} next reply.',
          marker: PresetPromptMarker.main,
        ),
        PresetPromptBlock(
          id: 'p2',
          identifier: 'jailbreak',
          name: 'Jailbreak',
          content: '',
          enabled: false,
          marker: PresetPromptMarker.jailbreak,
        ),
        PresetPromptBlock(
          id: 'p3',
          identifier: 'custom',
          name: 'Depth',
          content: 'Remember.',
          injectionPosition: PresetInjectionPosition.absolute,
          injectionDepth: 4,
          injectionOrder: 100,
        ),
      ],
      contextTemplate: const PresetContextTemplate(
        name: 'Default',
        storyString: '{{description}}',
        exampleSeparator: '***',
      ),
      instructTemplate: const PresetInstructTemplate(
        name: 'ChatML',
        stopSequence: '<|im_end|>',
      ),
      sysprompt: const PresetSysprompt(name: 'Neutral', content: 'System'),
      reasoning: const PresetReasoning(
        name: 'DeepSeek',
        prefix: '<think>',
        separator: '\n',
      ),
      dynamicMacros: true,
      placement: PresetPlacement.tail,
      warnings: const ['dropped field'],
      unsupportedFields: const ['top_a'],
    );

    final decoded = ChatPreset.fromJson(preset.toJson());

    expect(decoded.id, preset.id);
    expect(decoded.name, preset.name);
    expect(decoded.origin, PresetOrigin.sillyTavern);
    expect(decoded.importFormat, PresetImportFormat.openAiPreset);
    expect(decoded.samplers.temperature, 0.9);
    expect(decoded.samplers.topK, 40);
    expect(decoded.samplers.stop, ['</s>']);
    expect(decoded.prompts, hasLength(3));
    expect(decoded.prompts.first.marker, PresetPromptMarker.main);
    expect(decoded.prompts[1].enabled, isFalse);
    expect(
      decoded.prompts[2].injectionPosition,
      PresetInjectionPosition.absolute,
    );
    expect(decoded.contextTemplate!.exampleSeparator, '***');
    expect(decoded.instructTemplate!.stopSequence, '<|im_end|>');
    expect(decoded.sysprompt!.content, 'System');
    expect(decoded.reasoning!.prefix, '<think>');
    expect(decoded.dynamicMacros, isTrue);
    expect(decoded.placement, PresetPlacement.tail);
    expect(decoded.warnings, ['dropped field']);
    expect(decoded.unsupportedFields, ['top_a']);
  });

  test('exposes enabled prompt helpers', () {
    final preset = ChatPreset(
      prompts: [
        PresetPromptBlock(id: 'a', content: 'one'),
        PresetPromptBlock(id: 'b', content: 'two', enabled: false),
        PresetPromptBlock(
          id: 'c',
          content: 'three',
          injectionPosition: PresetInjectionPosition.absolute,
        ),
      ],
    );

    expect(preset.enabledPrompts.map((prompt) => prompt.id), ['a', 'c']);
    expect(preset.hasPromptBlocks, isTrue);
    expect(preset.absolutePromptCount, 1);
  });

  test('missing optional JSON fields fall back safely', () {
    final decoded = ChatPreset.fromJson({'id': 'x', 'name': 'Bare'});

    expect(decoded.origin, PresetOrigin.kelivo);
    expect(decoded.importFormat, PresetImportFormat.unknown);
    expect(decoded.samplers.isEmpty, isTrue);
    expect(decoded.prompts, isEmpty);
    expect(decoded.contextTemplate, isNull);
    expect(decoded.warnings, isEmpty);
  });

  test('maps standard identifiers to markers', () {
    expect(
      PresetPromptMarkerJson.fromIdentifier('charDescription'),
      PresetPromptMarker.charDescription,
    );
    expect(
      PresetPromptMarkerJson.fromIdentifier('chatHistory'),
      PresetPromptMarker.chatHistory,
    );
    expect(
      PresetPromptMarkerJson.fromIdentifier('unknown'),
      PresetPromptMarker.none,
    );
  });
}
