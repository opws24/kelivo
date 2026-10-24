import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/models/assistant.dart';
import 'package:Kelivo/core/models/preset/chat_preset.dart';
import 'package:Kelivo/core/models/preset/preset_generation_settings.dart';
import 'package:Kelivo/core/services/preset/preset_generation_resolver.dart';

void main() {
  const assistant = Assistant(
    id: 'a1',
    name: 'A',
    temperature: 0.7,
    topP: 0.8,
    maxTokens: 100,
  );

  final preset = ChatPreset(
    samplers: const PresetGenerationSettings(
      temperature: 0.9,
      topK: 40,
      frequencyPenalty: 0.1,
      presencePenalty: 0.2,
      seed: 7,
      stop: ['</s>'],
    ),
  );

  test('conversation override wins, then preset, then assistant', () {
    final sampling = PresetGenerationResolver.resolve(
      assistant: assistant,
      preset: preset,
      conversationExtras: const {
        'generation.temperature': 0.5,
        'generation.maxTokens': 200,
      },
    );

    expect(sampling.temperature, 0.5);
    expect(sampling.topP, 0.8);
    expect(sampling.topK, 40);
    expect(sampling.maxTokens, 200);
    expect(sampling.frequencyPenalty, 0.1);
    expect(sampling.presencePenalty, 0.2);
    expect(sampling.seed, 7);
    expect(sampling.stop, ['</s>']);
  });

  test('falls back to assistant values without a preset', () {
    final sampling = PresetGenerationResolver.resolve(
      assistant: assistant,
      preset: null,
      conversationExtras: const {},
    );

    expect(sampling.temperature, 0.7);
    expect(sampling.topP, 0.8);
    expect(sampling.topK, isNull);
    expect(sampling.maxTokens, 100);
    expect(sampling.stop, isEmpty);
  });

  test('preset values work without an assistant', () {
    final sampling = PresetGenerationResolver.resolve(
      assistant: null,
      preset: preset,
      conversationExtras: const {},
    );

    expect(sampling.temperature, 0.9);
    expect(sampling.topK, 40);
    expect(sampling.seed, 7);
  });
}
