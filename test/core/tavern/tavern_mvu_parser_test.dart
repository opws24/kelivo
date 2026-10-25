import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/tavern/services/tavern_mvu_parser.dart';

void main() {
  test('applies _.set inside UpdateVariable', () {
    final result = TavernMvuParser.apply(
      '''
<UpdateVariable>
_.set('角色.好感度', 10);
_.set("角色.名字", '小春');
</UpdateVariable>
''',
      {
        'stat_data': {
          '角色': {'好感度': 5},
        },
      },
    );

    expect(result.changed, isTrue);
    expect(result.variables['stat_data'], {
      '角色': {'好感度': 10, '名字': '小春'},
    });
    expect(result.variables['display_data'], {
      '角色': {'好感度': 10, '名字': '小春'},
    });
  });

  test('three-argument set uses the new value', () {
    final result = TavernMvuParser.apply(
      "<UpdateVariable>_.set('好感度', 3, 7);//reason</UpdateVariable>",
      {
        'stat_data': {'好感度': 3},
      },
    );
    expect(result.variables['stat_data']['好感度'], 7);
  });

  test('add/insert/delete/move', () {
    final result = TavernMvuParser.apply(
      '''
<UpdateVariable>
_.add('体力', 3);
_.insert('物品', '钥匙', 0);
_.delete('物品', 1);
_.move('旧.名字', '新.名字');
</UpdateVariable>
''',
      {
        'stat_data': {
          '体力': 10,
          '物品': ['药', '地图'],
          '旧': {'名字': '阿花'},
        },
      },
    );
    final data = result.variables['stat_data'] as Map;
    expect(data['体力'], 13);
    expect(data['物品'], ['钥匙', '地图']);
    expect(data['新'], {'名字': '阿花'});
    expect(data['旧'], isEmpty);
  });

  test('legacy set|path=old→new| works', () {
    final result = TavernMvuParser.apply(
      '<UpdateVariable>set|世界.时间=早上→晚上|(时间流逝)</UpdateVariable>',
      {
        'stat_data': {
          '世界': {'时间': '早上'},
        },
      },
    );
    expect((result.variables['stat_data'] as Map)['世界']['时间'], '晚上');
  });

  test('does not scan JavaScript inside a frontend card', () {
    final result = TavernMvuParser.apply(
      '```html\n<html><body><script>_.set(\'金币\', 999);</script></body></html>\n```',
      {
        'stat_data': {'金币': 10},
      },
    );
    expect(result.changed, isFalse);
    expect((result.variables['stat_data'] as Map)['金币'], 10);
  });

  test('parses JSON5-like initvar with comments and single quotes', () {
    final parsed = TavernMvuParser.parseInitVar('''
{
  // comment
  '角色': {'好感度': 10,},
  "世界": {"时间": '早上'},
}
''');
    expect(parsed['角色'], {'好感度': 10});
    expect(parsed['世界'], {'时间': '早上'});
  });

  test('does not change data when no command is present', () {
    final base = {
      'stat_data': {'a': 1},
    };
    final result = TavernMvuParser.apply('普通回复', base);
    expect(result.changed, isFalse);
    expect(result.variables['stat_data'], {'a': 1});
    expect(base['stat_data'], {'a': 1});
  });
}
