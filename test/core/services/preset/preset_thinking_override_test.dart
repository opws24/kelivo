import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/models/preset/chat_preset.dart';
import 'package:Kelivo/core/services/preset/preset_generation_resolver.dart';

ChatPreset _preset(Map<String, dynamic> raw) =>
    ChatPreset(name: 'test', raw: raw);

int? _resolve(ChatPreset? preset, [Map<String, dynamic> extras = const {}]) =>
    PresetGenerationResolver.thinkingBudgetOverride(
      assistant: null,
      preset: preset,
      conversationExtras: extras,
    );

void main() {
  test('show_thoughts false turns native reasoning off', () {
    expect(_resolve(_preset({'show_thoughts': false})), 0);
  });

  test('show_thoughts true leaves the global setting alone', () {
    expect(_resolve(_preset({'show_thoughts': true})), isNull);
  });

  test('reasoning_effort off is treated as disabled', () {
    expect(_resolve(_preset({'reasoning_effort': 'off'})), 0);
    expect(_resolve(_preset({'reasoning_effort': 'none'})), 0);
    expect(_resolve(_preset({'reasoning_effort': 'high'})), isNull);
  });

  test('a conversation override wins over the preset', () {
    expect(
      _resolve(_preset({'show_thoughts': false}), {
        'generation.thinkingBudget': 4096,
      }),
      4096,
    );
  });

  test('no preset means no override', () {
    expect(_resolve(null), isNull);
  });
}
