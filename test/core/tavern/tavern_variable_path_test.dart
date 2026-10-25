import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/tavern/services/tavern_variable_path.dart';

void main() {
  test('parses dotted paths, array indexes and quoted keys', () {
    expect(parseVariablePath('a.b[0].c'), <Object>['a', 'b', 0, 'c']);
    expect(parseVariablePath('角色.好感度[2]'), <Object>['角色', '好感度', 2]);
    expect(parseVariablePath('a["b.c"]'), <Object>['a', 'b.c']);
    expect(parseVariablePath(''), isEmpty);
  });

  test('reads and writes nested values, growing lists', () {
    final data = <String, dynamic>{};
    expect(setVariableAtPath(data, '角色.好感度', 10), isNull);
    expect(setVariableAtPath(data, '角色.物品[1].名称', '钥匙'), isNull);
    expect(getVariableAtPath(data, '角色.好感度'), 10);
    expect(getVariableAtPath(data, '角色.物品[1].名称'), '钥匙');
    expect(getVariableAtPath(data, '角色.物品[0]'), isNull);
    expect(getVariableAtPath(data, 'missing.path'), isNull);
  });

  test('deletes map keys and list items', () {
    final data = <String, dynamic>{
      'a': {
        'b': 1,
        'c': [1, 2, 3],
      },
    };
    expect(deleteVariableAtPath(data, 'a.b'), isTrue);
    expect(deleteVariableAtPath(data, 'a.c[1]'), isTrue);
    expect(getVariableAtPath(data, 'a'), {
      'c': [1, 3],
    });
    expect(deleteVariableAtPath(data, 'a.missing'), isFalse);
  });

  test('strips dollar-prefixed keys recursively', () {
    final stripped = stripDollarKeys({
      r'$meta': {'hidden': true},
      '角色': {
        '好感度': 10,
        r'$内部': 'x',
        '列表': [
          {r'$x': 1, 'y': 2},
        ],
      },
    });
    expect(stripped, {
      '角色': {
        '好感度': 10,
        '列表': [
          {'y': 2},
        ],
      },
    });
  });

  test('deep merge keeps nested maps and replaces lists', () {
    final merged = deepMergeVariables(
      {
        'a': {'x': 1, 'y': 2},
        'list': [1, 2],
      },
      {
        'a': {'y': 3, 'z': 4},
        'list': [3],
      },
    );
    expect(merged, {
      'a': {'x': 1, 'y': 3, 'z': 4},
      'list': [3],
    });
  });
}
