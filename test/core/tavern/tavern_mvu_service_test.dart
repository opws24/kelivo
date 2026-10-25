import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/database/extension_entity_store.dart';
import 'package:Kelivo/core/models/chat_message.dart';
import 'package:Kelivo/core/models/conversation.dart';
import 'package:Kelivo/core/services/chat/chat_service.dart';
import 'package:Kelivo/core/tavern/models/tavern_context.dart';
import 'package:Kelivo/core/tavern/services/tavern_mvu_service.dart';
import 'package:Kelivo/core/tavern/services/tavern_variable_store.dart';

import '../../support/business_test_harness.dart';

class _MemoryChatService extends Fake implements ChatService {
  final List<ChatMessage> messages = <ChatMessage>[];
  final Map<String, Conversation> conversations = <String, Conversation>{};

  @override
  List<ChatMessage> getMessages(String conversationId) =>
      messages.where((m) => m.conversationId == conversationId).toList();

  @override
  Conversation? getConversation(String conversationId) =>
      conversations[conversationId];

  @override
  Future<void> updateMessageExtras(
    String conversationId,
    String messageId,
    Map<String, dynamic> extras,
  ) async {
    final index = messages.indexWhere((m) => m.id == messageId);
    if (index == -1) return;
    messages[index] = messages[index].copyWith(extras: extras);
  }
}

void main() {
  late _MemoryChatService chat;
  late TavernVariableStore store;
  late TavernMvuService service;

  const context = TavernContext(conversationId: 'c1', assistantId: 'a1');

  setUp(() async {
    final harness = await createBusinessTestHarness();
    chat = _MemoryChatService();
    chat.conversations['c1'] = Conversation(id: 'c1', title: 'chat');
    store = TavernVariableStore(
      entities: ExtensionEntityStore(harness.database),
      chatService: chat,
    );
    service = TavernMvuService(store: store);
  });

  test('merges initvar sources into the first floor', () async {
    chat.messages.add(
      ChatMessage(
        id: 'u1',
        role: 'user',
        content: '<initvar>{"角色": {"名字": "小春"}}</initvar>',
        conversationId: 'c1',
      ),
    );

    final variables = await service.ensureInitialized(
      context,
      initVarSources: ['{"角色": {"好感度": 5, "体力": 10}}'],
    );

    expect(variables['stat_data'], {
      '角色': {'好感度': 5, '体力': 10, '名字': '小春'},
    });
    expect(
      (store.readMessage('c1', 'u1')['stat_data'] as Map)['角色'],
      containsPair('好感度', 5),
    );
  });

  test('applies commands on the previous floor baseline', () async {
    chat.messages.addAll([
      ChatMessage(
        id: 'u1',
        role: 'user',
        content: '<initvar>{"角色": {"好感度": 5}}</initvar>',
        conversationId: 'c1',
      ),
      ChatMessage(
        id: 'a1',
        role: 'assistant',
        content: "<UpdateVariable>_.add('角色.好感度', 2);</UpdateVariable>",
        conversationId: 'c1',
        groupId: 'a1',
      ),
    ]);
    await service.ensureInitialized(context);

    final variables = await service.applyToMessage(context, chat.messages[1]);

    expect((variables['stat_data'] as Map)['角色'], {'好感度': 7});
    expect((variables['display_data'] as Map)['角色'], {'好感度': 7});
    expect((store.readMessage('c1', 'a1')['stat_data'] as Map)['角色'], {
      '好感度': 7,
    });
  });

  test('does not write extras when the reply has no commands', () async {
    chat.messages.addAll([
      ChatMessage(id: 'u1', role: 'user', content: '你好', conversationId: 'c1'),
      ChatMessage(
        id: 'a1',
        role: 'assistant',
        content: '你好，有什么可以帮你？',
        conversationId: 'c1',
        groupId: 'a1',
      ),
    ]);

    await service.ensureInitialized(context);
    await service.applyToMessage(context, chat.messages[1]);

    expect(chat.messages[0].extras, isEmpty);
    expect(chat.messages[1].extras, isEmpty);
    expect(store.readMessage('c1', 'a1'), isEmpty);
  });

  test('reapplying an unchanged message is idempotent', () async {
    chat.messages.addAll([
      ChatMessage(
        id: 'u1',
        role: 'user',
        content: '<initvar>{"金币": 10}</initvar>',
        conversationId: 'c1',
      ),
      ChatMessage(
        id: 'a1',
        role: 'assistant',
        content: '<UpdateVariable>_.add(\'金币\', 5);</UpdateVariable>',
        conversationId: 'c1',
        groupId: 'a1',
      ),
    ]);
    await service.ensureInitialized(context);
    await service.applyToMessage(context, chat.messages[1]);
    final first = Map<String, dynamic>.from(
      store.readMessage('c1', 'a1')['stat_data'] as Map,
    );

    await service.applyToMessage(context, chat.messages[1]);

    expect((store.readMessage('c1', 'a1')['stat_data'] as Map)['金币'], 15);
    expect(first['金币'], 15);
  });
}
