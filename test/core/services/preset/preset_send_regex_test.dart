import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/models/preset/chat_preset.dart';
import 'package:Kelivo/core/services/preset/preset_send_regex.dart';

ChatPreset _presetWith(List<Map<String, dynamic>> scripts) => ChatPreset(
  name: 'test',
  raw: <String, dynamic>{
    'extensions': <String, dynamic>{'regex_scripts': scripts},
  },
);

Map<String, dynamic> _script({
  required String name,
  required String find,
  String replace = '',
  bool promptOnly = true,
  bool markdownOnly = false,
  List<int> placement = const [2],
  int? minDepth,
}) => <String, dynamic>{
  'id': name,
  'scriptName': name,
  'findRegex': find,
  'replaceString': replace,
  'placement': placement,
  'promptOnly': promptOnly,
  'markdownOnly': markdownOnly,
  if (minDepth != null) 'minDepth': minDepth,
};

List<Map<String, dynamic>> _history() => <Map<String, dynamic>>[
  {'role': 'system', 'content': '系统'},
  {'role': 'user', 'content': '继续。'},
  {'role': 'assistant', 'content': '<think_nya>旧的思考</think_nya>旧正文'},
  {'role': 'user', 'content': '再继续。'},
  {'role': 'assistant', 'content': '<think_nya>新思考</think_nya>新正文'},
];

void main() {
  test('promptOnly preset rule strips the thought chain at send time', () {
    final messages = _history();
    PresetSendRegex.applyToMessages(
      messages,
      preset: _presetWith([
        _script(
          name: 'hide-think',
          find: r'/<think_nya>[\s\S]*?<\/think_nya>/g',
        ),
      ]),
    );
    expect(messages[2]['content'], '旧正文');
    expect(messages[4]['content'], '新正文');
  });

  test('minDepth leaves the newest assistant turn untouched', () {
    final messages = _history();
    PresetSendRegex.applyToMessages(
      messages,
      preset: _presetWith([
        _script(
          name: 'hide-think',
          find: r'/<think_nya>[\s\S]*?<\/think_nya>/g',
          minDepth: 1,
        ),
      ]),
    );
    expect(messages[2]['content'], '旧正文');
    expect(messages[4]['content'], '<think_nya>新思考</think_nya>新正文');
  });

  test('display-only rules never touch the outgoing request', () {
    final messages = _history();
    PresetSendRegex.applyToMessages(
      messages,
      preset: _presetWith([
        _script(
          name: 'visual-only',
          find: r'/<think_nya>[\s\S]*?<\/think_nya>/g',
          promptOnly: false,
          markdownOnly: true,
        ),
      ]),
    );
    expect(messages[2]['content'], contains('<think_nya>'));
  });

  test('user-placement rules apply to user turns', () {
    final messages = _history();
    PresetSendRegex.applyToMessages(
      messages,
      preset: _presetWith([
        _script(
          name: 'user-rule',
          find: '/继续/g',
          replace: '往下写',
          placement: const [1],
        ),
      ]),
    );
    expect(messages[1]['content'], '往下写。');
    expect(messages[3]['content'], '再往下写。');
  });
}
