import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/models/assistant_regex.dart';
import 'package:Kelivo/core/services/sillytavern/character_card_mapping.dart';
import 'package:Kelivo/core/services/sillytavern/character_card_parser.dart';

Uint8List _chunk(String type, List<int> data) {
  final length = data.length;
  return Uint8List.fromList([
    (length >> 24) & 0xFF,
    (length >> 16) & 0xFF,
    (length >> 8) & 0xFF,
    length & 0xFF,
    ...ascii.encode(type),
    ...data,
    0,
    0,
    0,
    0,
  ]);
}

Uint8List _pngWithText({String? chara, String? ccv3}) {
  final bytes = <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  void add(String keyword, String payload) {
    bytes.addAll(
      _chunk('tEXt', [
        ...ascii.encode(keyword),
        0,
        ...ascii.encode(base64Encode(utf8.encode(payload))),
      ]),
    );
  }

  if (chara != null) add('chara', chara);
  if (ccv3 != null) add('ccv3', ccv3);
  bytes.addAll(_chunk('IEND', const []));
  return Uint8List.fromList(bytes);
}

Map<String, dynamic> _v2Card() => {
  'spec': 'chara_card_v2',
  'spec_version': '2.0',
  'data': {
    'name': 'Seraphina',
    'description': 'A knight.',
    'personality': 'Brave.',
    'scenario': 'A castle.',
    'first_mes': 'Hello.',
    'mes_example': '<START>\nHello',
    'creator_notes': 'note',
    'system_prompt': 'System.',
    'post_history_instructions': 'Post.',
    'alternate_greetings': ['Alt 1', 'Alt 2'],
    'tags': ['fantasy', 'knight'],
    'creator': 'me',
    'character_version': '1.0',
    'extensions': {
      'depth_prompt': {'depth': 4, 'prompt': 'Deep', 'role': 'system'},
      'regex_scripts': [
        {
          'id': 'r1',
          'scriptName': 'Rule',
          'findRegex': '/foo/gi',
          'replaceString': '{{match}} bar',
          'placement': [1],
          'disabled': false,
          'markdownOnly': false,
          'promptOnly': false,
        },
        {
          'id': 'r2',
          'scriptName': 'Rule 2',
          'findRegex': '/baz/m',
          'replaceString': 'x',
          'placement': [2],
          'disabled': true,
          'markdownOnly': true,
          'promptOnly': true,
        },
      ],
    },
    'character_book': {
      'entries': [
        {'id': 0, 'content': 'Lore'},
      ],
    },
  },
};

void main() {
  test('parses V2 card data and optional blocks', () {
    final parsed = parseCharacterCardBytes(
      Uint8List.fromList(utf8.encode(jsonEncode(_v2Card()))),
    );

    expect(parsed, isNotNull);
    final card = parsed!.card;
    expect(card.name, 'Seraphina');
    expect(card.description, 'A knight.');
    expect(card.personality, 'Brave.');
    expect(card.scenario, 'A castle.');
    expect(card.firstMes, 'Hello.');
    expect(card.mesExample, '<START>\nHello');
    expect(card.creatorNotes, 'note');
    expect(card.systemPrompt, 'System.');
    expect(card.postHistoryInstructions, 'Post.');
    expect(card.alternateGreetings, ['Alt 1', 'Alt 2']);
    expect(card.tags, ['fantasy', 'knight']);
    expect(card.creator, 'me');
    expect(card.characterVersion, '1.0');
    expect(card.characterBook!['entries'], hasLength(1));
    expect(card.depthPrompt!['prompt'], 'Deep');
    expect(card.regexScripts, hasLength(2));
    expect(card.spec, 'chara_card_v2');
  });

  test('parses V1 top-level cards', () {
    final parsed = parseCharacterCardBytes(
      Uint8List.fromList(
        utf8.encode(
          jsonEncode({
            'name': 'V1',
            'description': 'D',
            'first_mes': 'Hi',
            'creatorcomment': 'C',
            'tags': ['x'],
          }),
        ),
      ),
    );

    expect(parsed!.card.name, 'V1');
    expect(parsed.card.creatorNotes, 'C');
    expect(parsed.card.tags, ['x']);
  });

  test('prefers ccv3 over chara in PNG cards', () {
    final chara = jsonEncode({
      'name': 'Chara',
      'description': 'Old',
      'first_mes': 'Hi',
    });
    final ccv3 = jsonEncode({
      'spec': 'chara_card_v3',
      'spec_version': '3.0',
      'data': {'name': 'Ccv3', 'description': 'New', 'first_mes': 'Hello'},
    });

    final parsed = parseCharacterCardBytes(
      _pngWithText(chara: chara, ccv3: ccv3),
    );

    expect(parsed!.card.name, 'Ccv3');
    expect(parsed.card.spec, 'chara_card_v3');
    expect(parsed.avatarBytes, isNotNull);
  });

  test('falls back to chara when ccv3 is absent', () {
    final parsed = parseCharacterCardBytes(
      _pngWithText(
        chara: jsonEncode({
          'name': 'Chara',
          'description': 'Old',
          'first_mes': 'Hi',
        }),
      ),
    );

    expect(parsed!.card.name, 'Chara');
  });

  test('rejects bytes that are neither PNG nor JSON', () {
    expect(parseCharacterCardBytes(Uint8List.fromList([1, 2, 3, 4])), isNull);
  });

  test('maps regex scripts with flags, scopes and mode flags', () {
    final card = parseCharacterCardJson(_v2Card());
    final rules = mapCharacterCardRegexScripts(card);

    expect(rules, hasLength(2));
    expect(rules[0].pattern, 'foo');
    expect(rules[0].flags, 'gi');
    expect(rules[0].replacement, r'$0 bar');
    expect(rules[0].scopes, [AssistantRegexScope.user]);
    expect(rules[0].enabled, isTrue);

    expect(rules[1].pattern, 'baz');
    expect(rules[1].flags, 'm');
    expect(rules[1].scopes, [AssistantRegexScope.assistant]);
    expect(rules[1].enabled, isFalse);
    expect(rules[1].replaceOnly, isTrue);
    expect(rules[1].visualOnly, isFalse);
  });

  test('composes a system prompt with static macros', () {
    final card = parseCharacterCardJson(_v2Card());
    final prompt = composeCharacterCardSystemPrompt(card, userName: 'Bob');

    expect(prompt, contains('System.'));
    expect(prompt, contains('A knight.'));
    expect(prompt, contains('Personality: Brave.'));
    expect(prompt, contains('Scenario: A castle.'));
    expect(prompt, contains('Example dialogue:'));
  });
}
