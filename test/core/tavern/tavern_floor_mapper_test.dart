import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/models/chat_message.dart';
import 'package:Kelivo/core/tavern/models/tavern_floor.dart';

ChatMessage _message({
  required String id,
  required String role,
  required String content,
  String? groupId,
  int version = 0,
  Map<String, dynamic> extras = const <String, dynamic>{},
}) {
  return ChatMessage(
    id: id,
    role: role,
    content: content,
    conversationId: 'c1',
    groupId: groupId,
    version: version,
    extras: extras,
  );
}

void main() {
  test('maps groups to floors and selects the configured version', () {
    final floors = TavernFloorMapper.build(
      messages: [
        _message(id: 'u1', role: 'user', content: '你好'),
        _message(id: 'a1v0', role: 'assistant', content: '旧回复', groupId: 'a1'),
        _message(
          id: 'a1v1',
          role: 'assistant',
          content: '新回复',
          groupId: 'a1',
          version: 1,
        ),
      ],
      versionSelections: {'a1': 1},
      userName: '我',
      assistantName: '她',
    );

    expect(floors, hasLength(2));
    expect(floors[0].role, 'user');
    expect(floors[0].name, '我');
    expect(floors[1].messageId, 'a1v1');
    expect(floors[1].content, '新回复');
    expect(floors[1].swipes, ['旧回复', '新回复']);
    expect(floors[1].swipeId, 1);
  });

  test('carries variables forward when a floor has none', () {
    final variables = {
      'stat_data': {'好感度': 10},
    };
    final floors = TavernFloorMapper.build(
      messages: [
        _message(
          id: 'a1',
          role: 'assistant',
          content: '一',
          extras: {'tavern.variables': variables},
        ),
        _message(id: 'a2', role: 'assistant', content: '二'),
      ],
      versionSelections: const <String, int>{},
    );
    expect(floors[0].variables, variables);
    expect(floors[1].variables, variables);
  });

  test('selectRange supports negative indexes, ranges and filters', () {
    final floors = TavernFloorMapper.build(
      messages: [
        _message(id: 'u1', role: 'user', content: '一'),
        _message(id: 'a1', role: 'assistant', content: '二'),
        _message(id: 'u2', role: 'user', content: '三'),
      ],
      versionSelections: const <String, int>{},
    );

    expect(TavernFloorMapper.selectRange(floors, -1).single.content, '三');
    expect(TavernFloorMapper.selectRange(floors, '0-1').map((f) => f.content), [
      '一',
      '二',
    ]);
    expect(
      TavernFloorMapper.selectRange(
        floors,
        '0-{{lastMessageId}}',
        role: 'user',
      ).map((f) => f.content),
      ['一', '三'],
    );
  });
}
