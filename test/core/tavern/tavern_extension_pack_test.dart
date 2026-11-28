import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/services/preset/preset_send_regex.dart';
import 'package:Kelivo/core/tavern/models/tavern_extension_pack.dart';
import 'package:Kelivo/core/tavern/services/tavern_extension_store.dart';

void main() {
  group('TavernExtensionPack', () {
    test('parses hearth_extension_v1 and round-trips', () {
      final raw = {
        'spec': 'hearth_extension_v1',
        'id': 'ext-demo',
        'name': 'Demo Pack',
        'version': '1.2.0',
        'author': 'Hearth',
        'prompts': [
          {
            'id': 'p1',
            'role': 'system',
            'content': 'Keep prose vivid.',
            'position': 'system_tail',
          },
          {
            'id': 'p2',
            'role': 'user',
            'content': 'Depth note',
            'position': 'chat_depth',
            'depth': 1,
          },
        ],
        'regexRules': [
          {
            'id': 'r1',
            'name': 'Strip OOC',
            'pattern': r'\[OOC:.*?\]',
            'replacement': '',
            'scopes': ['assistant'],
            'replaceOnly': true,
          },
        ],
        'variables': {'mood': 'calm'},
      };

      final pack = TavernExtensionPack.tryParseImport(raw);
      expect(pack, isNotNull);
      expect(pack!.id, 'ext-demo');
      expect(pack.prompts.length, 2);
      expect(pack.regexRules.length, 1);
      expect(pack.variables['mood'], 'calm');

      final roundTrip = TavernExtensionPack.fromJson(pack.toJson());
      expect(roundTrip.name, 'Demo Pack');
      expect(
        roundTrip.prompts[1].position,
        TavernExtensionPromptPosition.chatDepth,
      );
      expect(roundTrip.prompts[1].depth, 1);
    });

    test('wraps SillyTavern regex_scripts JSON automatically', () {
      final stScript = {
        'scriptName': 'Hide Thoughts',
        'findRegex': '/<thought>[\\s\\S]*?<\\/thought>/g',
        'replaceString': '',
        'placement': [2],
        'promptOnly': true,
        'markdownOnly': false,
        'disabled': false,
      };

      final pack = TavernExtensionPack.tryParseImport(stScript);
      expect(pack, isNotNull);
      expect(pack!.name, 'Hide Thoughts');
      expect(pack.regexRules.length, 1);
      expect(pack.regexRules.first.replaceOnly, isTrue);
      expect(pack.regexRules.first.visualOnly, isFalse);
    });
  });

  group('TavernExtensionStore & Injection', () {
    test(
      'persists, toggles, removes, and applies prompts + send regex',
      () async {
        final store = TavernExtensionStore.inMemory();

        final pack = await store.importJson(
          jsonEncode({
            'spec': 'hearth_extension_v1',
            'id': 'pack-1',
            'name': 'Test Pack',
            'prompts': [
              {
                'id': 'sys-head',
                'role': 'system',
                'content': 'HEADER',
                'position': 'system_head',
              },
              {
                'id': 'depth-1',
                'role': 'system',
                'content': 'REMINDER',
                'position': 'chat_depth',
                'depth': 1,
              },
            ],
            'regexRules': [
              {
                'id': 'strip-tag',
                'name': 'Strip Tag',
                'pattern': '<secret>.*?</secret>',
                'replacement': '',
                'scopes': ['assistant'],
                'replaceOnly': true,
              },
            ],
          }),
        );

        expect(store.packs.length, 1);
        expect(store.activeSendRegexRules().length, 1);
        expect(store.activePrompts().length, 2);

        final messages = <Map<String, dynamic>>[
          {'role': 'system', 'content': 'BASE'},
          {
            'role': 'assistant',
            'content': 'Hello <secret>hidden</secret> world',
          },
          {'role': 'user', 'content': 'Hi'},
        ];

        PresetSendRegex.applyToMessages(
          messages,
          preset: null,
          extensionRules: store.activeSendRegexRules(),
        );
        expect(messages[1]['content'], 'Hello  world');

        TavernExtensionInjector.applyPrompts(messages, store.activePrompts());
        expect(messages[0]['content'], 'HEADER\n\nBASE');
        expect(messages[2]['content'], 'REMINDER');
        expect(messages[3]['content'], 'Hi');

        await store.setEnabled(pack.id, false);
        expect(store.activePrompts(), isEmpty);
        expect(store.activeSendRegexRules(), isEmpty);

        await store.remove(pack.id);
        expect(store.packs, isEmpty);
      },
    );
  });
}
