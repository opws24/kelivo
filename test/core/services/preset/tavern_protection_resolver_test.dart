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

  test('global default wins over the preset but loses to the conversation', () {
    final preset = _preset({
      'extensions': {
        'kelivo': {
          'protection': {'profile': 'luke467'},
        },
      },
    });
    const global = TavernProtectionConfig(
      enabled: true,
      jail: TavernJailTier.only,
    );
    final fromGlobal = TavernProtectionResolver.resolve(
      preset: preset,
      globalOverride: global,
    );
    expect(fromGlobal!.jail, TavernJailTier.only);

    final fromConversation = TavernProtectionResolver.resolve(
      preset: preset,
      globalOverride: global,
      conversationExtras: const {
        'tavern.protection': {'enabled': true, 'jail': 'off'},
      },
    );
    expect(fromConversation!.jail, TavernJailTier.off);
  });

  test('scope mirrors AR6 matching rules', () {
    const all = TavernProtectionConfig(scope: TavernProtectionScope.all);
    expect(all.scopeAllows('anything'), isTrue);

    const only = TavernProtectionConfig(
      scope: TavernProtectionScope.only,
      scopeList: 'gemini, claude',
    );
    expect(only.scopeAllows('pg-gemini-4'), isTrue);
    expect(only.scopeAllows('gpt-4o'), isFalse);
    // An empty list never silently excludes everything.
    expect(
      const TavernProtectionConfig(
        scope: TavernProtectionScope.only,
        scopeList: ' , ',
      ).scopeAllows('gpt-4o'),
      isTrue,
    );
    // An unknown model name is "anon", not out of scope.
    expect(only.scopeAllows(''), isTrue);

    const skip = TavernProtectionConfig(
      scope: TavernProtectionScope.skip,
      scopeList: 'gemini',
    );
    expect(skip.scopeAllows('gemini-2.5'), isFalse);
    expect(skip.scopeAllows('gpt-4o'), isTrue);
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
