import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/services/sillytavern/st_macro_renderer.dart';
import 'package:Kelivo/core/tavern/services/tavern_variable_snapshot.dart';

void main() {
  const context = StMacroContext(characterName: 'Alice', userName: 'Bob');
  const snapshot = TavernVariableSnapshot(
    message: {
      'stat_data': {
        '角色': {'好感度': 10, '名字': '小春'},
        '物品': ['钥匙', '药'],
        r'$meta': {'hidden': true},
      },
    },
    chat: {'天气': '晴'},
    global: {'金币': 120},
  );

  test('get renders scalars verbatim and containers as one-line JSON', () {
    expect(
      StMacroRenderer.render(
        '{{get_message_variable::stat_data.角色.好感度}}',
        context,
        variableSnapshot: snapshot,
      ),
      '10',
    );
    expect(
      StMacroRenderer.render(
        '{{get_message_variable::stat_data.角色}}',
        context,
        variableSnapshot: snapshot,
      ),
      '{"好感度":10,"名字":"小春"}',
    );
    expect(
      StMacroRenderer.render(
        '{{get_chat_variable::天气}}/{{get_global_variable::金币}}',
        context,
        variableSnapshot: snapshot,
      ),
      '晴/120',
    );
  });

  test('format renders YAML and strips dollar-prefixed keys', () {
    final rendered = StMacroRenderer.render(
      '{{format_message_variable::stat_data}}',
      context,
      variableSnapshot: snapshot,
    );
    expect(rendered, contains('角色:'));
    expect(rendered, contains('好感度: 10'));
    expect(rendered, contains('- 钥匙'));
    expect(rendered, isNot(contains(r'$meta')));
  });

  test('quoted format quotes string scalars', () {
    expect(
      StMacroRenderer.render(
        '{{format_message_variable_quoted::stat_data.角色.名字}}',
        context,
        variableSnapshot: snapshot,
      ),
      '"小春"',
    );
  });

  test('variable macros resolve even when dynamic macros are disabled', () {
    expect(
      StMacroRenderer.render(
        '{{get_message_variable::stat_data.角色.名字}}',
        context,
        variableSnapshot: snapshot,
      ),
      '小春',
    );
  });

  test(
    'missing paths and snapshots render empty instead of leaking syntax',
    () {
      expect(
        StMacroRenderer.render(
          'a{{get_message_variable::stat_data.缺失}}b',
          context,
          variableSnapshot: snapshot,
        ),
        'ab',
      );
      expect(
        StMacroRenderer.render(
          'a{{get_message_variable::stat_data.角色.名字}}b',
          context,
        ),
        'ab',
      );
    },
  );
}
