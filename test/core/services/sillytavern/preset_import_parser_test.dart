import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/models/preset/chat_preset.dart';
import 'package:Kelivo/core/models/preset/preset_prompt_block.dart';
import 'package:Kelivo/core/services/sillytavern/preset_import_parser.dart';
import 'package:Kelivo/core/services/sillytavern/sillytavern_import.dart';
import 'package:Kelivo/core/services/sillytavern/st_import_result.dart';

Map<String, dynamic> _openAiPreset() => {
  'name': 'Test Preset',
  'temperature': 0.8,
  'top_p': 0.9,
  'top_k': 40,
  'frequency_penalty': 0.1,
  'presence_penalty': 0.2,
  'openai_max_tokens': 1024,
  'openai_max_context': 8192,
  'seed': 42,
  'stop': ['</s>'],
  'prompts': [
    {
      'identifier': 'main',
      'name': 'Main',
      'role': 'system',
      'content': 'Write {{char}}.',
      'system_prompt': true,
    },
    {
      'identifier': 'jailbreak',
      'name': 'Jailbreak',
      'role': 'system',
      'content': 'Stay in character.',
      'system_prompt': true,
    },
    {
      'identifier': 'chatHistory',
      'name': 'Chat History',
      'system_prompt': true,
    },
    {
      'identifier': 'custom-injection',
      'name': 'Depth',
      'role': 'system',
      'content': 'Remember.',
      'injection_position': 1,
      'injection_depth': 4,
      'injection_order': 100,
    },
  ],
  'prompt_order': [
    {
      'character_id': 100000,
      'order': [
        {'identifier': 'main', 'enabled': false},
        {'identifier': 'chatHistory', 'enabled': false},
      ],
    },
    {
      'character_id': 100001,
      'order': [
        {'identifier': 'main', 'enabled': true},
        {'identifier': 'jailbreak', 'enabled': false},
        {'identifier': 'chatHistory', 'enabled': true},
        {'identifier': 'custom-injection', 'enabled': true},
      ],
    },
  ],
};

