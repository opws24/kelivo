import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/tavern/models/tavern_variable_scope.dart';
import 'package:Kelivo/core/tavern/services/tavern_variable_snapshot.dart';

void main() {
  const snapshot = TavernVariableSnapshot(
    message: {
      'stat_data': {
        '角色': {'好感度': 10, '名字': '小春'},
        '物品': ['钥匙', '药'],
        r'$meta': {'hidden': true},
      },
    },
    chat: {'天气': '晴'},
  );

  test('get returns strings verbatim and containers as JSON', () {
    expect(
      snapshot.renderGet(TavernVariableScope.message, 'stat_data.角色.名字'),
      '小春',
    );
    expect(
      snapshot.renderGet(TavernVariableScope.message, 'stat_data.角色'),
      '{"好感度":10,"名字":"小春"}',
    );
  });

  test('format renders YAML and strips dollar keys', () {
    final yaml = snapshot.renderFormat(
      TavernVariableScope.message,
      'stat_data',
    );
    expect(yaml, contains('角色:'));
    expect(yaml, contains('好感度: 10'));
    expect(yaml, contains('- 钥匙'));
    expect(yaml, isNot(contains(r'$meta')));
  });

  test('quoted format quotes string scalars', () {
    expect(
      snapshot.renderFormat(
        TavernVariableScope.message,
        'stat_data.角色.名字',
        quoted: true,
      ),
      '"小春"',
    );
  });

  test('missing paths render empty', () {
    expect(snapshot.renderGet(TavernVariableScope.message, 'stat_data.缺失'), '');
    expect(snapshot.renderFormat(TavernVariableScope.global, 'x'), '');
  });

  test('chat scope reads the chat map', () {
    expect(snapshot.renderGet(TavernVariableScope.chat, '天气'), '晴');
  });
}
