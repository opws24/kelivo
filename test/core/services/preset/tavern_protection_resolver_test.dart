import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/models/preset/chat_preset.dart';
import 'package:Kelivo/core/models/preset/tavern_protection.dart';
import 'package:Kelivo/core/services/preset/tavern_protection_resolver.dart';
import 'package:Kelivo/core/services/sillytavern/preset_import_parser.dart';

ChatPreset _preset(Map<String, dynamic>? raw) => ChatPreset(raw: raw);

void main() {
  test('no configuration means no protection', () {
    expect(TavernProtectionResolver.resolve(preset: _preset(null)), isNull);
    expect(
      TavernProtectionResolver.resolve(preset: _preset({'prompts': []})),
      isNull,
    );
  });

  test('preset extension accepts a profile name', () {
    final config = TavernProtectionResolver.resolve(
      preset: _preset({
        'extensions': {
          'kelivo': {'protection': 'luke467'},
        },
      }),
    );
    expect(config, isNotNull);
    expect(config!.jail, TavernJailTier.strong);
    expect(config.truncation.resolvedLengthAnchor, 1800);
  });

  test('preset extension accepts a map and merges a profile', () {
    final config = TavernProtectionResolver.resolve(
      preset: _preset({
        'extensions': {
          'kelivo': {
            'protection': {'profile': 'luke467', 'jail': 'only'},
          },
        },
      }),
    );
    expect(config!.jail, TavernJailTier.only);
    expect(config.truncation.enabled, isTrue);
  });

  test('conversation override wins over the preset', () {
    final config = TavernProtectionResolver.resolve(
      preset: _preset({
        'extensions': {
          'kelivo': {
            'protection': {'profile': 'luke467'},
          },
        },
      }),
      conversationExtras: const {
        'tavern.protection': {'enabled': true, 'jail': 'off', 'wash': false},
      },
    );
    expect(config!.jail, TavernJailTier.off);
    expect(config.wash, isFalse);
  });

  test('SillyTavern import keeps the block in the untouched JSON', () {
    final preset = parsePresetJson({
      'temperature': 0.9,
      'prompts': [
        {
          'identifier': 'main',
          'name': 'main',
          'content': 'You are a writer.',
          'role': 'system',
          'enabled': true,
        },
      ],
      'prompt_order': [
        {
          'character_id': 100001,
          'order': [
            {'identifier': 'main', 'enabled': true},
          ],
        },
      ],
      'extensions': {
        'kelivo': {
          'protection': {'profile': 'luke467'},
        },
      },
    });

    final config = TavernProtectionResolver.resolve(preset: preset);
    expect(config, isNotNull);
    expect(config!.jail, TavernJailTier.strong);
    expect(preset.raw?['extensions']?['kelivo']?['protection'], isNotNull);
  });

  test('malformed fields fall back instead of breaking generation', () {
    final config = TavernProtectionResolver.resolve(
      preset: _preset({
        'extensions': {
          'kelivo': {
            'protection': {
              'jail': 'nonsense',
              'maxTokensFloor': 'abc',
              'truncation': {'lengthAnchor': 9999},
            },
          },
        },
      }),
    );
    expect(config!.jail, TavernJailTier.off);
    expect(config.maxTokensFloor, 2048);
    expect(config.truncation.resolvedLengthAnchor, 1800);
  });
}
