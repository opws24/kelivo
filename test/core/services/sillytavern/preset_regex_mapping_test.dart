import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/models/assistant_regex.dart';
import 'package:Kelivo/core/models/chat_message.dart';
import 'package:Kelivo/core/models/preset/chat_preset.dart';
import 'package:Kelivo/core/services/sillytavern/character_card_mapping.dart';
import 'package:Kelivo/core/tavern/models/tavern_card.dart';
import 'package:Kelivo/utils/assistant_regex.dart';

const String _options = '<SUOT>\n1. 走过去\n2. 离开\n</SUOT>';

ChatPreset _preset() {
  return ChatPreset(
    raw: <String, dynamic>{
      'extensions': <String, dynamic>{
        'regex_scripts': <dynamic>[
          <String, dynamic>{
            'id': 'remove-old-options',
            'scriptName': 'remove old options',
            'findRegex': r'/(<SUOT\b[^>]*>[\s\S]*?<\/SUOT>)/gs',
            'replaceString': '',
            'placement': <dynamic>[2],
            'markdownOnly': true,
            'promptOnly': false,
            'minDepth': 1,
            'maxDepth': null,
            'disabled': false,
          },
          <String, dynamic>{
            'id': 'wrap-options',
            'scriptName': 'wrap options',
            'findRegex': r'(<SUOT\b[^>]*>[\s\S]*?<\/SUOT>)',
            'replaceString':
                '```\n<!DOCTYPE html><html><head><title>选项</title></head>'
                '<body><template id="raw-data">\$1</template>'
                '<script>const delay = `\${index}ms`;</script>'
                '</body></html>\n```',
            'placement': <dynamic>[2],
            'markdownOnly': true,
            'promptOnly': false,
            'minDepth': null,
            'maxDepth': null,
            'disabled': false,
          },
        ],
      },
    },
  );
}

String _transform(String input, int? depth, List<AssistantRegex> rules) {
  return applyRegexRules(
    input,
    rules: rules,
    scope: AssistantRegexScope.assistant,
    target: AssistantRegexTransformTarget.visual,
    depth: depth,
  );
}

void main() {
  final rules = mapPresetRegexScripts(_preset());

  test('reads preset regex extensions with visual mode and depth bounds', () {
    expect(rules, hasLength(2));
    expect(rules.first.name, 'remove old options');
    expect(rules.first.visualOnly, isTrue);
    expect(rules.first.replaceOnly, isFalse);
    expect(rules.first.scopes, <AssistantRegexScope>[
      AssistantRegexScope.assistant,
    ]);
    expect(rules.first.minDepth, 1);
    expect(rules.last.minDepth, isNull);
  });

  test('newest floor keeps the options and older floors drop them', () {
    final newest = _transform(_options, 0, rules);
    expect(newest, contains('<!DOCTYPE html>'));
    expect(newest, contains('<template id="raw-data">$_options</template>'));

    expect(_transform(_options, 1, rules).trim(), isEmpty);
  });

  test('the transformed newest floor becomes a frontend card', () {
    final cards = TavernCardExtractor.extractFromMessage(
      ChatMessage(
        id: 'm1',
        role: 'assistant',
        content: _transform(_options, 0, rules),
        conversationId: 'c1',
      ),
      floorIndex: 4,
    );

    expect(cards, hasLength(1));
    expect(cards.single.title, '选项');
    expect(cards.single.floorIndex, 4);
    expect(cards.single.html, contains('<template id="raw-data">$_options'));
  });

  test('rules without a depth bound still apply when depth is unknown', () {
    expect(_transform(_options, null, rules), contains('<!DOCTYPE html>'));
  });
}