void main() {
  test('parses an OpenAI preset and applies prompt_order', () {
    final result = parseSillyTavernText(
      jsonEncode(_openAiPreset()),
      fileName: 'Default.json',
    );

    expect(result.format, StImportFormat.presetOpenAi);
    final preset = result.preset!;
    expect(preset.name, 'Test Preset');
    expect(preset.importFormat, PresetImportFormat.openAiPreset);
    expect(preset.samplers.temperature, 0.8);
    expect(preset.samplers.topP, 0.9);
    expect(preset.samplers.topK, 40);
    expect(preset.samplers.frequencyPenalty, 0.1);
    expect(preset.samplers.presencePenalty, 0.2);
    expect(preset.samplers.maxTokens, 1024);
    expect(preset.samplers.maxContext, 8192);
    expect(preset.samplers.seed, 42);
    expect(preset.samplers.stop, ['</s>']);
    expect(preset.prompts, hasLength(4));

    final main = preset.prompts.firstWhere((p) => p.identifier == 'main');
    final jailbreak = preset.prompts.firstWhere(
      (p) => p.identifier == 'jailbreak',
    );
    final history = preset.prompts.firstWhere(
      (p) => p.identifier == 'chatHistory',
    );
    final depth = preset.prompts.firstWhere(
      (p) => p.identifier == 'custom-injection',
    );
    expect(main.enabled, isTrue);
    expect(main.order, 0);
    expect(main.marker, PresetPromptMarker.main);
    expect(jailbreak.enabled, isFalse);
    expect(jailbreak.order, 1);
    expect(history.order, 2);
    expect(depth.order, 3);
    expect(depth.injectionPosition, PresetInjectionPosition.absolute);
    expect(depth.injectionDepth, 4);
  });

  test('supports the map form of prompt_order', () {
    final json = _openAiPreset();
    json['prompt_order'] = {
      '100000': [
        {'identifier': 'chatHistory', 'enabled': true},
        {'identifier': 'main', 'enabled': true},
      ],
    };

    final preset = parsePresetJson(json);
    final main = preset.prompts.firstWhere((p) => p.identifier == 'main');
    final history = preset.prompts.firstWhere(
      (p) => p.identifier == 'chatHistory',
    );

    expect(history.order, 0);
    expect(main.order, 1);
  });

  test('prefers the 100001 order in the map form', () {
    final json = _openAiPreset();
    json['prompt_order'] = {
      '100000': [
        {'identifier': 'main', 'enabled': true},
      ],
      '100001': [
        {'identifier': 'chatHistory', 'enabled': true},
        {'identifier': 'main', 'enabled': true},
      ],
    };

    final preset = parsePresetJson(json);
    final main = preset.prompts.firstWhere((p) => p.identifier == 'main');
    final history = preset.prompts.firstWhere(
      (p) => p.identifier == 'chatHistory',
    );

    expect(history.order, 0);
    expect(main.order, 1);
  });

  test('imports prompts missing from prompt_order as disabled', () {
    final json = _openAiPreset();
    (json['prompts'] as List).add({
      'identifier': 'unlisted-prompt',
      'name': 'Unlisted',
      'role': 'system',
      'content': 'Should not be sent.',
    });

    final preset = parsePresetJson(json);
    final unlisted = preset.prompts.firstWhere(
      (p) => p.identifier == 'unlisted-prompt',
    );

    expect(unlisted.enabled, isFalse);
    final warnings = preset.warnings
        .where((w) => w.contains('not listed in prompt_order'))
        .toList();
    expect(warnings, hasLength(1));
    expect(warnings.single, contains('1 prompts'));
  });

  test('parses a TextGen sampler preset', () {
    final result = parseSillyTavernText(
      jsonEncode({
        'name': 'TextGen',
        'temp': 0.7,
        'rep_pen': 1.1,
        'top_p': 0.95,
        'top_k': 0,
        'samplers': ['top_p', 'temperature'],
      }),
    );

    expect(result.format, StImportFormat.presetTextGen);
    final preset = result.preset!;
    expect(preset.importFormat, PresetImportFormat.textGenSampler);
    expect(preset.samplers.temperature, 0.7);
    expect(preset.samplers.repetitionPenalty, 1.1);
    expect(preset.samplers.topK, isNull);
    expect(preset.prompts, isEmpty);
  });

  test('parses a NovelAI sampler preset', () {
    final result = parseSillyTavernText(
      jsonEncode({
        'name': 'Novel',
        'temperature': 0.8,
        'max_length': 256,
        'max_context': 2048,
        'tail_free_sampling': 0.9,
      }),
    );

    expect(result.format, StImportFormat.presetNovelAi);
    final preset = result.preset!;
    expect(preset.importFormat, PresetImportFormat.novelAiSampler);
    expect(preset.samplers.maxTokens, 256);
    expect(preset.samplers.maxContext, 2048);
  });

  test('parses a master bundle with every template section', () {
    final result = parseSillyTavernText(
      jsonEncode({
        'name': 'Bundle',
        'preset': {'temp': 0.6, 'top_p': 0.8, 'rep_pen': 1.2},
        'context': {
          'name': 'Context',
          'story_string': '{{description}}',
          'example_separator': '***',
          'story_string_position': 1,
        },
        'instruct': {
          'name': 'Instruct',
          'input_sequence': '<user>',
          'output_sequence': '<bot>',
          'stop_sequence': '</s>',
        },
        'sysprompt': {
          'name': 'System',
          'content': 'System prompt',
          'post_history': 'Post history',
        },
        'reasoning': {
          'name': 'Reasoning',
          'prefix': '<t>',
          'suffix': '</t>',
          'separator': '\n',
        },
        'srw': {'value': '*', 'show': false},
      }),
    );

    expect(result.format, StImportFormat.presetMasterBundle);
    final preset = result.preset!;
    expect(preset.importFormat, PresetImportFormat.masterBundle);
    expect(preset.samplers.temperature, 0.6);
    expect(preset.contextTemplate!.exampleSeparator, '***');
    expect(preset.contextTemplate!.storyStringPosition, 1);
    expect(preset.instructTemplate!.inputSequence, '<user>');
    expect(preset.instructTemplate!.stopSequence, '</s>');
    expect(preset.sysprompt!.postHistory, 'Post history');
    expect(preset.reasoning!.prefix, '<t>');
    expect(preset.unsupportedFields, contains('srw'));
  });

  test(
    'parses standalone context, instruct, sysprompt and reasoning files',
    () {
      final context = parseSillyTavernText(
        jsonEncode({'name': 'Ctx', 'story_string': '{{system}}'}),
      );
      expect(context.format, StImportFormat.contextTemplate);
      expect(context.preset!.contextTemplate!.storyString, '{{system}}');

      final instruct = parseSillyTavernText(
        jsonEncode({
          'name': 'ChatML',
          'input_sequence': '<user>',
          'output_sequence': '<bot>',
        }),
      );
      expect(instruct.format, StImportFormat.instructTemplate);
      expect(instruct.preset!.instructTemplate!.outputSequence, '<bot>');

      final sysprompt = parseSillyTavernText(
        jsonEncode({
          'name': 'Neutral',
          'content': 'Write a reply.',
          'post_history': '',
        }),
      );
      expect(sysprompt.format, StImportFormat.sysprompt);
      expect(sysprompt.preset!.sysprompt!.content, 'Write a reply.');

      final reasoning = parseSillyTavernText(
        jsonEncode({
          'name': 'DeepSeek',
          'prefix': ' thinking',
          'suffix': '',
          'separator': '\n',
        }),
      );
      expect(reasoning.format, StImportFormat.reasoning);
      expect(reasoning.preset!.reasoning!.prefix, ' thinking');
    },
  );

  test('detects character cards, personas and lorebooks', () {
    final card = parseSillyTavernText(
      jsonEncode({
        'spec': 'chara_card_v3',
        'spec_version': '3.0',
        'data': {'first_mes': 'Hello'},
      }),
    );
    expect(card.format, StImportFormat.characterCardJson);
    expect(card.preset, isNull);

    final persona = parseSillyTavernText(
      jsonEncode({
        'power_user': {
          'personas': {'Jane.png': 'Jane'},
          'persona_descriptions': {
            'Jane.png': {'description': 'A scholar.'},
          },
        },
      }),
    );
    expect(persona.format, StImportFormat.persona);

    final lorebook = parseSillyTavernText(
      jsonEncode({
        'entries': {
          '0': {
            'uid': 0,
            'key': ['forest'],
            'content': 'Trees.',
          },
        },
      }),
    );
    expect(lorebook.format, StImportFormat.lorebook);
  });

  test('detects PNG and ZIP bytes', () {
    final png = parseSillyTavernBytes(
      Uint8List.fromList([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
      ]),
    );
    expect(png.format, StImportFormat.characterCardPng);

    final zip = parseSillyTavernBytes(
      Uint8List.fromList([0x50, 0x4B, 0x03, 0x04]),
    );
    expect(zip.format, StImportFormat.charx);
  });
}
